//
//  VirtHID_Device.hpp — adapted for a virtual PS2 gamepad
//  Based on kotleni/VirtHID-macOS (GPL-3.0); changes:
//   - removed the incorrect mouse/keyboard classification
//   - added primary usage overrides (Generic Desktop / Joystick)
//   - added setProperty GameControllerSupportedHIDDevice
//
#ifndef virthid_device_h
#define virthid_device_h

#include <IOKit/hid/IOHIDDevice.h>
#include "VirtHID_UserClient.hpp"

class it_kotleni_virthid_device : public IOHIDDevice {
    OSDeclareDefaultStructors(it_kotleni_virthid_device)

public:
    virtual bool init(OSDictionary *dictionary = 0) override;
    virtual void free(void) override;
    virtual bool start(IOService *provider) override;
    virtual void stop(IOService *provider) override;

    virtual void setName(OSString *name);
    virtual void setSerialNumberString(OSString *serialNumberString);
    virtual void setVendorID(uint32_t vendorID);
    virtual void setProductID(uint32_t productID);
    virtual void setPrimaryUsage(uint32_t page, uint32_t usage);
    virtual OSString *name();
    virtual void subscribe(IOService *userClient);

    virtual OSString *newProductString() const override;
    virtual OSString *newSerialNumberString() const override;
    virtual OSNumber *newVendorIDNumber() const override;
    virtual OSNumber *newProductIDNumber() const override;
    virtual OSNumber *newPrimaryUsageNumber() const override;
    virtual OSNumber *newPrimaryUsagePageNumber() const override;

    virtual IOReturn newReportDescriptor(IOMemoryDescriptor **descriptor) const override;
    virtual IOReturn setReport(IOMemoryDescriptor *report, IOHIDReportType reportType,
                               IOOptionBits options = 0) override;

    unsigned char *reportDescriptor = nullptr;
    UInt16 reportDescriptor_len = 0;

private:
    OSString *m_name = nullptr;
    OSString *m_serial_number_string = nullptr;
    OSNumber *m_vendor_id = nullptr;
    OSNumber *m_product_id = nullptr;
    OSNumber *m_primary_usage_page = nullptr;
    OSNumber *m_primary_usage = nullptr;
    it_kotleni_virthid_userclient *m_user_client = nullptr;
};

#endif
