import Combine
import GRPCCore
import GRPCNIOTransportHTTP2
import UIKit

class ViewModel: NSObject {
    static let rpc = Rpc()
    var accountService: FPAccountService.Client<HTTP2ClientTransport.TransportServices>!
    var userService: FPUserService.Client<HTTP2ClientTransport.TransportServices>!
    var postService: FPPostService.Client<HTTP2ClientTransport.TransportServices>!
    var chapterService: FPChapterService.Client<HTTP2ClientTransport.TransportServices>!
    var commentService: FPCommentService.Client<HTTP2ClientTransport.TransportServices>!
    var notificationService: FPNotificationService.Client<HTTP2ClientTransport.TransportServices>!

    private var cancellables = Set<AnyCancellable>()

    override init() {
        super.init()
        setupServices()
        NotificationCenter.default
            .publisher(for: Rpc.didChangeChannelNotification)
            .sink { [unowned self] in onRpcDidChangeChannel($0) }
            .store(in: &cancellables)
    }

    private func onRpcDidChangeChannel(_ notification: Notification) {
        setupServices()
    }

    private func setupServices() {
        accountService = FPAccountService.Client(wrapping: Self.rpc.client)
        userService = FPUserService.Client(wrapping: Self.rpc.client)
        postService = FPPostService.Client(wrapping: Self.rpc.client)
        chapterService = FPChapterService.Client(wrapping: Self.rpc.client)
        commentService = FPCommentService.Client(wrapping: Self.rpc.client)
        notificationService = FPNotificationService.Client(wrapping: Self.rpc.client)
    }
}

@objc
protocol ViewModelDelegate where Self: UIViewController {
    func viewModel(_ viewModel: ViewModel, errorKeyForCode code: Int, withMessage message: String?) -> String?
}

extension ViewModelDelegate {
    func viewModel(_ viewModel: ViewModel, didFailWithError error: Error, canAutoDisconnect autoDisconnect: Bool = true) {
        DispatchQueue.main.async {
            self.onFailure(viewModel: viewModel, error: error, canAutoDisconnect: autoDisconnect)
        }
    }

    private func onFailure(viewModel: ViewModel, error: Error, canAutoDisconnect autoDisconnect: Bool) {
        let key: String?
        guard let status = error as? RPCError else {
            return presentBasicAlert(text: "Error", feedback: .error)
        }

        switch (status.code, autoDisconnect) {
        case (.unavailable, _):
            key = "Error.Unavailable"

        case (.unauthenticated, true):
            if KeychainWrapper.authToken.get() != nil {
                presentBasicAlert(text: "Error.Autodisconnect", feedback: .error)
            }

            key = nil

            if UIApplication.shared.applicationState == .active {
                _ = KeychainWrapper.authToken.delete()
                setCurrentUser(nil)
            }

        default:
            key = self.viewModel(viewModel, errorKeyForCode: status.code.rawValue, withMessage: status.message)
        }

        if let key {
            presentBasicAlert(text: key, feedback: .error)
        }
    }
}
