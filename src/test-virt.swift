import Foundation

// Test: create a virtual Xbox360 gamepad and send a neutral report.
// Requires the VirtHIDGamepad kext to be loaded (obsolete approach).

let client = VirtHIDClient()
guard let c = client else {
    print("Unable to connect to the kext. Load the kext first.")
    exit(1)
}

let name = "PS2VirtualPad"
_ = c.create(name: name, serial: "PS2-01", descriptor: xbox360Descriptor,
             vendor: 0x045e, product: 0x028e)

// Neutral Xbox360 report: 0x00, 0x14, buttons=0, triggers=0, centered axes
var report: [UInt8] = [
    0x00, 0x14,       // byte 0-1: header
    0x00, 0x00,       // byte 2-3: buttons
    0x00, 0x00,       // byte 4-5: LT/RT
    0x00, 0x00,       // byte 6-7: LX (16-bit signed, 0 = center)
    0x00, 0x00,       // byte 8-9: LY
    0x00, 0x00,       // byte 10-11: RX/RY low
    0x00, 0x00        // byte 12-13: reserved
]

print("Sending a neutral report for 3 seconds...")
for _ in 0..<30 {
    _ = c.send(name: name, report: report)
    usleep(100_000)
}

print("Verify now with: ioreg -r -c IOHIDDevice -l -w 0 | grep -A3 PS2VirtualPad")
print("Or use HIDTester and check GCController.controllers().")
c.destroy(name: name)
