import Foundation
import libsrt

/// The SRTConnection class create a two-way SRT connection.
public class SRTConnection: NSObject {
    /// SRT Library version
    public static let version: String = SRT_VERSION_STRING
    /// The URI passed to the SRTConnection.connect() method.
    public private(set) var uri: URL?
    /// This instance connect to server(true) or not(false)
    @objc public private(set) dynamic var connected = false
    /// Why the last open() failed or why the connection broke (libsrt's own text), nil while everything is fine.
    /// Updated on a background queue: dispatch to the main queue before showing it.
    @objc public private(set) dynamic var lastError: String?

    var socket: SRTSocket? {
        didSet {
            socket?.delegate = self
        }
    }
    var streams: [SRTStream] = []
    var clients: [SRTSocket] = []

    /// The SRT's performance data.
    public var performanceData: SRTPerformanceData {
        guard let socket else {
            return .zero
        }
        guard socket.status == SRTS_CONNECTED, socket.bstats() != SRT_ERROR else {
            return .zero
        }
        return SRTPerformanceData(mon: socket.perf)
    }

    /// Creates a new SRTConnection.
    override public init() {
        super.init()
        srt_startup()
    }

    deinit {
        streams.removeAll()
        srt_cleanup()
    }

    /// Open a two-way connection to an application on SRT Server.
    /// In caller mode this call blocks until the server answers or the connection times out:
    /// call it off the main thread. On failure `lastError` holds the reason.
    public func open(_ uri: URL?, mode: SRTMode = .caller) {
        lastError = nil
        guard let uri = uri, let scheme = uri.scheme, let host = uri.host, let port = uri.port, scheme.lowercased() == "srt" else {
            lastError = "Invalid SRT address (expected srt://host:port): \(uri?.absoluteString ?? "none")"
            return
        }
        self.uri = uri
        let options = SRTSocketOption.from(uri: uri)
        guard let addr = sockaddr_in(mode.host(host), port: UInt16(port)) else {
            lastError = "Unable to resolve SRT host: \(host)"
            return
        }
        let socket = SRTSocket()
        self.socket = socket
        do {
            try socket.open(addr, mode: mode, options: options)
        } catch {
            lastError = (error as? SRTError)?.message ?? String(describing: error)
            socket.close()
        }
    }

    /// Closes the connection from the server.
    public func close() {
        for client in clients {
            client.close()
        }
        for stream in streams {
            stream.close()
        }
        socket?.close()
        clients.removeAll()
    }

    private func sockaddr_in(_ host: String, port: UInt16) -> sockaddr_in? {
        var addr: sockaddr_in = .init()
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = CFSwapInt16BigToHost(UInt16(port))
        if inet_pton(AF_INET, host, &addr.sin_addr) == 1 {
            return addr
        }
        guard let hostent = gethostbyname(host), hostent.pointee.h_addrtype == AF_INET else {
            return nil
        }
        addr.sin_addr = UnsafeRawPointer(hostent.pointee.h_addr_list[0]!).assumingMemoryBound(to: in_addr.self).pointee
        return addr
    }
}

extension SRTConnection: SRTSocketDelegate {
    // MARK: SRTSocketDelegate
    func socket(_ socket: SRTSocket, status: SRT_SOCKSTATUS) {
        // Ignore late events from a socket this connection already replaced (close() then open()).
        guard socket === self.socket || clients.contains(where: { $0 === socket }) else {
            return
        }
        connected = socket.status == SRTS_CONNECTED
        if status == SRTS_BROKEN {
            lastError = "SRT connection lost"
        }
    }

    func socket(_ socket: SRTSocket, incomingDataAvailabled data: Data, bytes: Int32) {
        streams.first?.doInput(data.subdata(in: 0..<Data.Index(bytes)))
    }

    func socket(_ socket: SRTSocket, didAcceptSocket client: SRTSocket) {
        clients.append(client)
    }
}
