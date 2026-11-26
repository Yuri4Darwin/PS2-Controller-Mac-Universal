import Foundation
import IOKit

// Client for the VirtHIDGamepad kext (obsolete).
// Selectors must match VirtHID_UserClient.hpp:
// 0=create, 1=destroy, 2=send, 3=list, 4=subscribe
private enum Sel: UInt32 {
    case create = 0, destroy = 1, send = 2, list = 3, subscribe = 4
}

final class VirtHIDClient {
    private var connection: io_connect_t = IO_OBJECT_NULL
    private let serviceName = "it_kotleni_virthid_gamepad"

    init?() {
        var iterator: io_iterator_t = IO_OBJECT_NULL
        let matching = IOServiceMatching(serviceName)
        let kr = IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator)
        guard kr == kIOReturnSuccess else {
            print("VirtHID: IOServiceGetMatchingServices failed: \(kr)")
            return nil
        }
        defer { IOObjectRelease(iterator) }
        let service = IOIteratorNext(iterator)
        guard service != IO_OBJECT_NULL else {
            print("VirtHID: kext not found (service \(serviceName)). Did you load the kext?")
            return nil
        }
        defer { IOObjectRelease(service) }
        let kr2 = IOServiceOpen(service, mach_task_self_, 0, &connection)
        guard kr2 == kIOReturnSuccess else {
            print("VirtHID: IOServiceOpen failed: \(kr2)")
            return nil
        }
        print("VirtHID: connected to the kext")
    }

    deinit {
        if connection != IO_OBJECT_NULL { IOServiceClose(connection) }
    }

    /// Create a virtual HID device with the given report descriptor.
    func create(name: String, serial: String, descriptor: [UInt8], vendor: UInt32, product: UInt32) -> Bool {
        var nameBytes = Array(name.utf8)
        var serialBytes = Array(serial.utf8)
        var desc = descriptor
        let nameCount = nameBytes.count
        let serialCount = serialBytes.count
        let descCount = desc.count
        let kr = withUnsafeMutableBytes(of: &nameBytes) { nameBuf in
            withUnsafeMutableBytes(of: &serialBytes) { serialBuf in
                withUnsafeMutableBytes(of: &desc) { descBuf in
                    var scalars: [UInt64] = [
                        UInt64(bitPattern: Int64(Int(bitPattern: nameBuf.baseAddress))),
                        UInt64(nameCount),
                        UInt64(bitPattern: Int64(Int(bitPattern: descBuf.baseAddress))),
                        UInt64(descCount),
                        UInt64(bitPattern: Int64(Int(bitPattern: serialBuf.baseAddress))),
                        UInt64(serialCount),
                        UInt64(vendor),
                        UInt64(product),
                    ]
                    return IOConnectCallMethod(connection, Sel.create.rawValue,
                                               &scalars, 8, nil, 0, nil, nil, nil, nil)
                }
            }
        }
        guard kr == kIOReturnSuccess else {
            print("VirtHID: create failed: \(kr)")
            return false
        }
        print("VirtHID: created '\(name)'")
        return true
    }

    /// Send an input report to the virtual device.
    func send(name: String, report: [UInt8]) -> Bool {
        var nameBytes = Array(name.utf8)
        var rep = report
        let nameCount = nameBytes.count
        let repCount = rep.count
        let kr = withUnsafeMutableBytes(of: &nameBytes) { nameBuf in
            withUnsafeMutableBytes(of: &rep) { repBuf in
                var scalars: [UInt64] = [
                    UInt64(bitPattern: Int64(Int(bitPattern: nameBuf.baseAddress))),
                    UInt64(nameCount),
                    UInt64(bitPattern: Int64(Int(bitPattern: repBuf.baseAddress))),
                    UInt64(repCount),
                ]
                return IOConnectCallMethod(connection, Sel.send.rawValue,
                                           &scalars, 4, nil, 0, nil, nil, nil, nil)
            }
        }
        if kr != kIOReturnSuccess {
            print("VirtHID: send failed: \(kr)")
            return false
        }
        return true
    }

    func destroy(name: String) {
        var nameBytes = Array(name.utf8)
        let nameCount = nameBytes.count
        _ = withUnsafeMutableBytes(of: &nameBytes) { nameBuf in
            var scalars: [UInt64] = [
                UInt64(bitPattern: Int64(Int(bitPattern: nameBuf.baseAddress))),
                UInt64(nameCount),
            ]
            return IOConnectCallMethod(connection, Sel.destroy.rawValue,
                                       &scalars, 2, nil, 0, nil, nil, nil, nil)
        }
    }
}

// Xbox360 descriptor observed on this system (AppleGCSyntheticDevice).
let xbox360Descriptor: [UInt8] = [
    0x05,0x01,0x09,0x05,0xa1,0x01,0x05,0x01,0x09,0x3a,0xa1,0x02,0x75,0x08,0x95,0x02,
    0x05,0x01,0x09,0x3f,0x09,0x3b,0x81,0x01,0x75,0x01,0x15,0x00,0x25,0x01,0x35,0x00,
    0x45,0x01,0x95,0x04,0x05,0x09,0x19,0x0c,0x29,0x0f,0x81,0x02,0x75,0x01,0x15,0x00,
    0x25,0x01,0x35,0x00,0x45,0x01,0x95,0x04,0x05,0x09,0x09,0x09,0x09,0x0a,0x09,0x07,
    0x09,0x08,0x81,0x02,0x75,0x01,0x15,0x00,0x25,0x01,0x35,0x00,0x45,0x01,0x95,0x03,
    0x05,0x09,0x09,0x05,0x09,0x06,0x09,0x0b,0x81,0x02,0x75,0x01,0x95,0x01,0x81,0x01,
    0x75,0x01,0x15,0x00,0x25,0x01,0x35,0x00,0x45,0x01,0x95,0x04,0x05,0x09,0x19,0x01,
    0x29,0x04,0x81,0x02,0x75,0x08,0x15,0x00,0x26,0xff,0x00,0x35,0x00,0x46,0xff,0x00,
    0x95,0x02,0x05,0x01,0x09,0x32,0x09,0x35,0x81,0x02,0x75,0x10,0x16,0x00,0x80,0x26,
    0xff,0x7f,0x36,0x00,0x80,0x46,0xff,0x7f,0x05,0x01,0x09,0x01,0xa1,0x00,0x95,0x02,
    0x05,0x01,0x09,0x30,0x09,0x31,0x81,0x02,0xc0,0x05,0x01,0x09,0x01,0xa1,0x00,0x95,
    0x02,0x05,0x01,0x09,0x33,0x09,0x34,0x81,0x02,0xc0,0xc0,0xc0
]
