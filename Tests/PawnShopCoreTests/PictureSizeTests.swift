import CoreGraphics
import Foundation
import Testing
@testable import PawnShopCore

/// The picture size slider (#21): its geometry, how it is stored next to fit and fill, and how it syncs with
/// versions that know only fit and fill.
@Suite struct PictureSizeTests {
    let frame = CGRect(x: 10, y: 20, width: 100, height: 100)
    let wide = CGSize(width: 200, height: 100)

    @Test func theEndsAreTodaysFitAndFill() {
        for focus in [CGPoint(x: 0.5, y: 0.5), CGPoint(x: 0, y: 1), CGPoint(x: 0.8, y: 0.2)] {
            for image in [wide, CGSize(width: 60, height: 300), CGSize(width: 100, height: 100)] {
                #expect(ArtFraming(scale: ArtFraming.fit, focus: focus).rect(for: image, in: frame)
                        == PawnRenderer.artRect(for: image, in: frame, focus: focus, scaling: .fit))
                #expect(ArtFraming(scale: ArtFraming.fill, focus: focus).rect(for: image, in: frame)
                        == PawnRenderer.artRect(for: image, in: frame, focus: focus, scaling: .fill))
            }
        }
    }

    @Test func sizesBetweenAndBeyond() {
        // Fitting scales the wide picture by 0.5, filling by 1.
        #expect(ArtFraming(scale: 0.5).rect(for: wide, in: frame).size == CGSize(width: 150, height: 75))
        #expect(ArtFraming(scale: 2).rect(for: wide, in: frame).size == CGSize(width: 400, height: 200))
        #expect(ArtFraming(scale: 9).rect(for: wide, in: frame).size == CGSize(width: 400, height: 200), "clamped")
        let below = ArtFraming(scale: 0.999).rect(for: wide, in: frame).width
        let above = ArtFraming(scale: 1.001).rect(for: wide, in: frame).width
        #expect(abs(below - above) < 0.5, "no jump at fill")
    }

    @Test func theSliderKeepsFitOrFillAtItsNearestEnd() {
        var art = CustomArt(imageFile: "a.png", focus: CGPoint(x: 0.2, y: 0.7))
        #expect(art.scale == nil && art.framing.scale == ArtFraming.fill)
        art.setScale(0.3)
        #expect(art.scaling == .fit && art.framing.scale == 0.3 && art.focus == CGPoint(x: 0.2, y: 0.7))
        art.setScale(1.6)
        #expect(art.scaling == .fill)
        #expect(CustomArt(imageFile: "a.png", scaling: .fit).framing.scale == ArtFraming.fit)
    }

    @Test func thePictureAreaSlidesFromAboveTheNameToTheWholeFace() {
        var art = CustomArt(imageFile: "a.png", scaling: .fit)
        #expect(PawnRenderer.artArea(for: art, named: "Ogre", in: frame)
                == PawnRenderer.areaAboveName("Ogre", in: frame))
        art.setScale(ArtFraming.fill)
        #expect(PawnRenderer.artArea(for: art, named: "Ogre", in: frame) == frame)
        art.setScale(0.5)
        let half = PawnRenderer.artArea(for: art, named: "Ogre", in: frame)
        #expect(half.height > PawnRenderer.areaAboveName("Ogre", in: frame).height && half.height < frame.height)
    }

    @Test func artWithoutAScaleReadsAsBeforeAndAScaleIsSavedOnlyWhenSet() throws {
        let old = Data(#"{"imageFile":"a.png","focus":[0.5,0.5],"showsName":true,"scaling":"fit"}"#.utf8)
        let art = try JSONDecoder().decode(CustomArt.self, from: old)
        #expect(art.scale == nil && art.framing.scale == ArtFraming.fit)
        #expect(String(bytes: try JSONEncoder().encode(art), encoding: .utf8)?.contains("scale\"") == false)
        var zoomed = art
        zoomed.setScale(1.5)
        #expect(try JSONDecoder().decode(CustomArt.self, from: JSONEncoder().encode(zoomed)) == zoomed)
    }

    /// 2.2.0's decoder reads only the keys it knows, so it shows a zoomed picture filled.
    @Test func anOlderVersionReadsAZoomedPicture() throws {
        struct ArtBefore21: Decodable {
            var imageFile: String
            var focus: CGPoint
            var showsName: Bool
            var scaling: ArtScaling?
        }
        var art = CustomArt(imageFile: "a.png")
        art.setScale(1.5)
        let read = try JSONDecoder().decode(ArtBefore21.self, from: JSONEncoder().encode(art))
        #expect(read.scaling == .fill && read.imageFile == "a.png")
    }
}

/// Maud's merge rule for `scale`: a record from a version without the slider keeps the size here while its fit or
/// fill is the size's nearest end, and replaces the settings whole otherwise.
@Suite struct PictureSizeSyncTests {
    let mac: SyncDevice
    let pad: SyncDevice

    init() throws {
        mac = try SyncDevice()
        pad = try SyncDevice()
    }

    /// A hero on both devices, sized on the Mac to `scale`.
    func sizedHero(_ scale: CGFloat) throws -> Pawn {
        let hero = try mac.addHero()
        guard case .custom(var art) = hero.art else { throw CancellationError() }
        art.setScale(scale)
        try mac.library.edit(hero.id, PawnEdit(art: art))
        try pad.receiveCreature(of: hero)
        _ = try pad.library.applyRemote([.saved(try mac.send(hero))])
        return hero
    }

    /// A record as a version without the slider sends it: the settings here with `scaling` set, and no scale.
    func olderRecord(of hero: Pawn, scaling: ArtScaling, tags: [String] = []) throws -> CustomPawnChange {
        var settings = try #require(pad.library.own.pawnSettings[hero.id.uuidString])
        settings.scale = nil
        settings.scaling = scaling
        settings.tags = tags
        let payload = try CustomPawnPayload(id: hero.id, settings: settings,
                                            modified: Date().timeIntervalSinceReferenceDate + 60).encoded()
        return .saved(RemoteCustomPawn(id: hero.id, payload: payload, systemFields: Data("fields 2".utf8)))
    }

    func scale(on device: SyncDevice, of hero: Pawn) -> CGFloat? {
        guard case .custom(let art) = device.library.pawn(id: hero.id)?.art else { return nil }
        return art.scale
    }

    @Test func taggingOnAnOlderDeviceKeepsTheZoom() throws {
        let hero = try sizedHero(1.6)
        #expect(scale(on: pad, of: hero) == 1.6)
        #expect(try pad.library.applyRemote([try olderRecord(of: hero, scaling: .fill, tags: ["sword"])]))
        #expect(scale(on: pad, of: hero) == 1.6 && pad.tags(of: hero) == ["sword"])
        #expect(pad.library.customPawnCandidates().saves == [hero.id], "the zoom goes out again")
    }

    @Test func anOlderDevicesSwitchBetweenFitAndFillIsTaken() throws {
        let hero = try sizedHero(1.6)
        #expect(try pad.library.applyRemote([try olderRecord(of: hero, scaling: .fit)]))
        guard case .custom(let art) = pad.library.pawn(id: hero.id)?.art else { throw CancellationError() }
        #expect(art.scale == nil && art.scaling == .fit)
    }

    @Test func movingBackToExactlyFitTravels() throws {
        let hero = try sizedHero(0.4)
        guard case .custom(var art) = mac.library.pawn(id: hero.id)?.art else { throw CancellationError() }
        art.setScale(ArtFraming.fit)
        try mac.library.edit(hero.id, PawnEdit(art: art))
        #expect(try pad.library.applyRemote([.saved(try mac.send(hero, fields: "fields 2"))]))
        #expect(scale(on: pad, of: hero) == ArtFraming.fit)
    }
}
