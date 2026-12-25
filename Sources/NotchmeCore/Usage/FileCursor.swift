import Foundation

/// How far a JSONL file is read.
struct FileCursor {
    private var inode: UInt64 = 0
    private var size: UInt64 = 0
    private var offset: UInt64 = 0

    /// Gives each new complete line and its offset to `line`. Reads in chunks: a transcript can be gigabytes.
    mutating func read(_ url: URL, line: (Data, UInt64) -> Void) {
        var info = stat()
        guard stat(url.path, &info) == 0 else { return }

        // Another file at this path, or a shorter one: from the start.
        if UInt64(info.st_ino) != inode || info.st_size < size { offset = 0 }
        (inode, size) = (UInt64(info.st_ino), UInt64(info.st_size))

        guard offset < size, let file = try? FileHandle(forReadingFrom: url) else { return }
        defer { try? file.close() }
        guard (try? file.seek(toOffset: offset)) != nil else { return }

        var rest = Data()

        while autoreleasepool(invoking: {
            guard let chunk = try? file.read(upToCount: Config.usageReadChunkBytes), !chunk.isEmpty else { return false }

            // Only the new bytes are searched: a line can be many chunks long.
            var from = rest.count
            var start = 0
            rest.append(chunk)

            while let end = rest[from...].firstIndex(of: 0x0A) {
                line(rest[start..<end], offset)
                offset += UInt64(end - start + 1)
                start = end + 1
                from = start
            }

            // A line that has no end yet is not counted in the offset.
            rest = Data(rest[start...])
            return true
        }) {}
    }
}
