import GRPCCore

extension FPNotificationService.Client: ItemListerService {
    typealias Item = FPNotification
    typealias Items = FPNotifications

    func listItems(
        type: Int,
        requestProducer: @Sendable @escaping (RPCWriter<FPPage>) async throws -> Void,
        onResponse: @Sendable @escaping (FPNotifications) -> Void
    ) async throws {
        _ = try await list(requestProducer: requestProducer) { response in
            try await self.consume(response: response, onResponse: onResponse)
        }
    }
}
