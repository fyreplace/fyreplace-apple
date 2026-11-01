import UIKit

class LinkTextView: UITextView {
    override func awakeFromNib() {
        super.awakeFromNib()
        setup()
    }

    func setup() {
        delegate = self
    }
}

extension LinkTextView: UITextViewDelegate {
    func textView(_ textView: UITextView, primaryActionFor textItem: UITextItem, defaultAction: UIAction) -> UIAction? {
        guard case .link(let url) = textItem.content else { return defaultAction }
        let hostsString = Bundle.main.infoDictionary!["FPLinkHosts"] as! String
        let hosts: [String?] = hostsString.split(separator: ";").map { String($0) }
        guard (url.scheme == "https" && hosts.contains(url.host)) || url.scheme == "fyreplace"
        else { return defaultAction }
        UIApplication.shared.open(url: url)
        return nil
    }
}
