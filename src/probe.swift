import Foundation
import IOKit
import IOKit.hid

// Small user-space HID sniffer: no kext and no SIP changes required.
// Prints raw input reports from the PS2 adapter (VID 0810:PID 0001).

let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))

let matching: [String: Any] = [
    kIOHIDVendorIDKey as String: 0x0810,
    kIOHIDProductIDKey as String: 0x0001,
]
IOHIDManagerSetDeviceMatching(manager, matching as CFDictionary)

var seenDevices = 0

let deviceMatching: IOHIDDeviceCallback = { _, _, _, device in
    seenDevices += 1
    let name = IOHIDDeviceGetProperty(device, kIOHIDProductKey as CFString) as? String ?? "?"
    let vid = IOHIDDeviceGetProperty(device, kIOHIDVendorIDKey as CFString) as? Int ?? 0
    let pid = IOHIDDeviceGetProperty(device, kIOHIDProductIDKey as CFString) as? Int ?? 0
    print("found: \(name) VID=\(String(format: "%04x", vid)) PID=\(String(format: "%04x", pid))")

    var buffer = [UInt8](repeating: 0, count: 64)
    IOHIDDeviceRegisterInputReportCallback(device, &buffer, buffer.count, { _, _, _, _, reportID, report, length in
        let bytes = UnsafeBufferPointer(start: report, count: Int(length))
            .map { String(format: "%02x", $0) }.joined(separator: " ")
        print(String(format: "report %02x (%2d): %@", reportID, length, bytes))
    }, nil)
    IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeNone))
}

IOHIDManagerRegisterDeviceMatchingCallback(manager, deviceMatching, nil)
IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), "kCFRunLoopDefaultMode" as CFString)
IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))

let duration = CommandLine.arguments.count > 1 ? Double(CommandLine.arguments[1]) ?? 8 : 8
print("Listening for \(Int(duration))s — move the sticks and press buttons...")
DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
    print("done.")
    exit(0)
}
RunLoop.main.run()
