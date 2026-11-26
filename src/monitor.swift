import Foundation
import IOKit
import IOKit.hid

// User-space decoder for the PS2 -> USB "Twin USB Joystick" adapter (0810:0001).
// No kext required. Prints only state changes.

let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
let matching: [String: Any] = [
    kIOHIDVendorIDKey as String: 0x0810,
    kIOHIDProductIDKey as String: 0x0001,
]
IOHIDManagerSetDeviceMatching(manager, matching as CFDictionary)

// Button map derived from the libretro autoconfigs
// (hid/PS2-PSX_Controller_Adapter.cfg, udev/Twin_USB_Joystick.cfg).
let buttonNames = [
    "Triangle", "Circle", "Cross", "Square",   // bit 0..3  (HID buttons 1..4)
    "L2", "R2", "L1", "R1",                    // bit 4..7
    "Select", "Start", "L3", "R3",             // bit 8..11
]
let hatNames = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]

var last: [UInt8: String] = [:]

func decode(_ b: UnsafeMutablePointer<UInt8>, _ len: Int) -> (UInt8, String)? {
    guard len >= 8 else { return nil }
    let id = b[0]
    // Field order in the report descriptor: Z, Rz, X, Y (Z/Rz = right stick, X/Y = left stick).
    let z = b[1], rz = b[2], x = b[3], y = b[4]
    let hatRaw = b[5] & 0x0f
    let hat = hatRaw < 8 ? hatNames[Int(hatRaw)] : "center(\(String(format: "%x", hatRaw)))"
    var mask = UInt16(b[5]) >> 4                       // buttons 1..4
    mask |= UInt16(b[6]) << 4                          // buttons 5..12
    var pressed: [String] = []
    for i in 0..<12 where (mask & (1 << i)) != 0 {
        pressed.append(buttonNames[i])
    }
    let state = String(
        format: "L(%3d,%3d) R(%3d,%3d) hat=%@ btns=[%@] vendor=%02x",
        x, y, z, rz, hat, pressed.joined(separator: ","), b[7]
    )
    return (id, state)
}

let deviceMatching: IOHIDDeviceCallback = { _, _, _, device in
    let name = IOHIDDeviceGetProperty(device, kIOHIDProductKey as CFString) as? String ?? "?"
    print("found: \(name)")
    var buffer = [UInt8](repeating: 0, count: 64)
    IOHIDDeviceRegisterInputReportCallback(device, &buffer, buffer.count, { _, _, _, _, _, report, length in
        guard let decoded = decode(report, Int(length)) else { return }
        let (id, state) = decoded
        if last[id] != state {
            last[id] = state
            print(String(format: "port %d: %@", id, state))
        }
    }, nil)
    IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeNone))
}

IOHIDManagerRegisterDeviceMatchingCallback(manager, deviceMatching, nil)
IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), "kCFRunLoopDefaultMode" as CFString)
IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))

let duration = CommandLine.arguments.count > 1 ? Double(CommandLine.arguments[1]) ?? 15 : 15
print("Listening for \(Int(duration))s — press buttons / move the sticks...")
DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
    print("done.")
    exit(0)
}
RunLoop.main.run()
