import Foundation
import IOKit

/// Watch USB attachment lifetimes. Registry IDs only suppress duplicate
/// prompts. Pairing and transfers still require the serial from Kindle.scan().
@MainActor
final class KindleMonitor {
    private let changed: (Set<UInt64>) -> Void
    private var port: IONotificationPortRef?
    private var arrivals: io_iterator_t = 0
    private var departures: io_iterator_t = 0
    private var attached = Set<UInt64>()

    init(changed: @escaping (Set<UInt64>) -> Void) {
        self.changed = changed
    }

    func start() {
        guard port == nil, let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
        self.port = port
        let context = Unmanaged.passUnretained(self).toOpaque()
        let callback: IOServiceMatchingCallback = { context, iterator in
            guard let context else { return }
            MainActor.assumeIsolated {
                Unmanaged<KindleMonitor>.fromOpaque(context).takeUnretainedValue().drain(iterator)
            }
        }
        let match = [
            "IOProviderClass": "IOUSBHostDevice",
            "IOPropertyMatch": ["idVendor": 0x1949]
        ] as CFDictionary
        guard IOServiceAddMatchingNotification(
            port, kIOTerminatedNotification, match, callback, context, &departures
        ) == KERN_SUCCESS else { stop(); return }
        drain(departures)
        guard IOServiceAddMatchingNotification(
            port, kIOFirstMatchNotification, match, callback, context, &arrivals
        ) == KERN_SUCCESS else { stop(); return }
        CFRunLoopAddSource(CFRunLoopGetMain(), IONotificationPortGetRunLoopSource(port).takeUnretainedValue(), .commonModes)
        drain(arrivals) // Includes a Kindle already plugged in at launch.
    }

    private func drain(_ iterator: io_iterator_t) {
        let before = attached
        while true {
            let service = IOIteratorNext(iterator)
            guard service != 0 else { break }
            defer { IOObjectRelease(service) }
            var id: UInt64 = 0
            guard IORegistryEntryGetRegistryEntryID(service, &id) == KERN_SUCCESS else { continue }
            if iterator == departures {
                attached.remove(id)
            } else {
                let name = IORegistryEntryCreateCFProperty(
                    service, "USB Product Name" as CFString, kCFAllocatorDefault, 0
                )?.takeRetainedValue() as? String
                if name?.localizedCaseInsensitiveContains("Kindle") == true { attached.insert(id) }
            }
        }
        if before != attached { changed(attached) }
    }

    func stop() {
        guard let port else { return }
        CFRunLoopRemoveSource(CFRunLoopGetMain(), IONotificationPortGetRunLoopSource(port).takeUnretainedValue(), .commonModes)
        if arrivals != 0 { IOObjectRelease(arrivals) }
        if departures != 0 { IOObjectRelease(departures) }
        arrivals = 0
        departures = 0
        IONotificationPortDestroy(port)
        self.port = nil
        attached.removeAll()
    }
}
