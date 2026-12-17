function base(value) {
    var s = String(value || '').trim().replace(/\/+$/, '')
    if (!/^https?:\/\//i.test(s)) s = 'http://' + s
    if (!/^https?:\/\/(?:\[[0-9a-f:]+\]|[a-z0-9.-]+)(?::[0-9]+)?(?:\/[^?#\s]*)?$/i.test(s)) return ''
    return s
}

function validDeviceAddress(value) {
    var address = String(value || '').trim()
    if (!address || /\s/.test(address)) return false

    var parts = address.split('/')
    if (parts.length > 2) return false
    if (parts.length === 2 && (!/^[1-9][0-9]*$/.test(parts[1]) || Number(parts[1]) > 99)) {
        return false
    }

    var host = parts[0]
    if (/^(?:[0-9]{1,3}\.){3}[0-9]{1,3}$/.test(host)) {
        return host.split('.').every(function(part) {
            return Number(part) >= 0 && Number(part) <= 255
        })
    }
    if (host.indexOf(':') !== -1) {
        var ipv6 = host.replace(/^\[|\]$/g, '')
        if (!/^[0-9a-f:]+$/i.test(ipv6) || (ipv6.match(/::/g) || []).length > 1) return false
        var compressed = ipv6.indexOf('::') !== -1
        var segments = ipv6.split(':').filter(function(segment) { return segment.length > 0 })
        if (segments.some(function(segment) { return segment.length > 4 })) return false
        return compressed ? segments.length < 8 : segments.length === 8
    }

    if (host.length > 253) return false
    return host.split('.').every(function(label) {
        return label.length > 0 && label.length <= 63
                && /^[a-z0-9-]+$/i.test(label)
                && label.charAt(0) !== '-' && label.charAt(label.length - 1) !== '-'
    })
}

function request(method, url, key, payload, callback) {
    var xhr = new XMLHttpRequest()
    var done = false

    function finish(status, data, error) {
        if (done) return
        done = true
        callback(status, data, error)
    }

    try {
        xhr.open(method, url)
        xhr.timeout = 8000
        if (key) xhr.setRequestHeader('X-Api-Key', key)
        if (payload !== null) xhr.setRequestHeader('Content-Type', 'application/json')
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            if (xhr.status === 0) return
            var data = null
            try { data = JSON.parse(xhr.responseText) } catch(e) {}
            finish(xhr.status, data, '')
        }
        xhr.onerror = function() { finish(0, null, 'network') }
        xhr.ontimeout = function() { finish(0, null, 'timeout') }
        xhr.onabort = function() { finish(0, null, 'aborted') }
        xhr.send(payload === null ? null : JSON.stringify(payload))
    } catch(e) {
        finish(0, null, 'network')
    }

    return xhr
}

function read(url, key, callback) {
    return request('GET', url, key, null, callback)
}

function write(url, key, payload, callback) {
    return request('POST', url, key, payload, callback)
}

function resolveUrl(serverUrl, value) {
    var s = String(value || '').trim()
    if (!s) return ''
    if (/^https?:\/\//i.test(s)) return s
    var origin = (String(serverUrl || '').match(/^https?:\/\/[^\/]+/i) || [''])[0]
    if (s.indexOf('//') === 0) return (origin.match(/^https?:/i) || ['http:'])[0] + s
    if (s.charAt(0) === '/') return origin ? origin + s : ''
    return 'http://' + s
}

function defaultSnapshotUrl(serverUrl) {
    var server = base(serverUrl)
    return server ? resolveUrl(server, '/webcam/?action=snapshot') : ''
}

function isLoopback(url) {
    return /^https?:\/\/(?:localhost|127(?:\.[0-9]+){3}|\[::1\])(?:[:\/]|$)/i.test(String(url || ''))
}

// OctoPrint reports webcam URLs as seen from the printer itself; from another
// machine, a loopback address must be replaced by the server's own proxy URL.
function reachableCameraUrl(serverUrl, value) {
    var url = resolveUrl(serverUrl, value)
    if (url && isLoopback(url) && !isLoopback(serverUrl)) return defaultSnapshotUrl(serverUrl)
    // Without a port, a root-path snapshot URL would hit OctoPrint's own web page.
    var root = url.match(/^(https?:\/\/[^\/:?]+)\/?\?(action=.*)$/i)
    if (root) return root[1] + '/webcam/?' + root[2]
    return url
}

function snapshotUrl(serverUrl, value, token) {
    var url = reachableCameraUrl(serverUrl, value).replace('action=stream', 'action=snapshot')
    if (!url) return ''
    return url + (url.indexOf('?') === -1 ? '?' : '&') + '_=' + token
}

function detectWebcam(url, key, callback) {
    return read(url + '/api/settings', key, function(status, data, error) {
        if (status !== 200 || !data) {
            callback(null, status, error)
            return
        }

        var webcam = data.webcam || {}
        var classic = data.plugins && data.plugins.classicwebcam ? data.plugins.classicwebcam : {}
        var snapshot = webcam.snapshotUrl || classic.snapshot || ''
        if (!snapshot) {
            var stream = webcam.streamUrl || classic.stream || ''
            if (/action=stream/.test(stream)) snapshot = stream.replace('action=stream', 'action=snapshot')
        }

        snapshot = reachableCameraUrl(url, snapshot)
        if (snapshot) callback(snapshot, status, '')
        else callback(null, status, 'not-configured')
    })
}

function smartplugUrl(url, ip) {
    return url + '/api/plugin/tplinksmartplug?checkStatus=' + encodeURIComponent(ip)
}

function readSmartplug(url, key, ip, callback) {
    return read(smartplugUrl(url, ip), key, function(status, data, error) {
        callback(status === 200 && data ? data : null, status, error)
    })
}

function controlSmartplug(url, key, ip, action, callback) {
    var command = action === 'turn_on' ? 'turnOn' : 'turnOff'
    var expected = action === 'turn_on' ? 'on' : 'off'
    return write(url + '/api/plugin/tplinksmartplug', key, {
        command: command,
        ip: ip
    }, function(status, data, error) {
        if (status !== 200 || !data) {
            callback(false, null, error || status)
            return
        }

        readSmartplug(url, key, ip, function(verified, verifyStatus, verifyError) {
            if (!verified) {
                callback(false, null, verifyError || verifyStatus)
                return
            }
            if (verified.currentState !== expected) {
                callback(false, verified.currentState || 'unknown', 'state-mismatch')
                return
            }
            callback(true, verified.currentState, '')
        })
    })
}

function checkPowerOffSafety(url, key, threshold, callback) {
    var remaining = 2
    var job = null
    var printer = null
    var failure = ''

    function completeOne(kind, status, data, error) {
        if (status !== 200 || !data) {
            failure = error || status
        } else if (kind === 'job') {
            job = data
        } else {
            printer = data
        }

        remaining--
        if (remaining !== 0) return
        if (failure) {
            callback(false, failure)
            return
        }

        var result = powerOffSafety(job, printer, threshold)
        callback(result.safe, result.reason)
    }

    read(url + '/api/job', key, function(status, data, error) {
        completeOne('job', status, data, error)
    })
    read(url + '/api/printer', key, function(status, data, error) {
        completeOne('printer', status, data, error)
    })
}

function powerOffSafety(job, printer, threshold) {
    if (!job || !printer) return { safe: false, reason: 'unknown-state' }

    var state = printer.state || {}
    var flags = state.flags || {}
    if (typeof job.state !== 'string' || !job.state.trim()) {
        return { safe: false, reason: 'unknown-state' }
    }
    if (typeof flags.operational !== 'boolean'
            || typeof flags.printing !== 'boolean'
            || typeof flags.paused !== 'boolean') {
        return { safe: false, reason: 'unknown-state' }
    }
    var jobState = job.state.toLowerCase()
    var stateText = String(state.text || '').toLowerCase()

    if (flags.operational !== true) return { safe: false, reason: 'printer-disconnected' }
    if (flags.printing || flags.paused || flags.pausing || flags.cancelling
            || /printing|paused|pausing|starting|cancelling/.test(jobState + ' ' + stateText)) {
        return { safe: false, reason: 'print-active' }
    }
    if (flags.error === true || /offline|unknown|error/.test(jobState + ' ' + stateText)) {
        return { safe: false, reason: 'unknown-state' }
    }

    var temperatures = printer.temperature || {}
    var heaterCount = 0
    for (var name in temperatures) {
        if (!/^(tool\d+|bed)$/.test(name)) continue
        var heater = temperatures[name]
        if (!heater || typeof heater.actual !== 'number' || !isFinite(heater.actual)
                || typeof heater.target !== 'number' || !isFinite(heater.target)) {
            return { safe: false, reason: 'unknown-temperature' }
        }
        heaterCount++
        if (heater.actual > threshold || heater.target > 0) {
            return { safe: false, reason: 'temperature-high' }
        }
    }

    if (heaterCount === 0) return { safe: false, reason: 'unknown-temperature' }
    return { safe: true, reason: '' }
}

function power(watts) {
    if (watts === null || watts === undefined || !isFinite(watts)) return '—'
    if (watts >= 1000) return (watts / 1000).toFixed(1) + ' kW'
    return watts.toFixed(1) + ' W'
}
