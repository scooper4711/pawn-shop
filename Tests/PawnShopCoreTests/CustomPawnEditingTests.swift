import CoreGraphics
import Foundation
import Testing
import ArtExtractionTestSupport
import SharedLibraries
@testable import PawnShopCore

@Suite struct CustomPawnEditingTests {
    let library: PawnLibrary

    init() throws {
        library = try PawnLibrary(folder: temporaryFolder())
    }

    @Test func aTinyCreatureStaysTinyWhenOnlyItsNameChanges() throws {
        let pawn = try library.addCustomPawn(NewCustomPawn(image: headRedImage(), name: "Imp", size: .tiny))
        try library.edit(pawn.id, CustomPawnEdit(name: "Grinning Imp"))
        #expect(library.pawn(id: pawn.id)?.name == "Grinning Imp")
        let stored = try storedSize(of: pawn.id)
        #expect(library.creatureSize(ofCustomPawn: pawn.id) == .tiny && stored == .tiny)
    }

    @Test func aCreatureWithoutASizeStaysWithout() throws {
        let pawn = try library.addCustomPawn(NewCustomPawn(image: headRedImage(), name: "Swarm"))
        try library.shared.setCustomCreatureSize(nil, id: pawn.id)
        _ = try library.refresh()
        let art = CustomArt(imageFile: "", showsName: false)
        try library.edit(pawn.id, CustomPawnEdit(name: "Rat Swarm", art: art))
        let stored = try storedSize(of: pawn.id)
        #expect(library.creatureSize(ofCustomPawn: pawn.id) == nil && stored == nil)
        #expect(library.pawn(id: pawn.id)?.size == .medium)
    }

    @Test func aNewSizeGoesToTheCreatureInEveryApp() throws {
        let pawn = try library.addCustomPawn(NewCustomPawn(image: headRedImage(), name: "Ogre"))
        try library.edit(pawn.id, CustomPawnEdit(size: .large))
        let stored = try storedSize(of: pawn.id)
        #expect(library.pawn(id: pawn.id)?.size == .large && stored == .large)
    }

    @Test func keepsTheImageAndSavesHowItSits() throws {
        let pawn = try library.addCustomPawn(NewCustomPawn(image: headRedImage(), name: "Hero"))
        guard case .custom(let before) = pawn.art else { Issue.record("not custom art"); return }
        let placed = CustomArt(imageFile: "ignored.png", focus: CGPoint(x: 0.1, y: 0.9), showsName: false,
                               scaling: .fit)
        try library.edit(pawn.id, CustomPawnEdit(art: placed))
        let edited = try #require(library.pawn(id: pawn.id))
        guard case .custom(let after) = edited.art else { Issue.record("not custom art"); return }
        #expect(after.imageFile == before.imageFile && after.focus == placed.focus)
        #expect(!after.showsName && after.scaling == .fit)
        #expect(library.customImageURL(of: edited)?.lastPathComponent == before.imageFile)
    }

    @Test func ignoresABlankNameAndPawnsThatAreNotCustom() throws {
        let pawn = try library.addCustomPawn(NewCustomPawn(image: headRedImage(), name: "Hero"))
        try library.edit(pawn.id, CustomPawnEdit(name: "  "))
        try library.edit(UUID(), CustomPawnEdit(name: "Nobody"))
        #expect(library.pawn(id: pawn.id)?.name == "Hero" && !library.hasStatBlock(pawn.id))
    }

    private func storedSize(of id: UUID) throws -> CreatureSize? {
        try library.shared.customCreatures().first { $0.id == id }?.size
    }
}
