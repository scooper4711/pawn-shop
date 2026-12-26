import AppNotices
@testable import PawnShopUI
import Testing

struct AboutTests {
    @Test func aboutLinksToThePrivacyPolicy() {
        #expect(AboutInfo.pawnShop.privacyURL == HelpLinks.privacyPolicy)
        #expect(AboutInfo.pawnShop.panelText.contains(HelpLinks.privacyPolicy.absoluteString))
    }
}
