# Librune

Librune is a native macOS app for organizing ebooks, reading and taking notes, and sending books to a Kindle over USB. It converts DRM-free EPUBs to KFX or AZW3 on your Mac. You can queue books while your Kindle is disconnected.

[Build from source](#build-from-source) · [Send to Kindle](#send-to-kindle) · [Run the website](#run-the-website)

![Librune library on macOS with the Nuit’s Sky theme and a connected Kindle](Website/assets/en/nuit.webp)

## Build from source

The current build targets Apple silicon Macs running macOS 14 or later. You’ll need Xcode with Swift 6, Homebrew with `libmtp` and `libusb`, and Rust 1.91 or later with Cargo.

```sh
git clone https://github.com/a2u/librune.git
cd librune
swift package resolve
```

Librune runs [boko](https://github.com/zacharydenton/boko/pull/43) as a separate local converter. Fetch the pinned revision and its dependencies before running the offline build script.

```sh
git init .build/boko-source
git -C .build/boko-source fetch --depth=1 https://github.com/zacharydenton/boko.git 0ca66cb7152c398244e992f947f63c35a373d695
git -C .build/boko-source checkout --detach FETCH_HEAD
cargo fetch --locked --manifest-path .build/boko-source/Cargo.toml
BOKO_CHECKOUT="$PWD/.build/boko-source" Tools/boko.sh
Tools/test
Tools/package release
```

Open `build/Librune.app` to run the ad hoc signed build locally. To capture screenshots, run `Tools/preview en`. The preview uses a separate app identifier and a temporary library of generated books. It saves screenshots to `.build/LibruneShots`.

The repository includes the [Swift and SwiftUI app](App), [tests](Tests), [build tools](Tools), [artwork](Art), and [website](Website). See [third-party notices](THIRD_PARTY.md) for dependency versions and licenses.

## Organize your library

Choose a language on first launch. You can switch between English, German, French, Russian, and Ukrainian in Settings.

- **Import books.** Drag files into the window or choose **Import**. Librune accepts EPUB, PDF, AZW, AZW3, MOBI, KFX, and TXT. It keeps local copies and detects duplicates by their SHA-256 hashes.
- **Watch a folder.** Choose **Add folder** to import new books automatically. Librune scans watched folders and their subfolders at launch and monitors changes while running. Dragging a folder into the window imports its contents once. Use **Rescan** for a manual check.
- **Find a book.** Combine sidebar filters for author, series, genre, tag, and format. Press ⌘F to search the current section. Enable **Search inside books** to build a local text cache on the first search.
- **Edit details.** Click a cover or list row to edit metadata, tags, and artwork. Press ⌘S to save or Esc to close. Reading or sending from the details panel saves pending edits first.
- **Manage multiple books.** Use **Select** to send books or move them to Trash. Trashing a book removes it from the send queue and keeps a recoverable local copy. Removing a watched folder or deleting a source file leaves imported copies in the library.

### Reading and notes

The EPUB reader displays chapters, basic formatting, and illustrations. It disables scripts, external resources, and publisher styles. PDFs open in PDFKit. Other supported formats use a text view.

Select a passage and choose **New note** to save a highlight and a comment. Search the notebook by text or color, copy passages, or export notes as Markdown. Highlights may appear in the wrong place when a passage repeats or spans several markup elements.

### Optional tag suggestions

On compatible Macs running macOS 26 or later, **Suggest tags** uses an on-device Apple Intelligence model. It receives the title, author, series, and genre. For EPUB, PDF, and TXT, it can also use a description or an excerpt of up to 1,400 characters.

If the model does not support the interface language, Librune requests English tags. The model may also have trouble with the book’s language. Choose the suggestions you want and save the details panel. The original book stays unchanged.

### Appearance

Click the palette or press ⇧⌘Y to preview seven themes. Pines is the default. Click a thumbnail to save a theme, or press Play to cycle through them every five seconds. Choose **Use this style** to keep a preview. Press Esc to return to the saved theme.

Animations pause when the app is inactive or Reduce Motion is enabled in macOS. Press ⌃⌘S to toggle the sidebar. Librune remembers your choice.

## Send to Kindle

1. Connect and unlock one Kindle over USB. Confirm pairing the first time. Librune reconnects to a known Kindle automatically, including when you start the app with the device attached.
2. Choose **KFX** or **AZW3** beside the library search field or in the Kindle tab. New libraries default to KFX. Librune uses the format selected at transfer time, including for queued EPUBs. Changing the setting leaves existing device copies untouched.
3. Click **Send to Kindle** on a book. If the device is offline, the book stays in the queue. Enable **Send queued books on reconnect** to transfer pending books automatically. Click **Queued ×** to cancel a pending transfer.
4. Choose **Import Kindle notes** to read `My Clippings.txt`. Repeated imports skip duplicates. If the file is missing, Librune keeps the connection open.

### Check what’s on the device

Click the Kindle status in the library to search the device inventory by filename, title, format, or recognized author. Refreshing this inventory reads the file list only. Refreshing from the Kindle tab also processes the queue.

**Sent** shows books with a successful transfer in their history. **On Kindle** indicates that the last scan found a file with the book’s Librune identifier in its name. Renamed files and books transferred by other apps may appear only by filename. The inventory excludes hidden folders, `.sdr` directories, clippings, and cloud books without local files.

### Transfer behavior and troubleshooting

Librune writes books to `documents`. For both output formats it prepares a temporary EPUB, simplifies supported SVG cover wrappers, and converts directly linked opaque, nonanimated indexed PNGs to JPEG at their original resolution. These changes can increase the output size. The original stays in the library.

- To switch devices, choose **Forget Kindle** before pairing another Kindle.
- MTP transfers require `libmtp` and `libusb`. If another app is using the device, close it and choose **Connect Kindle**. Librune needs a device serial number for pairing and transfer.
- An MTP filename conflict blocks the write. Failed transfers remain queued for manual retry.
- If an older copy caused the Kindle to freeze, remove that copy using the Kindle’s menu, refresh the inventory, and choose **Send again**. Updating Librune leaves previously transferred files in place.

## Local data and backups

Librune stores its library in `~/Library/Application Support/PapyroNative` and retains the bundle identifier `app.papyro.native.mac` for compatibility with earlier builds.

Reading, notes, conversion, and USB transfers work offline. A manual Open Library lookup sends an ISBN or the title and author, plus the language code when available. Browsing OPDS 1 catalogs and downloading books use HTTPS. Personal book files stay on your Mac unless you transfer or export them.

**Export ZIP** in Settings includes books, covers, notes, and library state. Restoring an archive adds missing books and notes while preserving current records and settings. It does not start transfers. The `Recovery` directory holds up to 30 daily index snapshots. Keep a ZIP backup to preserve the book files themselves.

## Run the website

The [website](Website) is static. From the repository root, run the following command and open [localhost:4173](http://localhost:4173/).

```sh
python3 -m http.server 4173 --bind 127.0.0.1 --directory Website
```

The site opens in English by default and includes a Russian language option. The app and website remember their themes independently. For static hosting, serve the contents of `Website/`, including the fonts and licenses in `assets/fonts/`. The GitHub buttons link to the source repository. See [cover credits](Art/Website-covers.md) for the demo library.

## Current limitations

Librune does not support DRM, built-in OCR, full OPDS 2 browsing, automatic updates, or deleting files from a Kindle. The tests check KFX structure on macOS. Font rendering, cover thumbnails, firmware compatibility, and MTP transfers still need verification on a physical device.
