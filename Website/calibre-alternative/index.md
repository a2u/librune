# Librune vs. Calibre for Mac and Kindle

Librune is a Calibre alternative for people who read on a Mac and send DRM-free EPUBs to a Kindle over USB. Calibre is a better fit for readers who manage several device types, edit ebook internals, or share a library through a web browser.

## Key differences

| Feature | Librune | Calibre |
| --- | --- | --- |
| Desktop platforms | Apple silicon, macOS 14 or later | macOS, Windows, Linux |
| USB transfers | Kindle, with an offline queue and optional sending on reconnect | Kindle and other supported ebook readers |
| EPUB conversion | Local KFX and AZW3 output through the bundled boko converter | Built-in AZW3 and many other formats, with additional formats available through plugins |
| KFX workflow | Choose KFX and send. No Calibre or Kindle Previewer installation required. | The KFX Output plugin uses Kindle Previewer to convert EPUBs. |
| Editing | Library metadata, tags, and covers | Library metadata and an editor for EPUB and AZW3 content |
| Library access | Local Mac library and ZIP backups | Desktop library with an optional Content server for browser access |

## Can I send an EPUB to a Kindle without Calibre?

Yes. Import a DRM-free EPUB into Librune, pair your Kindle over USB, select KFX or AZW3, and click **Send to Kindle**. Librune converts a temporary copy on your Mac and preserves the original. New libraries default to KFX. Queued books use the format selected at transfer time. Kindle devices using MTP require libmtp and libusb.

## Can I try Librune alongside Calibre?

Yes. Export a few DRM-free EPUBs from Calibre with **Save to disk**, then drag those files into Librune. Librune imports copies. This does not migrate Calibre's database, custom columns, or reading history. Close any app using the Kindle's MTP connection before connecting from Librune.

## References

- [Librune overview](../index.md)
- [Librune source and build instructions](https://github.com/a2u/librune#build-from-source)
- [Calibre downloads](https://calibre-ebook.com/download)
- [Calibre formats and devices](https://manual.calibre-ebook.com/faq.html)
- [Calibre book editor](https://manual.calibre-ebook.com/edit.html)
- [Calibre Content server](https://manual.calibre-ebook.com/server.html)
- [Calibre Save to disk](https://manual.calibre-ebook.com/gui.html#save-to-disk)
- [KFX Output plugin](https://www.mobileread.com/forums/showthread.php?t=272407)
