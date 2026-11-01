import Combine
import Foundation
import SwiftProtobuf

class MainViewModel: ViewModel {
    @IBOutlet
    weak var delegate: MainViewModelDelegate?

    private let authToken = KeychainWrapper.authToken
    private var cancellables = Set<AnyCancellable>()

    override func awakeFromNib() {
        super.awakeFromNib()

        NotificationCenter.default
            .publisher(for: FPUser.currentDidConnectNotification)
            .receive(on: RunLoop.main)
            .sink { [unowned self] _ in retrieveMe() }
            .store(in: &cancellables)

        NotificationCenter.default
            .publisher(for: FPUser.currentShouldBeReloadedNotification)
            .receive(on: RunLoop.main)
            .sink { [unowned self] _ in retrieveMe() }
            .store(in: &cancellables)

        NotificationCenter.default
            .publisher(for: FPUser.wasBlockedNotification)
            .receive(on: RunLoop.main)
            .sink { [unowned self] _ in retrieveMe() }
            .store(in: &cancellables)

        NotificationCenter.default
            .publisher(for: FPUser.wasUnblockedNotification)
            .receive(on: RunLoop.main)
            .sink { [unowned self] _ in retrieveMe() }
            .store(in: &cancellables)
    }

    func confirmActivation(with token: String) {
        let request = FPConnectionToken.with {
            $0.token = token
            $0.client = .default
        }
        Task { [weak self] in
            guard let self else { return }
            do {
                let response = try await accountService.confirmActivation(request)
                onConfirmActivation(token: response.token)
            } catch {
                delegate?.viewModel(self, didFailWithError: error, canAutoDisconnect: false)
            }
        }
    }

    func confirmConnection(with token: String) {
        let request = FPConnectionToken.with {
            $0.token = token
            $0.client = .default
        }
        Task { [weak self] in
            guard let self else { return }
            do {
                let response = try await accountService.confirmConnection(request)
                onConfirmConnection(token: response.token)
            } catch {
                delegate?.viewModel(self, didFailWithError: error, canAutoDisconnect: false)
            }
        }
    }

    func confirmEmailUpdate(with token: String) {
        let request = FPToken.with { $0.token = token }
        Task { [weak self] in
            guard let self else { return }
            do {
                _ = try await userService.confirmEmailUpdate(request)
                onConfirmEmailUpdate(token: token)
            } catch {
                delegate?.viewModel(self, didFailWithError: error, canAutoDisconnect: false)
            }
        }
    }

    func retrieveMe() {
        let request = Google_Protobuf_Empty()
        Task { [weak self] in
            guard let self else { return }
            do {
                let user = try await userService.retrieveMe(request)
                setCurrentUser(user)
            } catch {
                delegate?.viewModel(self, didFailWithError: error)
            }
        }
    }

    func acknowledgeComment(id: Data) {
        let request = FPId.with { $0.id = id }
        Task { [weak self] in
            guard let self else { return }
            do {
                _ = try await commentService.acknowledge(request)
                delegate?.mainViewModel(self, didAcknowledgeComment: id)
            } catch {
                delegate?.viewModel(self, didFailWithError: error)
            }
        }
    }

    func registerToken(token: String) {
        let request = FPMessagingToken.with {
            $0.service = .apns
            $0.token = token
        }
        Task { [weak self] in
            guard let self else { return }
            _ = try? await notificationService.registerToken(request)
            delegate?.mainViewModel(self, didRegisterToken: token)
        }
    }

    func tryRetrieveMe() {
        guard authToken.get() != nil else { return }
        retrieveMe()
    }

    private func onConfirmActivation(token: String) {
        if authToken.set(token.data(using: .utf8)!) {
            delegate?.mainViewModel(self, didConfirmActivationWithToken: token)
        } else {
            delegate?.viewModel(self, didFailWithError: KeychainError.set)
        }
    }

    private func onConfirmConnection(token: String) {
        if authToken.set(token.data(using: .utf8)!) {
            delegate?.mainViewModel(self, didConfirmConnectionWithToken: token)
        } else {
            delegate?.viewModel(self, didFailWithError: KeychainError.set)
        }
    }

    private func onConfirmEmailUpdate(token: String) {
        retrieveMe()
        delegate?.mainViewModel(self, didConfirmEmailUpdateWithToken: token)
    }
}

@objc
protocol MainViewModelDelegate: ViewModelDelegate {
    func mainViewModel(_ viewModel: MainViewModel, didConfirmActivationWithToken token: String)

    func mainViewModel(_ viewModel: MainViewModel, didConfirmConnectionWithToken token: String)

    func mainViewModel(_ viewModel: MainViewModel, didConfirmEmailUpdateWithToken token: String)

    func mainViewModel(_ viewModel: MainViewModel, didAcknowledgeComment id: Data)

    func mainViewModel(_ viewModel: MainViewModel, didRegisterToken token: String)
}
