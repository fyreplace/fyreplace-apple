import Combine
import Foundation
import SwiftProtobuf

class SettingsViewModel: ViewModel {
    @IBOutlet
    weak var delegate: SettingsViewModelDelegate?

    @Published
    private(set) var user: FPUser?

    @Published
    private(set) var blockedUsers: UInt32 = 0

    private var cancellables = Set<AnyCancellable>()

    override func awakeFromNib() {
        super.awakeFromNib()
        reloadUser()

        NotificationCenter.default
            .publisher(for: FPUser.currentDidChangeNotification)
            .receive(on: RunLoop.main)
            .sink { [unowned self] _ in reloadUser() }
            .store(in: &cancellables)

        NotificationCenter.default
            .publisher(for: FPUser.wasBlockedNotification)
            .receive(on: RunLoop.main)
            .sink { [unowned self] _ in blockedUsers += 1 }
            .store(in: &cancellables)

        NotificationCenter.default
            .publisher(for: FPUser.wasUnblockedNotification)
            .receive(on: RunLoop.main)
            .sink { [unowned self] _ in blockedUsers -= 1 }
            .store(in: &cancellables)
    }

    func updateAvatar(image: Data?) {
        Task { [weak self] in
            guard let self else { return }
            do {
                let updatedImage = try await userService.updateAvatar { writer in
                    try await writer.upload(image)
                }
                onUpdateAvatar(updatedImage)
            } catch {
                delegate?.viewModel(self, didFailWithError: error)
            }
        }
    }

    func sendEmailUpdateEmail(email: String) {
        let request = FPEmail.with { $0.email = email }
        Task { [weak self] in
            guard let self else { return }
            do {
                _ = try await userService.sendEmailUpdateEmail(request)
                delegate?.settingsViewModel(self, didSendEmailUpdateEmail: email)
            } catch {
                delegate?.viewModel(self, didFailWithError: error)
            }
        }
    }

    func logout() {
        Task { [weak self] in
            guard let self else { return }
            do {
                _ = try await accountService.disconnect(FPId())
                onLogout()
            } catch {
                delegate?.viewModel(self, didFailWithError: error)
            }
        }
    }

    func delete() {
        let request = Google_Protobuf_Empty()
        Task { [weak self] in
            guard let self else { return }
            do {
                _ = try await accountService.delete(request)
                onDelete()
            } catch {
                delegate?.viewModel(self, didFailWithError: error)
            }
        }
    }

    private func reloadUser() {
        user = currentUser
        blockedUsers = user?.blockedUsers ?? 0
    }

    private func onUpdateAvatar(_ image: FPImage) {
        delegate?.settingsViewModel(self, didUpdateAvatar: image.url)
        user?.profile.avatar = image
    }

    private func onLogout() {
        _ = KeychainWrapper.authToken.delete()
        setCurrentUser(nil)
        delegate?.settingsViewModelDidLogout(self)
    }

    private func onDelete() {
        _ = KeychainWrapper.authToken.delete()
        setCurrentUser(nil)
        delegate?.settingsViewModelDidDelete(self)
    }
}

@objc
protocol SettingsViewModelDelegate: ViewModelDelegate {
    func settingsViewModel(_ viewModel: SettingsViewModel, didUpdateAvatar url: String)

    func settingsViewModel(_ viewModel: SettingsViewModel, didSendEmailUpdateEmail email: String)

    func settingsViewModelDidLogout(_ viewModel: SettingsViewModel)

    func settingsViewModelDidDelete(_ viewModel: SettingsViewModel)
}
