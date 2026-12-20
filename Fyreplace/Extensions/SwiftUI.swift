import SwiftUI

#if os(macOS)
    extension NSTextContentType {
        static var email: NSTextContentType? {
            if #available(macOS 14, *) {
                .emailAddress
            } else {
                nil
            }
        }
    }
#else
    extension UITextContentType {
        static var email: UITextContentType? {
            .emailAddress
        }
    }
#endif

extension View {
    func onDeepLink(perform action: @escaping (URL) -> Void) -> some View {
        return onOpenURL(perform: action)
            .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) {
                if let url = $0.webpageURL {
                    action(url)
                }
            }
    }

    func onChangeCompat<V: Equatable>(of value: V, perform action: @escaping (V) -> Void) -> some View {
        if #available(iOS 17, macOS 14, *) {
            return onChange(of: value) { _, newValue in action(newValue) }
        } else {
            return onChange(of: value, perform: action)
        }
    }
}

extension Label where Title == Text, Icon == Image {
    init(_ destination: Destination) {
        self.init(destination.titleKey, systemImage: destination.icon)
    }
}
