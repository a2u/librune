// Exercise the helper's identification rules without probing any hardware.
#include <assert.h>
#define main bridge_main
#include "Bridge.c"
#undef main

int main(void) {
  LIBMTP_raw_device_t raw = {
      .bus_location = 2,
      .devnum = 5,
      .device_entry = {.vendor_id = 0x1949, .product_id = 0x9981,
                       .device_flags = 0x18008106}};
  LIBMTP_device_entry_t other = raw.device_entry;
  other.product_id = 0x1234;
  configure_device(&other);
  assert(other.device_flags == 0x18008106);
  configure_device(&raw.device_entry);
  assert(raw.device_entry.device_flags == 0x08008106);

  struct libusb_device_descriptor desc = {
      .idVendor = 0x1949, .idProduct = 0x9981, .iSerialNumber = 3};
  assert(matches_usb(&raw, 2, 5, &desc));
  assert(!matches_usb(&raw, 1, 5, &desc));
  assert(!matches_usb(&raw, 2, 6, &desc));
  desc.idProduct++;
  assert(!matches_usb(&raw, 2, 5, &desc));
  desc.idProduct--;
  desc.idVendor++;
  assert(!matches_usb(&raw, 2, 5, &desc));
  desc.idVendor--;
  desc.iSerialNumber = 0;
  assert(!matches_usb(&raw, 2, 5, &desc));

  assert(!usable_serial(NULL));
  assert(!usable_serial(""));
  assert(!usable_serial("0000000"));
  assert(!usable_serial("some\tid"));
  assert(usable_serial("test-serial"));
  assert(inventory_folder("Downloads"));
  assert(!inventory_folder(".hidden"));
  assert(!inventory_folder("book.SDR"));
  assert(!inventory_name("bad/path"));
  assert(!inventory_name("name\nBOOK\tbad.kfx"));
  assert(!inventory_name(NULL));
  assert(inventory_name("Archive.kfx"));
  puts("KindleLink identity, USB flags and inventory filters passed");
}
