# Pawn Shop's architecture

This page describes the code at commit `b986992`. The details of each feature are in [docs/specs](docs/specs); this page
shows how the parts fit together.

## In short

Pawn Shop reads pawns out of the PDFs somebody owns, keeps them in a library, and prints the chosen ones as strips to cut
and fold. It also prints item and spell cards. It is two apps, one for the Mac and one for the iPad and iPhone, built from
the same two modules: `PawnShopCore` does the work and has no screens, `PawnShopUI` holds the screens. Finding pawns in a
PDF, storing them and syncing them is tabletop-kit's work, because Turnkeeper and Field Guide use the same library. A sheet
is a document of its own, which names its pawns and holds no pawn art except small pictures of its pages.

## Components

### What is outside the app

Who gives Pawn Shop something, and where its work ends up. An arrow means "sends data to".

```mermaid
flowchart TB
    pdfs["PDFs and pictures"]
    scrollkeeper["Scrollkeeper's downloads"]
    turnkeeper["Turnkeeper"]
    app["Pawn Shop"]
    library[("Shared library")]
    sheets[("Sheets: .pawnsheet files")]
    paper["Printer or PDF"]
    ollama["Ollama, if turned on"]
    icloud["The user's iCloud"]

    pdfs --> app
    scrollkeeper --> app
    turnkeeper -- "asks for a sheet" --> app
    app <--> library
    app <--> sheets
    app --> paper
    app <-- "art out, keywords back" --> ollama
    library <--> icloud
    sheets <--> icloud
```

- **The shared library** is a folder that Pawn Shop, Turnkeeper and Field Guide all read and write. Pawn Shop gives it the
  art of each imported PDF, the names and keywords the user gives, and custom creatures with their images. It takes the
  same from the other two. How that works is described once, in tabletop-kit:
  [the shared library](https://github.com/scooper4711/tabletop-kit/blob/main/COOPERATION.md#the-shared-library) and
  [iCloud](https://github.com/scooper4711/tabletop-kit/blob/main/COOPERATION.md#icloud).
- **Scrollkeeper's downloads** are only read
  ([Scrollkeeper's shared folder](https://github.com/scooper4711/tabletop-kit/blob/main/COOPERATION.md#scrollkeepers-shared-folder)).
- **Turnkeeper** asks for a sheet with a link on the Mac, and with a `.pawnsheet` file on the iPad and iPhone
  ([Pawns to print](https://github.com/scooper4711/tabletop-kit/blob/main/COOPERATION.md#pawns-to-print)).
- **Ollama** runs a vision model on the user's own computer or network. Tagging is off until the user turns it on.
- **Sheets** go through iCloud Drive only when the user saves them there.

### What is inside the app

The parts that ship, and the kit packages below them. An arrow means "uses".

```mermaid
flowchart TB
    subgraph app["Pawn Shop"]
        ui["PawnShopUI: screens"]
        core["PawnShopCore: library, sheets, cards"]
        extensions["Two Quick Look extensions"]
        previews["SheetPreviewFile: page pictures"]
    end
    kitui["Kit screens: AppNotices, TablesideSyncUI"]
    kit["Kit: art, shared library, sync"]

    ui --> core
    ui --> previews
    ui --> kitui
    ui --> kit
    core --> previews
    core --> kit
    extensions --> previews
```

| Kit package | What Pawn Shop uses it for |
| --- | --- |
| `ArtExtraction` | Finding pawns, tokens, Battle Cards and item art in PDFs; figures, sizes and fingerprints |
| `SharedLibraries` | The library's database and files, and hearing of other apps' changes |
| `TablesideSync` | The sync engine for the shared library; Pawn Shop adds one zone to it |
| `TablesideShared` | Finding Scrollkeeper's downloads, Turnkeeper's request, paper sizes, page setup, printing on the iPad |
| `TablesideSyncUI` | The sync settings |
| `AppNotices` | The About screen and the license texts |

## Dependency graph

From `Package.swift`, listed with `swift package dump-package`, and from the packages linked in `ios/PawnShop.xcodeproj`.
In all four diagrams an arrow means "depends on". Tests are left out.

**Pawn Shop's own targets, as they ship:**

```mermaid
flowchart TB
    mac["PawnShop: the Mac app"]
    pad["PawnShop-iPad: the Xcode app"]
    ui["PawnShopUI"]
    core["PawnShopCore"]
    thumbnail["PawnShopThumbnail"]
    preview["PawnShopPreview"]
    file["SheetPreviewFile"]

    mac --> ui
    pad --> ui
    ui --> core
    ui --> file
    core --> file
    thumbnail --> file
    preview --> file
```

**The kit packages under the core:**

```mermaid
flowchart TB
    core["PawnShopCore"]
    sync["TablesideSync"]
    libraries["SharedLibraries"]
    shared["TablesideShared"]
    art["ArtExtraction"]

    core --> sync
    core --> libraries
    core --> shared
    core --> art
```

**The kit packages under the screens:**

```mermaid
flowchart TB
    ui["PawnShopUI"]
    notices["AppNotices"]
    syncui["TablesideSyncUI"]
    sync["TablesideSync"]
    libraries["SharedLibraries"]
    shared["TablesideShared"]

    ui --> notices
    ui --> syncui
    ui --> sync
    ui --> libraries
    ui --> shared
```

**The tool that builds the item catalog.** It runs before the app is built and doesn't ship:

```mermaid
flowchart TB
    tool["ItemImport"]
    import["ItemCatalogImport"]
    core["PawnShopCore"]
    creature["CreatureImport"]
    bestiary["Bestiary"]
    source["SourceAttribution"]
    notices["AppNotices"]

    tool --> import
    import --> core
    import --> creature
    import --> bestiary
    import --> source
    import --> notices
```

The manifest misses one: six files of `PawnShopUI` import `ArtExtraction`, which the target doesn't declare. It builds
because `PawnShopCore` brings the package in.

## Subsystems

### Overview

`PawnShopCore` has five folders, and the screens stand above them. An arrow means "uses types or methods of". An arrow
with two heads is a circle: each side needs the other.

```mermaid
flowchart TB
    ui["PawnShopUI: the screens"]
    sync["Sync"]
    sheet["Sheet"]
    library["Library"]
    items["Items"]
    documents["Documents"]

    ui --> sync
    ui --> sheet
    ui --> library
    ui --> items
    ui --> documents
    sync --> sheet
    sync <--> library
    sheet <--> library
    sheet --> items
    library <--> items
```

| Subsystem | Responsible for | Not responsible for | Owns | Runs on |
| --- | --- | --- | --- | --- |
| **Library** | The pawns: importing, finding, renaming, tagging, custom pawns | Reading a PDF's layout and storing the art, which the kit does | `pawn-shop.json`; the pawns in memory | Main thread. Reading a PDF and saving its pictures run off it |
| **Sheet** | What is on a sheet, where each strip goes, and drawing it | Which pawns exist; the print panel | The `.pawnsheet` format | The caller's thread. A renderer stays on one thread; PDFs have a queue of their own |
| **Items** | The catalog of items and spells, and finding a deck's art for one | Making the catalog, which `ItemImport` does | Nothing; it reads bundled files | Anywhere |
| **Sync** | Custom pawns' settings in iCloud, and asking for missing pictures | Syncing art, names and creatures, which the kit does | `pawn-shop-sync.json`; the record `CustomPawn` | Main actor |
| **Documents** | Making Pawn Shop's folder in iCloud Drive appear | Saving sheets, which the system does | Nothing | A detached task at launch |
| **The screens** | Showing it all, and running the long jobs | The rules, which belong in the core | The app's settings | Main actor, with one queue for drawing |

### Library

`PawnLibrary` is a view over the shared library, plus what only Pawn Shop knows. An arrow means "calls or reads".

```mermaid
flowchart TB
    importing["Importing and reading again"]
    editing["Editing and custom pawns"]
    moving["Moving old libraries in"]
    search["Search"]
    library["PawnLibrary: the pawns in memory"]
    own["OwnLibrary: pawn-shop.json"]
    shared["SharedLibrary, from the kit"]
    drawer["ImportPictureDrawer"]

    importing --> library
    editing --> library
    moving --> library
    search --> library
    library --> own
    library --> shared
    drawer --> shared
```

| Part | Files | Responsible for |
| --- | --- | --- |
| The pawns | `PawnLibrary`, `SharedPawns`, `CreaturePawns`, `Pawn` | Making a `Pawn` of each piece of art and each custom creature, and following changes by other apps |
| Pawn Shop's own | `OwnLibrary`, `SettingsCarrying` | Placement, printed size, hidden pawns, imported files |
| Importing | `PawnImporting`, `ReadingAgain`, `ImportPictureDrawer` | Adding a read PDF; reading it again when the reader has improved |
| Editing | `PawnEditing`, `CustomPawns`, `CustomPawnEditing`, `RemovalWarning` | Names, sizes, tags, custom pawns, removing |
| Moving in | `LibraryMoving`, `PawnShopMove`, `PawnKeys`, `StoredLibrary`, `CustomPawnMoving` | Bringing a library from before the shared one into it, once |
| Figures | `FigureReader` | Finding the figure alone in a PDF, for drawing |
| Scrollkeeper | `ScrollkeeperFolder`, `ScrollkeeperScanner` | Where the downloads are, and which are pawns |
| Tagging | `PawnTagger`, `TaggingPrompt`, `TaggingProgress` | Asking the vision model for keywords, and cleaning its answer |

`PawnLibrary` is one class whose parts are extensions in many files, so they all see its state. It isn't marked for the
main actor, but everything calls it there. `ImportPictureDrawer` has its own connection to the shared library for that
reason. More: [the design, "Library"](docs/specs/pawn-shop/design.md).

### Sheet: from a list to pages

A sheet becomes a drawing on the main thread, and a PDF on another. An arrow means "uses".

```mermaid
flowchart TB
    maker["SheetPDFMaker: a queue of its own"]
    drawing["SheetDrawing: a fixed copy"]
    renderer["PawnRenderer"]
    exporter["SheetExporter"]
    sheet["PawnSheet: entries and settings"]
    layout["SheetLayout: strips on pages"]
    library["PawnLibrary"]

    maker --> drawing
    maker --> renderer
    drawing --> renderer
    exporter -- "makes" --> drawing
    exporter --> sheet
    exporter --> layout
    exporter --> library
```

| Part | Responsible for |
| --- | --- |
| `PawnSheet`, `SheetEntryLooks` | What to print: pawns and cards, copies, and a name or size of its own on this sheet |
| `SheetFile` | The file's format and version, and refusing one that is too new |
| `SheetLayout` | Packing strips on as few pages as it can |
| `SheetExporter` | Joining the sheet, the library and the catalog into pages |
| `SheetDrawing`, `SheetPDFMaker` | The PDF, made from a fixed copy so that the library may change meanwhile |
| `SheetPreviewKeeper` | The page pictures saved in the file, for Files and Quick Look |
| `RequestedSheet` | Turning Turnkeeper's request into a sheet |

### Sheet: drawing a strip or a card

`PawnRenderer` is the only one that draws pawns. An arrow means "uses".

```mermaid
flowchart TB
    renderer["PawnRenderer"]
    figures["FigureReader: figures in PDFs"]
    flat["FlatArt: only what shows"]
    name["NameLayout: the name's lines"]
    layout["ItemCardLayout: text over cards"]
    painter["ItemCardPainter"]
    look["ItemCardStyle: frame and fonts"]
    text["ItemCardText"]

    renderer --> figures
    renderer --> flat
    renderer --> name
    renderer --> layout
    renderer --> painter
    painter --> look
    painter --> text
    painter --> name
    layout --> text
```

`FlatArt` is there because a PDF keeps what a clip hides. While a PDF is made, each picture is drawn into a bitmap first,
and only the bitmap goes in. More: [the design, "Sheets and layout"](docs/specs/pawn-shop/design.md).

### Items

`ItemCatalog` reads the list that `ItemImport` made from the pf2e system's data, searches it, and is empty in a build
without that list. `ItemArtMatcher` finds an imported deck's picture for an item by its name. Drawing the card is in
`Sheet`. More: [the design, "Items"](docs/specs/pawn-shop/design.md).

### Sync

The kit's engine syncs the shared library; Pawn Shop adds a zone for its own settings. An arrow means "calls".

```mermaid
flowchart TB
    model["LibraryModel, in PawnShopUI"]
    engine["LibrarySync, from the kit"]
    pictures["PictureRequests"]
    handler["CustomPawnSync"]
    coder["CustomPawnRecordCoder"]
    library["PawnLibrary: what to send, how to merge"]

    model --> engine
    model --> pictures
    pictures --> engine
    engine --> handler
    handler --> coder
    handler --> library
```

The merge rules are an extension of `PawnLibrary` in `CustomPawnSyncing.swift` and know nothing of CloudKit, so the tests
run without it. More: [the design, "Syncing"](docs/specs/pawn-shop/design.md).

### The screens

Each window is one `SheetWindow` with three parts. All of them share one `LibraryModel`. An arrow means "uses".

```mermaid
flowchart TB
    window["SheetWindow"]
    pawns["LibraryBrowser"]
    items["ItemBrowser"]
    preview["SheetPreview"]
    inspector["SheetInspector"]
    tagging["PawnTaggingModel"]
    model["LibraryModel: one for the app"]
    renderer["BackgroundRenderer: a queue of its own"]
    core["PawnShopCore"]

    window --> pawns
    window --> items
    window --> preview
    window --> inspector
    pawns --> model
    items --> model
    preview --> model
    inspector --> model
    pawns --> tagging
    tagging <--> model
    model --> renderer
    renderer --> core
    model --> core
```

`PawnShopApp` exists twice, in `PawnShopApp.swift` for the Mac and in `PadApp.swift` for the iPad and iPhone. More:
[ipad-app](docs/specs/ipad-app/design.md).

### Where the long jobs run

| Job | Where |
| --- | --- |
| Reading a PDF | A detached task for each PDF, one at a time |
| Adding its pawns to the library | The main thread, so no rename or removal falls in between |
| Saving its pictures | The actor `ImportPictureDrawer`, on a queue of its own |
| Tiles, page previews, page pictures for the file | `BackgroundRenderer`'s queue, with its own `PawnRenderer` |
| Export and print | `SheetPDFMaker`'s queue, with a new `PawnRenderer` for each PDF |
| Tagging | One request at a time, started and saved on the main actor |

## How data moves

### Importing a PDF

```mermaid
sequenceDiagram
    participant Model as LibraryModel
    participant Reader as Kit's reader
    participant Library as PawnLibrary
    participant Shared as Shared library
    participant Drawer as ImportPictureDrawer

    Model->>Reader: read the PDF, off the main thread
    Reader-->>Model: the pawns found
    Model->>Library: record them
    Library->>Shared: add the art, keep a copy of the PDF
    Library->>Shared: what changed?
    Library-->>Model: a report, and the pictures to draw
    Note over Model: The pawns can be used now
    Model->>Drawer: save the pictures
    Drawer->>Shared: write them
    Model->>Library: refresh
```

### Printing a sheet

```mermaid
sequenceDiagram
    participant Window as SheetWindow
    participant Model as LibraryModel
    participant Exporter as SheetExporter
    participant Maker as SheetPDFMaker

    Window->>Model: wait for pictures from iCloud
    Window->>Exporter: what does each page show?
    Exporter-->>Window: a fixed copy, the SheetDrawing
    Window->>Maker: make the PDF, off the main thread
    Maker-->>Window: the PDF, and pawns it couldn't draw
    opt some pawns are missing
        Window->>Window: ask the user whether to go on
    end
    Window->>Window: open the print panel or ask where to save
```

### Moving a custom pawn's picture, seen on another device

```mermaid
sequenceDiagram
    participant Model as LibraryModel
    participant Library as PawnLibrary
    participant Engine as LibrarySync
    participant Handler as CustomPawnSync
    participant Cloud as iCloud

    Model->>Library: save the new placement
    Model->>Engine: something changed
    Engine->>Handler: what is there to send?
    Handler->>Library: settings that differ from the ledger
    Engine->>Cloud: the record
    Note over Cloud: On the other device
    Cloud->>Engine: a changed record
    Engine->>Handler: received
    Handler->>Library: merge it, the later change wins
    Handler-->>Model: show it
```

## Rules that hold it together

- **`PawnShopCore` imports no SwiftUI or UIKit.** AppKit is in one file, `SheetPageSetup.swift`, for the Mac's page setup.
- **Logic goes into the core.** Only the core, the item import and `SheetPreviewFile` have a coverage limit.
- **`SheetPreviewFile` depends on nothing**, so the Quick Look extensions stay small and never open the library.
- **A `PawnRenderer` stays on one thread.** A new thread gets a new renderer, made from the library's folders.
- **A saved sheet opens in the version people have.** Keys are added; the format's number goes up only when an older app
  would get the sheet wrong.
- **An exported PDF holds only what shows.** Every picture in it goes through `FlatArt`.
- **A sheet holds IDs, names and products**, never the pawns' art, apart from the small pictures of its pages.
- **On the iPad and iPhone the library's file is let go in the background**, or the system ends the app.
- **A pawn's ID comes from its art**, so every device gives it the same one. Old IDs stay as aliases.

## What is stored where

| What | Where | Owner | Who else reads it |
| --- | --- | --- | --- |
| Art, PDFs, pictures, names, keywords, custom creatures | The shared library in the App Group | The kit's `SharedLibraries` | Turnkeeper, Field Guide; other devices through iCloud |
| Custom pawns' placement and keywords, changed sizes, hidden pawns, imported files | `pawn-shop.json` in Pawn Shop's folder | Library (`OwnLibrary`) | Older builds. A file with a higher version is refused |
| What iCloud is known to hold | `pawn-shop-sync.json`, same folder | Sync (`CustomPawnLedger`) | Nobody. Without it everything is sent again and merged |
| Settings of a pawn | iCloud: record `CustomPawn`, zone `PawnShop`, in the suite's container | Sync | Pawn Shop on other devices, older builds too |
| A sheet | A `.pawnsheet` file, JSON, wherever the user saves it | Sheet (`SheetFile`) | Older builds, other people's Pawn Shop; Turnkeeper writes one |
| Pictures of a sheet's pages | `previewPages` in the same file | `SheetPreviewFile` | The Quick Look extensions |
| The library from before the shared one | `library.json`, renamed `library.json.moved` | Library, read once | Nobody |
| Scrollkeeper's folder, when picked by hand | `UserDefaults`: `scrollkeeperFolderBookmark` | Library | Nobody |
| Tagging: on or off, model, address | `UserDefaults`: `tagsPawns`, `TaggingModel`, `OllamaURL` | Library, set by the screens | Nobody |
| How cards print; the pane last shown | `UserDefaults`: `itemArtOpacity`, `printsCardBackgrounds`, `smallestCardTextSize`, `libraryPane` | The screens | Nobody |
| The Mac's last page setup | `UserDefaults`, through the kit's `PageSetupStore` | Sheet | Nobody |
| Items, spells, card art, fonts | `Generated`, inside the app | `ItemImport` writes, Items and Sheet read | Nobody |

## Where it should go

This part is a proposal, without a date.

The shape is sound, but `PawnShopCore` is nearly full. No module may have more than 5,000 lines of code, not counting
comments and blank lines, and at this commit it has 4,911. Inside it, the circles in the overview mean that no folder can
be taken out as it is.

### First: the item cards

**What moves out first is everything about item and spell cards**: the folder `Items` and the five `ItemCard` files of
`Sheet`, about 850 lines, into a module `ItemCards`. An arrow means "depends on".

```mermaid
flowchart TB
    ui["PawnShopUI"]
    import["ItemCatalogImport"]
    core["PawnShopCore: about 4,000 lines"]
    cards["ItemCards: about 900 lines"]
    art["ArtExtraction, from the kit"]

    ui --> core
    ui --> cards
    import --> cards
    core --> cards
    core --> art
    cards --> art
```

- **Why this one:** cards and pawns have little in common, and nothing stored changes. The import tool no longer needs the
  whole core.
- **What is in the way** is small. `Game` and `NameLayout` move down with the cards. `ItemCatalog.artMatcher(for:)` takes
  a `PawnLibrary`, so it stays in the core as an extension. `GeneratedResources` borrows a folder check from the library.
- **What stays:** `PawnRenderer+Items`, which puts a card on a page.

### Then: the library and the sheets apart

With the cards out, the core can become two modules. An arrow means "depends on".

```mermaid
flowchart TB
    ui["PawnShopUI"]
    sheets["Sheets: about 1,500 lines"]
    library["Library and Sync: about 2,500 lines"]
    cards["ItemCards"]

    ui --> sheets
    ui --> library
    ui --> cards
    sheets --> library
    sheets --> cards
    library --> cards
```

The circles between them come from little code:

| Today | Instead |
| --- | --- |
| `CustomArt` in the library uses `ArtFraming` from `Sheet` | `ArtFraming` is plain geometry and moves to the library |
| `PawnLibrary` calls `Pawn.takeSizes`, which is in `Sheet` | That extension of `Pawn` moves to the library |
| `PawnLibrary` holds Sync's `CustomPawnLedger` | Library and Sync stay together, since the merge rules work on the library's own state |
| Sync's `pictureFiles(of:)` takes a `PawnSheet` | It moves to `Sheets` |

These moves are worth making before any split, whenever somebody works there.

### Not first

- **Tagging** has a clear border, but frees under 300 lines.
- **Moving old libraries in** frees about 300, but works on the library's inner state.

### Untidy spots

- **`LibraryModel` does a lot.** Most screens use it, and it imports, edits, syncs and hands out the renderers.
  Importing could be a type of its own.
- **`LibraryModel` and `PawnTaggingModel` call each other**, both as one shared instance for the whole app.
- **Some logic is in the screens, where no unit test reaches it**: the order of an import's steps, and which pawn is tagged
  next.
- **`PawnLibrary` belongs to the main thread only by agreement.** The compiler doesn't check it.
- **`PawnShopUI` should declare `ArtExtraction`**, which it imports.

How sure this is: the lines were counted with tabletop-kit's `scripts/code-lines.rb`, and the links between folders were
found by searching the code for names. Nothing was moved or compiled to try it.
