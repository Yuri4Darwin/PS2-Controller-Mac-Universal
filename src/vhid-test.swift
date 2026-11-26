import Foundation
import IOKit
import IOKit.hid
import GameController

// Experiment: publish a virtual HID device with IOHIDUserDevice.
// This fails without the com.apple.developer.hid.virtual.device entitlement,
// which requires a provisioning profile from an authorized Apple Developer
// account. Kept as a record of the failed approach.

let hex = "05010905a1010501093aa102750895020501093f093b81017501150025013500450195040509190c290f810275011500250135004501950405090909090a090709088102750115002501350045019503050909050906090b810275019501810175011500250135004501950405091901290481027508150026ff00350046ff0095020501093209358102751016008026ff7f36008046ff7f05010901a10095020501093009318102c005010901a10095020501093309348102c0c0c0"

var bytes: [UInt8] = []
var i = hex.startIndex
while i < hex.endIndex {
    let j = hex.index(i, offsetBy: 2)
    bytes.append(UInt8(hex[i..<j], radix: 16)!)
    i = j
}
print("descriptor bytes:", bytes.count)

let props: [String: Any] = [
    kIOHIDReportDescriptorKey as String: Data(bytes) as CFData,
    kIOHIDVendorIDKey as String: 0x045e,
    kIOHIDProductIDKey as String: 0x028e,
    kIOHIDPrimaryUsagePageKey as String: 1,
    kIOHIDPrimaryUsageKey as String: 5,
    kIOHIDProductKey as String: "PS2 Virtual Pad",
    kIOHIDManufacturerKey as String: "PS2Adapter",
]

guard let dev = IOHIDUserDeviceCreateWithProperties(nil, props as CFDictionary, 0) else {
    print("creation FAILED (missing entitlement?)")
    exit(1)
}
print("created:", dev)
IOHIDUserDeviceSetDispatchQueue(dev, DispatchQueue.main)
IOHIDUserDeviceActivate(dev)
print("activated")

DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
    print("GCController:", GCController.controllers().count)
    exit(0)
}
RunLoop.main.run()
