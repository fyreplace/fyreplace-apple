import GRPCCore

extension FPUserService.Client: ItemListerService {
    typealias Item = FPProfile
    typealias Items = FPProfiles

    func listItems(
        type: Int,
        requestProducer: @Sendable @escaping (RPCWriter<FPPage>) async throws -> Void,
        onResponse: @Sendable @escaping (FPProfiles) -> Void
    ) async throws {
        _ = try await listBlocked(requestProducer: requestProducer) { response in
            try await self.consume(response: response, onResponse: onResponse)
        }
    }
}
