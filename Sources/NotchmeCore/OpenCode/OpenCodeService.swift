import Foundation

/// One local OpenCode service, as it registers itself in its state folder.
public struct OpenCodeService: Hashable, Sendable {
    public let url: URL
    public let pid: Int32
    public let password: String

    /// "service.json", or "service-<channel>.json" for a preview build.
    public static func isRegistration(_ name: String) -> Bool {
        name == "service.json" || name.hasPrefix("service-") && name.hasSuffix(".json")
    }

    /// nil unless the file is usable and the process it names runs.
    public static func read(_ file: URL) -> OpenCodeService? {
        var st = stat()
        guard lstat(file.path, &st) == 0, (st.st_mode & S_IFMT) == S_IFREG, let data = try? Data(contentsOf: file),
              let service = parse(data, owner: st.st_uid), kill(service.pid, 0) == 0
        else { return nil }

        return service
    }

    /// The password goes to this URL, so the file must be ours and the URL must stay on this machine.
    static func parse(_ data: Data, owner: uid_t, user: uid_t = getuid()) -> OpenCodeService? {
        guard owner == user, let json = JSON.parse(data),
              let url = json.first("url").flatMap({ URL(string: $0) }), url.scheme == "http",
              let host = url.host, Config.openCodeLoopbackHosts.contains(host),
              let pid = json["pid"]?.int.flatMap(Int32.init(exactly:)), pid > 0,
              let password = json.first("password")
        else { return nil }

        return OpenCodeService(url: url, pid: pid, password: password)
    }
}
