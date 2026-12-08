// mini-hid: owns the Stream Deck Mini and supervises the Node host.
//
// Usage: mini-hid <node> <host.mjs>
//
// It opens the Mini in exclusive mode (the only mode where macOS delivers key
// presses here), starts the host as a child process and relays JSON lines:
//   to host (child stdin):    {"type":"connected"|"disconnected"|"key", ...}
//   from host (child stdout): {"type":"image","key":0,"bmp":"<base64>"} | {"type":"brightness","percent":80}
// Being the process launchd starts, it is also the "responsible process" for
// macOS permissions: a permission granted to this binary covers the host and
// every action script it runs. That is why this file should rarely change.

import Foundation
import IOKit.hid

setvbuf(stdout, nil, _IOLBF, 0)

func log(_ message: String) {
    FileHandle.standardError.write("[mini-hid] \(message)\n".data(using: .utf8)!)
}

guard CommandLine.arguments.count >= 3 else {
    log("usage: mini-hid <node> <host.mjs> [args...]")
    exit(2)
}
let childExecutable = CommandLine.arguments[1]
let childArguments = Array(CommandLine.arguments.dropFirst(2))

let keyCount = 6
var activeDevice: IOHIDDevice? = nil
var keyStates = [Bool](repeating: false, count: keyCount)
var deviceInfo: [String: Any] = [:]

// MARK: - Child process

var child: Process? = nil
var childInput: FileHandle? = nil
var shuttingDown = false

func sendToChild(_ object: [String: Any]) {
    guard let input = childInput,
          let data = try? JSONSerialization.data(withJSONObject: object) else { return }
    var line = data
    line.append(0x0A)
    // A host that just died closes the pipe: ignore the write error, it restarts.
    do { try input.write(contentsOf: line) } catch {}
}

func handleChildLine(_ line: String) {
    guard let data = line.data(using: .utf8),
          let message = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let type = message["type"] as? String else { return }
    DispatchQueue.main.async {
        guard let device = activeDevice else { return }
        switch type {
        case "image":
            if let key = message["key"] as? Int,
               let b64 = message["bmp"] as? String,
               let bmp = Data(base64Encoded: b64) {
                sendKeyImage(device, key: key, bmp: bmp)
            }
        case "brightness":
            if let percent = message["percent"] as? Int {
                sendBrightness(device, percent: percent)
            }
        default:
            break
        }
    }
}

func startChild() {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: childExecutable)
    process.arguments = childArguments
    let inPipe = Pipe()
    let outPipe = Pipe()
    process.standardInput = inPipe
    process.standardOutput = outPipe
    process.standardError = FileHandle.standardError

    var buffer = Data()
    outPipe.fileHandleForReading.readabilityHandler = { handle in
        let chunk = handle.availableData
        if chunk.isEmpty {
            handle.readabilityHandler = nil
            return
        }
        buffer.append(chunk)
        while let newline = buffer.firstIndex(of: 0x0A) {
            let lineData = buffer[buffer.startIndex..<newline]
            buffer.removeSubrange(buffer.startIndex...newline)
            if let line = String(data: lineData, encoding: .utf8) { handleChildLine(line) }
        }
    }

    process.terminationHandler = { proc in
        DispatchQueue.main.async {
            childInput = nil
            log("host exited (status \(proc.terminationStatus))")
            if !shuttingDown {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { startChild() }
            }
        }
    }

    do {
        try process.run()
    } catch {
        log("cannot start host: \(error)")
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { startChild() }
        return
    }
    child = process
    childInput = inPipe.fileHandleForWriting
    log("host started (pid \(process.processIdentifier))")
    if activeDevice != nil { sendToChild(deviceInfo) }
}

// MARK: - Device protocol (Stream Deck Mini, 80x80 BMP keys)

func sendKeyImage(_ device: IOHIDDevice, key: Int, bmp: Data) {
    guard key >= 0 && key < keyCount else { return }
    let reportLength = 1024
    let headerLength = 16
    let payloadLength = reportLength - headerLength
    var remaining = bmp.count
    var page = 0
    var offset = 0
    var packet = [UInt8](repeating: 0, count: reportLength)
    while remaining > 0 {
        let chunk = min(remaining, payloadLength)
        for i in 0..<reportLength { packet[i] = 0 }
        packet[0] = 0x02
        packet[1] = 0x01
        packet[2] = UInt8(page & 0xff)
        packet[4] = chunk == remaining ? 1 : 0
        packet[5] = UInt8(key + 1)
        bmp.copyBytes(to: &packet[headerLength], from: offset..<(offset + chunk))
        let result = IOHIDDeviceSetReport(device, kIOHIDReportTypeOutput, 0x02, packet, reportLength)
        if result != kIOReturnSuccess {
            log(String(format: "setImage key %d failed: 0x%08x", key, result))
            return
        }
        offset += chunk
        remaining -= chunk
        page += 1
    }
}

func sendBrightness(_ device: IOHIDDevice, percent: Int) {
    var report = [UInt8](repeating: 0, count: 17)
    report[0] = 0x05
    report[1] = 0x55
    report[2] = 0xAA
    report[3] = 0xD1
    report[4] = 0x01
    report[5] = UInt8(max(0, min(100, percent)))
    _ = IOHIDDeviceSetReport(device, kIOHIDReportTypeFeature, 0x05, report, report.count)
}

// MARK: - HID manager

let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
let matches: [[String: Any]] = [
    [kIOHIDVendorIDKey as String: 0x0fd9, kIOHIDProductIDKey as String: 0x0063], // Mini
    [kIOHIDVendorIDKey as String: 0x0fd9, kIOHIDProductIDKey as String: 0x0090], // Mini (2022)
    [kIOHIDVendorIDKey as String: 0x0fd9, kIOHIDProductIDKey as String: 0x00b3], // Mini Discord
]
IOHIDManagerSetDeviceMatchingMultiple(manager, matches as CFArray)
IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)

IOHIDManagerRegisterDeviceMatchingCallback(manager, { _, _, _, device in
    activeDevice = device
    keyStates = [Bool](repeating: false, count: keyCount)
    let serial = IOHIDDeviceGetProperty(device, kIOHIDSerialNumberKey as CFString) as? String ?? ""
    let product = IOHIDDeviceGetProperty(device, kIOHIDProductKey as CFString) as? String ?? "Stream Deck Mini"
    deviceInfo = ["type": "connected", "product": product, "serial": serial]
    log("device connected: \(product) \(serial)")
    sendToChild(deviceInfo)
}, nil)

IOHIDManagerRegisterDeviceRemovalCallback(manager, { _, _, _, device in
    if activeDevice === device { activeDevice = nil }
    log("device disconnected")
    sendToChild(["type": "disconnected"])
}, nil)

IOHIDManagerRegisterInputReportCallback(manager, { _, result, _, _, reportID, report, length in
    guard result == kIOReturnSuccess, reportID == 1, length >= 1 + keyCount else { return }
    let bytes = UnsafeBufferPointer(start: report, count: length)
    for k in 0..<keyCount {
        let down = bytes[1 + k] != 0
        if down != keyStates[k] {
            keyStates[k] = down
            sendToChild(["type": "key", "key": k, "pressed": down])
        }
    }
}, nil)

// Exclusive mode fails while another app (the Stream Deck app) holds the device.
var openResult = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeSeizeDevice))
if openResult != kIOReturnSuccess {
    log(String(format: "exclusive open failed (0x%08x): is the Stream Deck app running? Falling back to shared mode, key presses may not arrive.", openResult))
    openResult = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
}

// MARK: - Signals and run loop

signal(SIGTERM, SIG_IGN)
signal(SIGINT, SIG_IGN)
signal(SIGPIPE, SIG_IGN)
var signalSources: [DispatchSourceSignal] = []
for sig in [SIGTERM, SIGINT] {
    let source = DispatchSource.makeSignalSource(signal: sig, queue: .main)
    source.setEventHandler {
        shuttingDown = true
        child?.terminate()
        IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        exit(0)
    }
    source.resume()
    signalSources.append(source)
}

startChild()
CFRunLoopRun()
