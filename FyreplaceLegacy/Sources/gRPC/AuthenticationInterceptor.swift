import Foundation
import GRPCCore

struct AuthenticationInterceptor: ClientInterceptor {
    private let authToken = KeychainWrapper.authToken

    func intercept<Input: Sendable, Output: Sendable>(
        request: StreamingClientRequest<Input>,
        context: ClientContext,
        next: (StreamingClientRequest<Input>, ClientContext) async throws -> StreamingClientResponse<Output>
    ) async throws -> StreamingClientResponse<Output> {
        var request = request
        if let data = authToken.get(), let token = String(data: data, encoding: .utf8) {
            request.metadata.addString("Bearer \(token)", forKey: "authorization")
        }
        return try await next(request, context)
    }
}
