// Standalone libmtp client. Only the Amazon vendor, only the documents folder.
// The caller supplies a device serial again for each operation.
#include <libmtp.h>
#include <libusb.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>

// libmtp 1.1.23 device-flags.h. This is not exported in libmtp.h.
// On these Kindles resetting USB on close drops the connection between
// the separate scan, list and transfer processes on macOS.
#define FORCE_RESET_ON_CLOSE 0x10000000u
#define AMAZON_VENDOR 0x1949

static void configure_device(LIBMTP_device_entry_t *entry) {
  if (entry->vendor_id == AMAZON_VENDOR && entry->product_id == 0x9981)
    entry->device_flags &= ~FORCE_RESET_ON_CLOSE;
}

// A Paperwhite may omit the MTP serial but supply a USB serial. Match the
// exact device opened by libmtp. An address or model is never a pairing ID.
static int matches_usb(const LIBMTP_raw_device_t *raw, uint8_t bus,
                       uint8_t address, const struct libusb_device_descriptor *desc) {
  return raw->bus_location == bus && raw->devnum == address &&
         desc->idVendor == raw->device_entry.vendor_id &&
         desc->idProduct == raw->device_entry.product_id && desc->iSerialNumber;
}

static int usable_serial(const char *s) {
  return s && *s && !strpbrk(s, "\t\r\n") && s[strspn(s, "0 ")] != 0;
}

static char *usb_serial(const LIBMTP_raw_device_t *raw) {
  libusb_context *ctx = NULL;
  if (libusb_init(&ctx) != 0)
    return NULL;
  libusb_device **devices = NULL;
  ssize_t count = libusb_get_device_list(ctx, &devices);
  char *serial = NULL;
  for (ssize_t i = 0; i < count; ++i) {
    libusb_device *dev = devices[i];
    struct libusb_device_descriptor desc;
    if (libusb_get_device_descriptor(dev, &desc) ||
        !matches_usb(raw, libusb_get_bus_number(dev),
                     libusb_get_device_address(dev), &desc))
      continue;
    libusb_device_handle *handle = NULL;
    if (libusb_open(dev, &handle) != 0)
      break;
    unsigned char buffer[256];
    int n = libusb_get_string_descriptor_ascii(handle, desc.iSerialNumber,
                                               buffer, sizeof(buffer));
    if (n > 0 && n < (int)sizeof(buffer)) {
      buffer[n] = 0;
      if (usable_serial((char *)buffer))
        serial = strdup((char *)buffer);
    }
    libusb_close(handle);
    break;
  }
  if (devices)
    libusb_free_device_list(devices, 1);
  libusb_exit(ctx);
  return serial;
}

static void release_files(LIBMTP_file_t *list) {
  while (list) {
    LIBMTP_file_t *next = list->next;
    list->next = NULL;
    LIBMTP_destroy_file_t(list);
    list = next;
  }
}
// A single uncached MTP session for the documents tree. Never enter
// sidecar directories, read book data or use device paths on the host.
static int inventory_name(const char *name) {
  return name && *name && *name != '.' && !strpbrk(name, "/\r\n\t");
}

static int inventory_folder(const char *name) {
  if (!inventory_name(name))
    return 0;
  size_t n = strlen(name);
  return n < 4 || strcasecmp(name + n - 4, ".sdr");
}

static int inventory(LIBMTP_mtpdevice_t *d, uint32_t storage, uint32_t folder,
                     const char *prefix, uint32_t *parents, unsigned depth) {
  if (depth >= 64 || !folder || folder == LIBMTP_FILES_AND_FOLDERS_ROOT)
    return 3;
  for (unsigned i = 0; i < depth; ++i)
    if (parents[i] == folder)
      return 3;
  parents[depth] = folder;
  LIBMTP_Clear_Errorstack(d);
  LIBMTP_file_t *list = LIBMTP_Get_Files_And_Folders(d, storage, folder);
  int rc = LIBMTP_Get_Errorstack(d) ? 3 : 0;
  for (LIBMTP_file_t *f = list; !rc && f; f = f->next) {
    if (!inventory_name(f->filename))
      continue;
    if (f->filetype != LIBMTP_FILETYPE_FOLDER) {
      printf("BOOK\t%s%s\n", prefix, f->filename);
    } else if (inventory_folder(f->filename)) {
      char *sub = NULL;
      if (asprintf(&sub, "%s%s/", prefix, f->filename) < 0) {
        rc = 3;
        break;
      }
      rc = inventory(d, storage, f->item_id, sub, parents, depth + 1);
      free(sub);
    }
  }
  release_files(list);
  return rc;
}
static int operate(LIBMTP_mtpdevice_t *d, int argc, char **argv) {
  if (LIBMTP_Get_Storage(d, LIBMTP_STORAGE_SORTBY_NOTSORTED))
    return 3;
  uint32_t folder = 0, storage = 0;
  for (LIBMTP_devicestorage_t *s = d->storage; s && !folder; s = s->next) {
    LIBMTP_file_t *root =
        LIBMTP_Get_Files_And_Folders(d, s->id, LIBMTP_FILES_AND_FOLDERS_ROOT);
    for (LIBMTP_file_t *f = root; f; f = f->next) {
      if (f->filetype == LIBMTP_FILETYPE_FOLDER && f->filename &&
          !strcasecmp(f->filename, "documents")) {
        folder = f->item_id;
        storage = s->id;
        break;
      }
    }
    release_files(root);
  }
  if (!folder)
    return 3;
  if (argc == 3 && !strcmp(argv[1], "list")) {
    uint32_t parents[64];
    return inventory(d, storage, folder, "", parents, 0);
  }
  int notes = argc == 4 && !strcmp(argv[1], "notes");
  if (notes) {
    LIBMTP_Clear_Errorstack(d);
    LIBMTP_file_t *list = LIBMTP_Get_Files_And_Folders(d, storage, folder);
    if (LIBMTP_Get_Errorstack(d)) {
      release_files(list);
      return 3;
    }
    // Only a successful directory read can establish that no clippings exist.
    int rc = 4;
    for (LIBMTP_file_t *f = list; f; f = f->next) {
      if (!f->filename || f->filetype == LIBMTP_FILETYPE_FOLDER)
        continue;
      if (!strcasecmp(f->filename, "My Clippings.txt")) {
        rc = 10;
        if (f->filesize < 64000000 &&
            !LIBMTP_Get_File_To_File(d, f->item_id, argv[3], NULL, NULL))
          rc = 0;
        break;
      }
    }
    release_files(list);
    return rc;
  }
  if (argc != 5 || strcmp(argv[1], "send") || strchr(argv[4], '/') ||
      argv[4][0] == '.')
    return 5;
  struct stat attr;
  if (stat(argv[3], &attr) || !S_ISREG(attr.st_mode) || attr.st_size <= 0)
    return 5;
  LIBMTP_file_t *list = LIBMTP_Get_Files_And_Folders(d, storage, folder);
  int exists = 0;
  for (LIBMTP_file_t *f = list; f; f = f->next)
    if (f->filename && !strcasecmp(f->filename, argv[4]))
      exists = 1;
  release_files(list);
  if (exists)
    return 6;
  LIBMTP_file_t *data = LIBMTP_new_file_t();
  if (!data)
    return 5;
  data->filename = strdup(argv[4]);
  data->parent_id = folder;
  data->storage_id = storage;
  data->filesize = attr.st_size;
  data->filetype = LIBMTP_FILETYPE_UNKNOWN;
  int result = LIBMTP_Send_File_From_File(d, argv[3], data, NULL, NULL);
  if (!result) {
    LIBMTP_file_t *loaded = LIBMTP_Get_Filemetadata(d, data->item_id);
    if (!loaded || loaded->filesize != (uint64_t)attr.st_size)
      result = 7;
    if (loaded)
      LIBMTP_destroy_file_t(loaded);
  }
  LIBMTP_destroy_file_t(data);
  return result;
}
int main(int argc, char **argv) {
  if (argc < 2)
    return 1;
  LIBMTP_Init();
  LIBMTP_raw_device_t *devices = NULL;
  int count = 0, result = 2;
  LIBMTP_error_number_t status = LIBMTP_Detect_Raw_Devices(&devices, &count);
  if (status != LIBMTP_ERROR_NONE)
    return status == LIBMTP_ERROR_NO_DEVICE_ATTACHED ? 2 : 8;
  for (int i = 0; i < count; i++) {
    if (devices[i].device_entry.vendor_id != AMAZON_VENDOR)
      continue;
    configure_device(&devices[i].device_entry);
    LIBMTP_mtpdevice_t *d = LIBMTP_Open_Raw_Device_Uncached(devices + i);
    if (!d) {
      result = 8;
      continue;
    }
    char *serial = LIBMTP_Get_Serialnumber(d), *model = LIBMTP_Get_Modelname(d);
    if (model && strcasestr(model, "kindle")) {
      if (!usable_serial(serial)) {
        free(serial);
        serial = usb_serial(&devices[i]);
      }
      if (!serial)
        result = 9;
      else if (!strcmp(argv[1], "scan")) {
        printf("LIBRUNE\t%s\t%s\n", serial, model);
        result = 0;
      } else if (argc >= 3 && !strcmp(serial, argv[2]))
        result = operate(d, argc, argv);
    }
    free(serial);
    free(model);
    LIBMTP_Release_Device(d);
    if (!result)
      break;
  }
  free(devices);
  return result;
}
