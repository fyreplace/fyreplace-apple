import GRPCCore

func makeInterceptors() -> [any ClientInterceptor] {
    return [RequestIdentificationInterceptor(), AuthenticationInterceptor()]
}
