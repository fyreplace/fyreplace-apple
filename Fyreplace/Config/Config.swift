import OpenAPIURLSession
import SwiftUI

struct Config {
    static let `default` = Config(from: Bundle.main)

    let version: Version
    let app: App
    let sentry: Sentry

    init(from bundle: Bundle) {
        let data = required(bundle.infoDictionary, "Info.plist")
        version = .init(
            build: required(data.string("CFBundleVersion"), "CFBundleVersion"),
            marketing: required(data.string("CFBundleShortVersionString"), "CFBundleShortVersionString")
        )
        app = .init(required(data.dictionary("App"), "App"))
        sentry = .init(required(data.dictionary("Sentry"), "Sentry"))
    }

    struct Version {
        let build: String
        let marketing: String
        var environment: String {
            switch build.split(separator: ".").last {
            case "3": "main"
            case "2": "hotfix"
            case "1": "release"
            default: "dev"
            }
        }
    }

    struct App {
        let name: String
        let info: Info
        let api: Api

        init(_ data: [String: Any]) {
            name = required(data.string("Name"), "App.Name")
            info = .init(required(data.dictionary("Info"), "App.Info"))
            api = .init(required(data.dictionary("Api"), "App.Api"))
        }

        struct Info {
            let website: URL
            let termsOfService: URL
            let privacyPolicy: URL
            let sourceCode: URL

            init(_ data: [String: Any]) {
                website = required(data.url("Website"), "App.Info.Website")
                termsOfService = required(data.url("TermsOfService"), "App.Info.TermsOfService")
                privacyPolicy = required(data.url("PrivacyPolicy"), "App.Info.PrivacyPolicy")
                sourceCode = required(data.url("SourceCode"), "App.Info.SourceCode")
            }
        }

        struct Api {
            let main: URL
            let dev: URL
            let local: URL

            init(_ data: [String: Any]) {
                main = required(data.url("Main"), "App.Api.Main")
                dev = required(data.url("Dev"), "App.Api.Dev")
                local = required(data.url("Local"), "App.Api.Local")
            }

            func url(for environment: ServerEnvironment) -> URL {
                return switch environment {
                case .main:
                    main
                case .dev:
                    dev
                case .local:
                    local
                }
            }

            func client(for environment: ServerEnvironment) -> Client {
                let configuration = URLSessionConfiguration.default
                configuration.waitsForConnectivity = true

                #if os(iOS)
                    configuration.multipathServiceType = .handover
                #endif

                return Client(
                    serverURL: url(for: environment),
                    configuration: .init(dateTranscoder: .iso8601WithFractionalSeconds),
                    transport: URLSessionTransport(
                        configuration: .init(session: .init(configuration: configuration))
                    ),
                    middlewares: [RequestIdMiddleware(), AuthenticationMiddleware()]
                )
            }
        }
    }

    struct Sentry {
        let dsn: String?

        init(_ data: [String: Any]) {
            dsn = data.string("Dsn")
        }
    }
}

extension [String: Any] {
    fileprivate func string(_ key: String) -> String? {
        return self[key] as? String
    }

    fileprivate func url(_ key: String) -> URL? {
        guard let s = string(key) else { return nil }
        return .init(string: s)
    }

    fileprivate func dictionary(_ key: String) -> [String: Any]? {
        return self[key] as? [String: Any]
    }
}

private func required<T>(
    _ value: T?,
    _ key: String,
    file: StaticString = #fileID,
    line: UInt = #line
) -> T {
    guard let value else {
        preconditionFailure("Missing required configuration value: \(key)", file: file, line: line)
    }
    return value
}

private struct ConfigEnvironmentKey: EnvironmentKey {
    static let defaultValue = Config(from: Bundle.main)
}

extension EnvironmentValues {
    var config: Config {
        get { self[ConfigEnvironmentKey.self] }
        set { self[ConfigEnvironmentKey.self] = newValue }
    }
}
