# Librune

Librune is a native macOS app for organizing ebooks, reading, collecting notes, and sending books to a Kindle over USB. It is written in Swift and SwiftUI.

## Requirements

- Apple silicon Mac running macOS 14 or later.
- Kindle devices using MTP require the libmtp and libusb libraries.
- The app includes the boko converter. EPUB conversion works without Calibre, Kindle Previewer, or an online conversion service.
- Optional on-device tag suggestions require Apple Intelligence on a compatible Mac with macOS 26 or later.

## Library and reading

- Import EPUB, PDF, AZW, AZW3, MOBI, KFX, and TXT files. Watch a folder to import new books automatically.
- Read EPUB and PDF directly. Other supported formats use a text view.
- Search books by metadata or full text, edit book details and covers, and filter by author, series, genre, tag, or format.
- Save highlights and notes, import Kindle clippings from `My Clippings.txt`, and export notes as Markdown.
- Choose from seven visual themes. The app supports English, German, French, Russian, and Ukrainian.

## How to send an EPUB to Kindle

1. Import a DRM-free EPUB into Librune.
2. Connect and unlock your Kindle over USB. Confirm pairing on first use.
3. Choose KFX or AZW3 and click **Send to Kindle**. KFX is the default for new libraries.
4. If the Kindle is disconnected, Librune queues the book. The format selected at transfer time applies to queued books. Automatic sending on reconnect is optional.

Librune works on a temporary copy and preserves the original EPUB. Its Kindle inventory covers local files on the connected device. It cannot list cloud-only titles or delete books from the device. It does not remove DRM.

## Privacy and backups

Reading, search, conversion, notes, and USB transfers work offline. OPDS catalog browsing and book downloads use HTTPS. A manual Open Library lookup sends an ISBN or the title and author, plus the language code when available. ZIP backups include books, covers, notes, and library state.

## Links

- [Librune website](./)
- [Librune vs. Calibre](calibre-alternative/index.md)
- [Source code and build instructions](https://github.com/a2u/librune#build-from-source)
