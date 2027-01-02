# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- A slider sizes a custom pawn's picture anywhere from the whole picture through filling the pawn to zooming in, and the picture can be dragged into place at any size
- Edit Pawn changes any pawn's name, keywords and size, the size of pawn-box pawns, tokens, cards and pictures included; for a custom pawn also its picture placement and printed name. It replaces Rename, Edit Keywords and Edit Custom Pawn
- Edit on This Sheet gives a pawn a name and size of its own on one sheet, and chooses whether its name is printed, for pawns from pawn sheets too; Add Another puts the same pawn on a sheet twice. Both are in the … button beside the pawn in the sheet's list
- Print names, with a sheet's other options and before printing, leaves out the names of the whole sheet's pawns; a pawn with a choice of its own in Edit on This Sheet keeps it. Older versions of Pawn Shop can't open a sheet saved with the names off
- A pencil button edits the pawn selected in the library
- A slider in Edit Pawn makes the figure on a pawn from a pawn sheet smaller or larger than Paizo printed it, and shows the pawn as it will print
- About on the iPad shows Pawn Shop's version and build, which you can copy into a message
- About links to the privacy policy. Before, only the Mac's Help menu did
- Before printing or exporting, Pawn Shop says which pawns it can't draw, such as one whose picture isn't on this device. Before, they came out blank or gray without a word

### Changed
- Pawns from pawn sheets print, and show in the library, as the figure alone on white, where and as large as on Paizo's pawn, with the name over its foot. Sheets you saved print this way too when you open them here; Pawn Shop 2.2.0 still prints them as before
- The Mac disk image no longer checks GitHub for new versions: Pawn Shop comes from the App Store and TestFlight, which keep it up to date
- Items opens showing every item, not only consumables, so a search finds weapons, armor and gear too
- A new sheet starts on A4 or US Letter, whichever your region uses. On the Mac, the paper you last chose in Page Setup still comes first
- Pawn Shop keeps working while it makes the PDF of a large sheet to print or export, says which page it is at, and can cancel. Before, it stopped for several seconds
- On the iPhone, and in a narrow window on the iPad, a sheet with pawns or items on it opens on its Sheet tab. An empty one still opens on Browse

### Fixed
- A sheet's icon in Files, in Finder and among the recent sheets shows its first page at full size. Before, the page was small, in a corner
- 18 item and spell cards print text they lacked, such as Horn of Plenty and the thaumaturge's implements
- Item and spell cards no longer say "save" or "check" twice, as in "a basic Reflex save save"; about 200 cards did
- Adding a large PDF no longer makes the app stand still for some seconds once it has been read
- An item deck sold as pictures whose card names can't be read says so when you import it, and can be imported again. Before, it counted as read and brought no items. When only some names can't be read, the import says how many items it left out
- When Pawn Shop reads such a deck again after an update, an item whose name can't be read this time stays in the library with its name and notes. Before, it disappeared
- On the iPad and iPhone, Paste Image is the system's Paste button, which doesn't ask first. When the clipboard's image can't be read, Add Custom Pawn says so. Before, nothing happened
- On the iPad and iPhone, Settings keeps a tagging server or model you typed when you go back without pressing Return
- The buttons in Add Custom Pawn and Edit Pawn go below each other in the largest text sizes. Before, a label could break inside a word
- The ORC and OGL license notices in About name every source book the item and spell cards come from
- On the iPhone, the Library button stays when a sheet saves itself. Before, it went away about 15 seconds after a change, until you opened the sheet again; it's now beside Print
- An open sheet's page shows a pawn's new name or picture right after Edit Pawn; printing already did
- The Sync settings say so when iCloud refuses to save some of your changes. Until now they said that everything was up to date
- On the iPhone, Add Custom Pawn and Edit Pawn fit the screen
- A few pawns that printed with an empty face show their art
- A pawn whose name is printed on two lines keeps its words apart when you import it, such as "Small Dragon" instead of "Smalldragon". Pawns already in your library keep their name; Edit Pawn changes it
- On the iPad, About Pawn Shop in Settings shows what it should: Paizo's notices, credits, licenses and links. Before, the page was empty
- An exported PDF holds only what its pages show, nothing else of the page or photo a pawn came from. The files are smaller too
- Items and Spells say how many results the filters hide, with a button to clear the filters
- VoiceOver names the filter button, and says whether a filter is on
- A custom image from another device arrives even when the app was closed just as its change came in. Before, it never came
- On the iPad, a sheet on landscape paper prints whole. Before, the columns on the right were cut off unless you chose Landscape in the print panel
- On the iPad, a sheet on landscape US Letter asks the printer for US Letter. Before, it could ask for A4
- When a sheet can't be printed because its PDF can't be read, Pawn Shop says so. Before, nothing happened
- A library saved by a newer Pawn Shop than yours is left as it is when this version can't keep all of it, and the app says to update

## [2.2.0] - 2026-12-08

### Added
- Sheets show their pages in Finder and in Quick Look on the Mac
- A link to the 3D-printable pawn bases, in the Help menu on the Mac and in Settings on the iPad
- A sheet made by a newer Pawn Shop than yours now says so when it can't be opened, instead of failing oddly
- Turnkeeper can open an encounter's or a scenario's pawns as a new sheet on the Mac
- Art pasted onto a bestiary creature in Turnkeeper is a pawn here, under the creature's name
- On the iPad and iPhone, a pawn sheet shared from Turnkeeper opens as a sheet, on your usual paper
- A sheet from a newer Pawn Shop says to update when some of its pawns can't be found

### Fixed
- Image decks read by an earlier version are read again, so synced Weapons & Armor Deck items are no longer filed
  twice
- Flail and Glaive find their art when text recognition misreads their names
- The large preview opens from the context menu on the iPad and iPhone
- Item Cards settings says why the preview card has no art when no imported deck has any
- Pawn Shop's folder in iCloud Drive shows its icon
- Deleting a custom pawn says plainly what it does
- Paste Image no longer opens the image picker
- On the Mac, Page Setup remembers the printer and paper chosen, borderless sizes included, and new sheets start on
  the paper last chosen

[2.2.0]: https://github.com/scooper4711/pawn-shop/releases/tag/v2.2.0

## [2.1.0] - 2026-11-21

### Added
- Ask before deleting a custom pawn
- Make custom pawns custom creatures
- Show the iCloud Drive folder before the first save
- Offer Pawn Shop's iCloud Drive folder for sheets
- Sign builds for iCloud so the library syncs
- Fetch a pawn's picture when it is first shown
- Start syncing at launch and show it in Settings
- Ask iCloud for pictures a batch at a time
- Sync custom pawns in a zone on the toolkit's engine
- Work out what custom pawns have to sync
- Draw a pawn without its PDF from its saved picture
- Read PDFs again at launch when the reader is newer
- Follow other apps' changes to the shared art library
- Keep pawns in the toolkit's shared art library
- Give pawns the same IDs on every device
- Add the iPad app
- Build the core for the iPad and name paper sizes

### Fixed
- Keep a plain bookmark of Scrollkeeper's folder when a scoped one can't be made
- Keep the window answering while a library syncs in
- Keep asking for a picture while its pawn is on screen
- Wait a minute before asking again for a missing picture
- Draw a tile at once, then ask iCloud for its pictures
- Keep a page's PDF open while its pictures are read
- Read the action icons' font once, one thread at a time
- Pack sheet strips in columns when rows take more pages
- Show the pages, the sheet and Print on the iPhone
- Show the About screen from the iPad's menu bar
- Show the buttons of Rename and other sheets on the iPad

### Changed
- Ignore Xcode's per-user state wherever the project is
- Give the tag storage tests a file of their own
- Specify custom pawns as custom creatures
- Require tabletop-kit 1.12.0
- Describe sheets in iCloud Drive
- Specify Pawn Shop's folder in iCloud Drive
- Update tabletop-kit to 1.11.4
- Wrap the syncing design's long lines
- Name the record coder and how tiles ask for pictures
- Give picture requests time to meet in one round
- Describe syncing, where things are stored and privacy
- Keep a strip's place on the page beside its cut marks
- Time out CI jobs instead of waiting 6 hours
- Specify syncing the library between devices
- Require tabletop-kit 1.11.3
- Require tabletop-kit 1.11.2
- Require tabletop-kit 1.11.1
- Pin the GitHub actions to commit hashes
- Run the tests on the self-hosted Mac mini
- Require tabletop-kit 1.11.0
- Require tabletop-kit 1.10.0
- Require tabletop-kit 1.9.0
- Keep pawns in the toolkit's shared art library
- Require tabletop-kit 1.8.0
- Require tabletop-kit 1.7.0
- Require tabletop-kit 1.6.0
- Require tabletop-kit 1.5.0
- Require tabletop-kit 1.4.1
- Require tabletop-kit 1.4.0
- Drop the AI disclosure rule from CONTRIBUTING
- Specify the iPhone's tabs
- Keep the release checkout to one with block
- Number every build by the commits on main
- Number every build by the commits on main
- Specify About in the iPad's menu bar
- Specify renaming pawns and sheet buttons on the iPad
- Share the app between the Mac and the iPad in PawnShopUI
- Add the iPad app spec

[2.1.0]: https://github.com/scooper4711/pawn-shop/releases/tag/v2.1.0

## [2.0.1] - 2026-11-13

### Fixed
- Show the print dialog after the print options

[2.0.1]: https://github.com/scooper4711/pawn-shop/releases/tag/v2.0.1

## [2.0.0] - 2026-11-13

### Added
- Tag only what the art adds to a pawn's name and traits
- Tagging off by default, with server and model in Settings
- Build Pawn Shop for the Mac App Store without its updater

### Fixed
- Keep the add bar's count clear of the window corner
- Name items and spells in the empty sheet's hint
- Keep the art when hiding a PDF pawn's printed words on macOS 27
- Make the updater check fail when the updater is present
- Build with no extra flags under the CI shell

### Changed
- Say what deleting the app leaves on a Mac
- Say where the review notes live and drop a wrong comment
- Name Pawn Shop's App Store package correctly

[2.0.0]: https://github.com/scooper4711/pawn-shop/releases/tag/v2.0.0

## [1.3.1] - 2026-10-20

[1.3.1]: https://github.com/scooper4711/pawn-shop/releases/tag/v1.3.1

## [1.3.0] - 2026-10-20

### Added
- Run Pawn Shop in the App Sandbox
- Remember the Scrollkeeper folder the user picks

### Fixed
- Switch the bundle ID to io.github.scooper4711.PawnShop
- Accept drags on the empty sheet and carry copies
- Select library tiles at once and add drag-to-sheet
- Bundle the universal binary from where SwiftPM built it

### Changed
- Run the weekly pf2e update off the hour
- Specify running in the App Sandbox
- Specify instant selection and drag-to-add
- Follow pf2e releases weekly, as Field Guide does
- Keep a fingerprint of the imported items in import.sha256
- Build and attach the release disk image on GitHub
- Import items from the pf2e release pinned in pf2e.release

[1.3.0]: https://github.com/scooper4711/pawn-shop/releases/tag/v1.3.0

## [1.2.0] - 2026-10-15

### Added
- Let the user choose the smallest card text size
- Print Starfinder cards light, for inkjet printers
- Add the Spells pane and the card background setting
- Import spells and work out their formulas
- Continue long cards onto more cards and allow plain backgrounds
- Add spell kinds, card labels and traditions to the catalog
- List the bundled licenses in the About panel
- Name the bundled licenses as the About panel titles them
- Show Paizo's notices in the About panel
- Draw item card action icons with Pathfinder-Icons
- Draw item art at 40% opacity by default
- Set how visible item art is in Settings
- Draw item art at an adjustable opacity, 30% by default
- Draw every spell scroll with the deck's first scroll
- Find deck art printed under a misspelled name
- Find deck art printed under an item's name before the remaster
- Import the items the remaster renamed
- Switch the library between pawns and items
- Put item cards on sheets beside pawns
- Draw item cards with their art faint behind the text
- Find an item's art from its deck by name
- Import the items of the pf2e system for item cards
- Search a catalog of Pathfinder and Starfinder items
- Import item decks from Scrollkeeper and dropped folders
- Keep the art of item decks for item cards
- Read imported PDFs again when the reader improves
- Draw pawns printed without outlines upright

### Fixed
- Keep only the last few PDFs and pictures in memory
- Leave Reload off the cards of weapons that need none
- Match deck art named with curly apostrophes
- Keep the card's text inside the parchment's torn edge

### Changed
- Describe the smallest text size setting
- Specify a setting for the smallest card text size
- Specify light Starfinder cards
- Describe spell cards, card sets and plain backgrounds
- Cover spell cards, card sets on sheets and plain backgrounds
- Cover splitting card text over cards
- Update Tabletop Kit to 0.15.0
- Say a spell's trigger opens its text
- Specify spell cards, card sets and plain card backgrounds
- Say the toolkit is Mac apps, two also on the iPad
- Specify the license texts in Pawn Shop's About panel
- Rename the suite the Tableside Toolkit
- List every Society Toolkit app
- Remove the statement about the use of AI
- Show both games' items and an item card in the screenshot
- Retake the README screenshot with the blog-art pawns
- Open the README with the problem Pawn Shop solves
- Show sample pawns made from Paizo blog art
- Specify the About panel's Paizo notices
- Update Artwork to include the Rexard and Community Use art
- Describe the Pathfinder-Icons action font
- Note the private Artwork submodule
- Fetch the Artwork submodule when a key is set
- Add the private Artwork submodule
- Wrap a long expectation in the item import tests
- Build release disk images locally with the item cards
- Snapshot the item browser and item cards in the inspector
- Measure the coverage of every test bundle and the item import
- Depend on Tabletop Kit 0.9.0
- Bundle the item catalog and the cards' Rexard art
- Specify item cards
- Depend on Tabletop Kit 0.2.0
- Describe pawns without outlines and rereading
- Use Tabletop Kit's test PDF drawing
- Use Tabletop Kit's art extraction
- Point the extraction design at Tabletop Kit

[1.2.0]: https://github.com/scooper4711/pawn-shop/releases/tag/v1.2.0

## [1.1.0] - 2026-10-09

### Added
- Show the tagging count only in the progress bar's tooltip
- Turn tagging on and off in Settings and show its progress

### Changed
- Refer to Flip Map Printer by its new name, Mapsmith
- Add the Society Toolkit section to the README
- Describe the tagging switch and progress in the README
- Specify turning tagging off and showing its progress

[1.1.0]: https://github.com/scooper4711/pawn-shop/releases/tag/v1.1.0

## [1.0.0] - 2026-10-09

### Added
- Initial release

[1.0.0]: https://github.com/scooper4711/pawn-shop/releases/tag/v1.0.0
