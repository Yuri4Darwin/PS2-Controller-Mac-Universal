//
//  VirtHID_Device.cpp — adapted for a virtual PS2 gamepad
//
#include <IOKit/IOLib.h>
#include "VirtHID_Device.hpp"
#include "debug.h"

#define super IOHIDDevice
OSDefineMetaClassAndStructors(it_kotleni_virthid_device, IOHIDDevice)

bool it_kotleni_virthid_device::init(OSDictionary *dict) {
    LogD("init virtual HID device");
    if (!super::init(dict)) return false;
    return true;
}

bool it_kotleni_virthid_device::start(IOService *provider) {
    LogD("start virtual HID device");
    if (!super::start(provider)) return false;
    // Helps the Game Controller framework recognize the device as a gamepad.
    setProperty("GameControllerSupportedHIDDevice", kOSBooleanTrue);
    registerService();
    return true;
}

void it_kotleni_virthid_device::stop(IOService *provider) {
    LogD("stop virtual HID device");
    super::stop(provider);
}

void it_kotleni_virthid_device::free() {
    if (reportDescriptor) { IOFree(reportDescriptor, reportDescriptor_len); reportDescriptor = nullptr; }
    if (m_name) { m_name->release(); m_name = nullptr; }
    if (m_serial_number_string) { m_serial_number_string->release(); m_serial_number_string = nullptr; }
    if (m_vendor_id) { m_vendor_id->release(); m_vendor_id = nullptr; }
    if (m_product_id) { m_product_id->release(); m_product_id = nullptr; }
    if (m_primary_usage_page) { m_primary_usage_page->release(); m_primary_usage_page = nullptr; }
    if (m_primary_usage) { m_primary_usage->release(); m_primary_usage = nullptr; }
    super::free();
}

OSString *it_kotleni_virthid_device::name() { return m_name; }

void it_kotleni_virthid_device::subscribe(IOService *userClient) {
    m_user_client = OSDynamicCast(it_kotleni_virthid_userclient, userClient);
}

void it_kotleni_virthid_device::setName(OSString *name) {
    if (m_name) m_name->release();
    m_name = name;
    if (m_name) m_name->retain();
}

void it_kotleni_virthid_device::setSerialNumberString(OSString *s) {
    if (m_serial_number_string) m_serial_number_string->release();
    m_serial_number_string = s;
    if (m_serial_number_string) m_serial_number_string->retain();
}

void it_kotleni_virthid_device::setVendorID(uint32_t v) {
    if (m_vendor_id) m_vendor_id->release();
    m_vendor_id = OSNumber::withNumber(v, 32);
}

void it_kotleni_virthid_device::setProductID(uint32_t v) {
    if (m_product_id) m_product_id->release();
    m_product_id = OSNumber::withNumber(v, 32);
}

void it_kotleni_virthid_device::setPrimaryUsage(uint32_t page, uint32_t usage) {
    if (m_primary_usage_page) m_primary_usage_page->release();
    if (m_primary_usage) m_primary_usage->release();
    m_primary_usage_page = OSNumber::withNumber(page, 32);
    m_primary_usage = OSNumber::withNumber(usage, 32);
}

OSString *it_kotleni_virthid_device::newProductString() const {
    if (m_name) m_name->retain();
    return m_name;
}

OSString *it_kotleni_virthid_device::newSerialNumberString() const {
    if (m_serial_number_string) m_serial_number_string->retain();
    return m_serial_number_string;
}

OSNumber *it_kotleni_virthid_device::newVendorIDNumber() const {
    if (m_vendor_id) m_vendor_id->retain();
    return m_vendor_id;
}

OSNumber *it_kotleni_virthid_device::newProductIDNumber() const {
    if (m_product_id) m_product_id->retain();
    return m_product_id;
}

OSNumber *it_kotleni_virthid_device::newPrimaryUsageNumber() const {
    if (m_primary_usage) m_primary_usage->retain();
    return m_primary_usage;
}

OSNumber *it_kotleni_virthid_device::newPrimaryUsagePageNumber() const {
    if (m_primary_usage_page) m_primary_usage_page->retain();
    return m_primary_usage_page;
}

IOReturn it_kotleni_virthid_device::newReportDescriptor(IOMemoryDescriptor **descriptor) const {
    if (!descriptor || !reportDescriptor || reportDescriptor_len == 0) return kIOReturnNoResources;
    IOBufferMemoryDescriptor *buffer =
        IOBufferMemoryDescriptor::inTaskWithOptions(kernel_task, 0, reportDescriptor_len);
    if (!buffer) return kIOReturnNoResources;
    buffer->writeBytes(0, reportDescriptor, reportDescriptor_len);
    *descriptor = buffer;
    return kIOReturnSuccess;
}

IOReturn it_kotleni_virthid_device::setReport(IOMemoryDescriptor *report, IOHIDReportType reportType,
                                              IOOptionBits options) {
    if (!m_user_client) return kIOReturnSuccess;
    return m_user_client->notifySubscriber(report);
}
