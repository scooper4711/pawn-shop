import TablesideShared

extension PaperSetup {
    /// `paper` with the kit's default margin, a quarter inch, which suits most printers. For where there is no Page
    /// Setup (the iPad).
    public init(paper: StandardPaper) {
        self.init(paperSize: paper.size, imageableRect: paper.printableRect())
    }

    /// The standard paper this is, by its size to within a point; nil for a size Page Setup gave that has no name
    /// here. Setting it takes that paper with its margin.
    public var named: StandardPaper? {
        get { StandardPaper(matching: paperSize) }
        set {
            if let newValue { self = PaperSetup(paper: newValue) }
        }
    }
}
