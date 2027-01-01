import Combine
import Foundation
import GRPCCore
import GRPCNIOTransportHTTP2

class Rpc: NSObject {
    static let didChangeChannelNotification = Notification.Name("Rpc.channelChange")
    private(set) var client: GRPCClient<HTTP2ClientTransport.TransportServices>!
    private var runTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()

    override init() {
        super.init()
        client = makeClient()
        startClient()
        NotificationCenter.default
            .publisher(for: AppDelegate.didChangeEnvironmentNotification)
            .sink { [unowned self] in onAppDidChangeEnvironment($0) }
            .store(in: &cancellables)
    }

    deinit {
        runTask?.cancel()
        client?.beginGracefulShutdown()
    }

    private func onAppDidChangeEnvironment(_ notification: Notification) {
        runTask?.cancel()
        client.beginGracefulShutdown()
        client = makeClient()
        startClient()
        NotificationCenter.default.post(name: Self.didChangeChannelNotification, object: self)
    }

    private func startClient() {
        let client = client!
        runTask = Task {
            _ = try? await client.runConnections()
        }
    }

    private func makeClient() -> GRPCClient<HTTP2ClientTransport.TransportServices> {
        let hostKey = UserDefaults.standard.string(forKey: "app:environment") ?? Bundle.main.apiDefaultHostKey
        let host = Bundle.main.getString(hostKey)
        let port = switch host {
        case Bundle.main.apiHostLocal: Bundle.main.apiPortLocal
        case Bundle.main.apiHostDev: Bundle.main.apiPortDev
        case Bundle.main.apiHostMain: Bundle.main.apiPortMain
        default: 0
        }
        let transport = try! HTTP2ClientTransport.TransportServices.http2NIOTS(
            target: .dns(host: host, port: port),
            transportSecurity: host == Bundle.main.apiHostLocal ? .plaintext : .tls,
            config: .defaults(configure: { config in
                config.connection.keepalive = HTTP2ClientTransport.Config.Keepalive(
                    time: .seconds(30),
                    timeout: .seconds(20),
                    allowWithoutCalls: true
                )
            })
        )
        return GRPCClient(transport: transport, interceptors: makeInterceptors())
    }
}
