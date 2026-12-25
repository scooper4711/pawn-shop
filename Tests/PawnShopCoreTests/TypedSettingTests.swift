import PawnShopCore
import Testing

@Suite("A setting while it is typed") struct TypedSettingTests {
    private func field(showing setting: String) -> TypedSetting {
        var field = TypedSetting()
        field.show(setting)
        return field
    }

    @Test func givesNothingToSaveWhenNothingWasTyped() {
        var field = field(showing: "model-a")
        #expect(field.takeChange() == nil)
    }

    @Test("What was typed is saved once, also a cleared field", arguments: ["model-b", ""])
    func givesATypedTextOnce(typed: String) {
        var field = field(showing: "model-a")
        field.text = typed
        #expect(field.takeChange() == typed)
        #expect(field.takeChange() == nil)
    }

    @Test func givesNothingToSaveWhenTheTextWasPutBack() {
        var field = field(showing: "model-a")
        field.text = "model-b"
        field.text = "model-a"
        #expect(field.takeChange() == nil)
    }

    @Test func showsANewSettingWithoutTakingItForTyping() {
        var field = field(showing: "model-a")
        field.show("model-c")
        #expect(field.text == "model-c")
        #expect(field.takeChange() == nil)
    }
}
