const assert = require("node:assert/strict")
const fs = require("node:fs")
const path = require("node:path")
const test = require("node:test")
const vm = require("node:vm")

const source = fs.readFileSync(
    path.join(__dirname, "../package/contents/ui/Api.js"),
    "utf8"
)

class FakeXMLHttpRequest {
    static DONE = 4
    static requests = []

    constructor() {
        this.headers = {}
        this.readyState = 0
        FakeXMLHttpRequest.requests.push(this)
    }

    open(method, url) {
        this.method = method
        this.url = url
    }

    setRequestHeader(name, value) {
        this.headers[name] = value
    }

    send(body) {
        this.body = body
    }

    respond(status, data) {
        this.status = status
        this.responseText = JSON.stringify(data)
        this.readyState = 4
        this.onreadystatechange()
    }
}

function loadApi() {
    FakeXMLHttpRequest.requests = []
    const context = vm.createContext({ XMLHttpRequest: FakeXMLHttpRequest })
    vm.runInContext(source, context)
    return context
}

function safePrinterState() {
    return {
        job: { state: "Operational" },
        printer: {
            state: {
                text: "Operational",
                flags: { operational: true, printing: false, paused: false, error: false }
            },
            temperature: {
                tool0: { actual: 30, target: 0 },
                bed: { actual: 28, target: 0 }
            }
        }
    }
}

test("power-off safety accepts a connected, idle and cool printer", () => {
    const api = loadApi()
    const state = safePrinterState()
    assert.equal(api.powerOffSafety(state.job, state.printer, 50).safe, true)
})

test("power-off safety fails closed for active, disconnected or unknown states", () => {
    const api = loadApi()
    const cases = [
        state => { state.job.state = "Printing" },
        state => { state.printer.state.flags.paused = true },
        state => { state.printer.state.flags.operational = false },
        state => { state.printer.state.flags.error = true },
        state => { state.printer.temperature.tool0.actual = null },
        state => { state.printer.temperature.bed.target = 1 },
        state => { state.printer.temperature.tool0.actual = 51 },
        state => { state.job.state = "" }
    ]

    for (const change of cases) {
        const state = safePrinterState()
        change(state)
        assert.equal(api.powerOffSafety(state.job, state.printer, 50).safe, false)
    }
})

test("TP-Link commands use the documented endpoint and verify the resulting state", () => {
    const api = loadApi()
    let result

    api.controlSmartplug("http://octopi.local", "test-key", "192.168.1.20", "turn_off",
                         (...args) => { result = args })

    const command = FakeXMLHttpRequest.requests[0]
    assert.equal(command.method, "POST")
    assert.equal(command.url, "http://octopi.local/api/plugin/tplinksmartplug")
    assert.equal(command.headers["X-Api-Key"], "test-key")
    assert.deepEqual(JSON.parse(command.body), {
        command: "turnOff",
        ip: "192.168.1.20"
    })

    command.respond(200, { currentState: "off" })
    const verification = FakeXMLHttpRequest.requests[1]
    assert.equal(verification.method, "GET")
    assert.equal(verification.url,
                 "http://octopi.local/api/plugin/tplinksmartplug?checkStatus=192.168.1.20")
    verification.respond(200, { currentState: "off" })

    assert.equal(result[0], true)
    assert.equal(result[1], "off")
})

test("TP-Link command fails when the read-back state does not match", () => {
    const api = loadApi()
    let result

    api.controlSmartplug("http://octopi.local", "test-key", "192.168.1.20", "turn_off",
                         (...args) => { result = args })
    FakeXMLHttpRequest.requests[0].respond(200, { currentState: "off" })
    FakeXMLHttpRequest.requests[1].respond(200, { currentState: "on" })

    assert.equal(result[0], false)
    assert.equal(result[1], "on")
    assert.equal(result[2], "state-mismatch")
})

test("TP-Link permission errors are returned without trying a second endpoint", () => {
    const api = loadApi()
    let result

    api.controlSmartplug("http://octopi.local", "test-key", "192.168.1.20", "turn_on",
                         (...args) => { result = args })
    FakeXMLHttpRequest.requests[0].respond(403, { error: "forbidden" })

    assert.equal(result[0], false)
    assert.equal(result[2], 403)
    assert.equal(FakeXMLHttpRequest.requests.length, 1)
})

test("device addresses reject malformed IPv4 and accept plugin strip notation", () => {
    const api = loadApi()
    assert.equal(api.validDeviceAddress("192.168.1.20/1"), true)
    assert.equal(api.validDeviceAddress("octopi.local"), true)
    assert.equal(api.validDeviceAddress("999.168.1.20"), false)
    assert.equal(api.validDeviceAddress("192.168.1.20/0"), false)
})

test("webcam detection returns an absolute snapshot URL", () => {
    const api = loadApi()
    let result
    api.detectWebcam("http://octopi:5000", "key", (url, status, error) => { result = { url, status, error } })
    const request = FakeXMLHttpRequest.requests[0]
    assert.equal(request.url, "http://octopi:5000/api/settings")
    request.respond(200, { webcam: { snapshotUrl: "/webcam/?action=snapshot" } })
    assert.deepEqual({ ...result }, { url: "http://octopi:5000/webcam/?action=snapshot", status: 200, error: "" })

    api.detectWebcam("http://octopi", "key", (url, status, error) => { result = { url, status, error } })
    FakeXMLHttpRequest.requests[1].respond(200, { webcam: { streamUrl: "http://octopi/webcam/?action=stream" } })
    assert.equal(result.url, "http://octopi/webcam/?action=snapshot")
})

test("snapshot URLs are cache-busted without breaking existing queries", () => {
    const api = loadApi()
    assert.equal(api.snapshotUrl("http://octopi", "http://cam/snap.jpg", 3), "http://cam/snap.jpg?_=3")
    assert.equal(api.snapshotUrl("http://octopi", "/webcam/?action=snapshot", 4), "http://octopi/webcam/?action=snapshot&_=4")
    assert.equal(api.snapshotUrl("http://octopi", "cam.local/snap", 5), "http://cam.local/snap?_=5")
})

test("stream URLs saved earlier are displayed through their snapshot endpoint", () => {
    const api = loadApi()
    assert.equal(api.snapshotUrl("http://octopi", "http://cam/webcam/?action=stream", 1),
                 "http://cam/webcam/?action=snapshot&_=1")
})

test("the default snapshot URL is derived from the printer address", () => {
    const api = loadApi()
    assert.equal(api.defaultSnapshotUrl("192.168.1.76"), "http://192.168.1.76/webcam/?action=snapshot")
    assert.equal(api.defaultSnapshotUrl("http://octopi:5000/"), "http://octopi:5000/webcam/?action=snapshot")
    assert.equal(api.defaultSnapshotUrl("bad address"), "")
})

test("loopback webcam URLs reported by OctoPrint use the server address instead", () => {
    const api = loadApi()
    assert.equal(api.snapshotUrl("http://192.168.1.76", "http://127.0.0.1:8080/?action=snapshot", 1),
                 "http://192.168.1.76/webcam/?action=snapshot&_=1")
    assert.equal(api.snapshotUrl("http://localhost:5000", "http://127.0.0.1:8080/?action=snapshot", 1),
                 "http://127.0.0.1:8080/?action=snapshot&_=1")
    let result
    api.detectWebcam("http://192.168.1.76", "key", (url) => { result = url })
    FakeXMLHttpRequest.requests[0].respond(200, { webcam: { snapshotUrl: "http://127.0.0.1:8080/?action=snapshot" } })
    assert.equal(result, "http://192.168.1.76/webcam/?action=snapshot")
})

test("a snapshot URL missing the /webcam/ path is completed", () => {
    const api = loadApi()
    assert.equal(api.snapshotUrl("http://192.168.1.76", "http://192.168.1.76/?action=snapshot", 1),
                 "http://192.168.1.76/webcam/?action=snapshot&_=1")
    assert.equal(api.snapshotUrl("http://192.168.1.76", "http://192.168.1.76:8080/?action=snapshot", 1),
                 "http://192.168.1.76:8080/?action=snapshot&_=1")
})
