import XCTest
@testable import Veyra

/// M1.4 Workstream I: Markdown parsing and the "edit → preview → edit is lossless" rule.
final class MarkdownDocumentTests: XCTestCase {
    // MARK: - Round trip

    func testTheRawSourceIsPreservedByteForByte() {
        let source = "# Title\r\n\r\nSome **bold** text.\r\n\r\n```swift\r\nlet x = 1\r\n```\r\n"

        XCTAssertEqual(MarkdownDocument(source: source).source, source)
    }

    func testAnEmptyDocumentHasNoBlocks() {
        XCTAssertTrue(MarkdownDocument(source: "").isEmpty)
        XCTAssertTrue(MarkdownDocument(source: "  \n\n  ").isEmpty)
    }

    // MARK: - Blocks

    func testHeadingsAreParsedWithTheirLevel() {
        let blocks = MarkdownDocument(source: "# One\n## Two\n### Three").blocks

        XCTAssertEqual(blocks, [
            .heading(level: 1, text: "One"),
            .heading(level: 2, text: "Two"),
            .heading(level: 3, text: "Three")
        ])
    }

    func testSixHashesIsStillAHeadingButSevenIsText() {
        let blocks = MarkdownDocument(source: "###### Six\n####### Seven").blocks

        XCTAssertEqual(blocks[0], .heading(level: 6, text: "Six"))
        XCTAssertEqual(blocks[1], .paragraph("####### Seven"))
    }

    func testAHashTagIsNotAHeading() {
        let blocks = MarkdownDocument(source: "#hashtag thoughts").blocks

        XCTAssertEqual(blocks, [.paragraph("#hashtag thoughts")])
    }

    func testConsecutiveParagraphLinesAreSoftWrapped() {
        let blocks = MarkdownDocument(source: "first line\nsecond line\n\nnew paragraph").blocks

        XCTAssertEqual(blocks, [
            .paragraph("first line second line"),
            .paragraph("new paragraph")
        ])
    }

    func testUnorderedListsAcceptEveryMarker() {
        let blocks = MarkdownDocument(source: "- one\n* two\n+ three").blocks

        XCTAssertEqual(blocks, [
            .list(items: [
                MarkdownListItem(ordered: false, text: "one"),
                MarkdownListItem(ordered: false, text: "two"),
                MarkdownListItem(ordered: false, text: "three")
            ])
        ])
    }

    func testOrderedListsAreDetectedAndNumbered() {
        let blocks = MarkdownDocument(source: "1. one\n2. two\n3) three").blocks

        XCTAssertEqual(blocks, [
            .list(items: [
                MarkdownListItem(ordered: true, text: "one"),
                MarkdownListItem(ordered: true, text: "two"),
                MarkdownListItem(ordered: true, text: "three")
            ])
        ])
    }

    /// A change of marker starts a new list in Markdown. Mixing both into one block
    /// made the renderer number the first ordered item "3." instead of "1.".
    func testMarkdownParserProducesHeadingsListsCodeQuotesAndRules() {
        let source = """
        # Title
        ## Sub
        - one
        - two
        1. first
        2. second
        > quoted
        ---
        ```swift
        let x = 1
        ```
        Plain **bold** text
        """

        let blocks = MarkdownParser.parse(source)

        guard blocks.count == 8 else {
            XCTFail("expected 8 blocks (separate bullet and numbered lists), got \(blocks.count): \(blocks)")
            return
        }
        XCTAssertEqual(blocks[0], .heading(level: 1, text: "Title"))
        XCTAssertEqual(blocks[1], .heading(level: 2, text: "Sub"))
        XCTAssertEqual(blocks[2], .list(items: [
            MarkdownListItem(ordered: false, text: "one"),
            MarkdownListItem(ordered: false, text: "two")
        ]))
        XCTAssertEqual(blocks[3], .list(items: [
            MarkdownListItem(ordered: true, text: "first"),
            MarkdownListItem(ordered: true, text: "second")
        ]))
        XCTAssertEqual(blocks[4], .quote("quoted"))
        XCTAssertEqual(blocks[5], .rule)
        XCTAssertEqual(blocks[6], .code(language: "swift", code: "let x = 1"))
        XCTAssertEqual(blocks[7], .paragraph("Plain **bold** text"))
    }

    func testAnOrderedListAfterBulletsRestartsAtOne() {
        let blocks = MarkdownDocument(source: "- bullet\n1. first\n2. second").blocks

        XCTAssertEqual(blocks.count, 2)
        XCTAssertEqual(blocks[1], .list(items: [
            MarkdownListItem(ordered: true, text: "first"),
            MarkdownListItem(ordered: true, text: "second")
        ]))
    }

    func testBulletAfterNumbersAlsoSplitsTheList() {
        let blocks = MarkdownDocument(source: "1. first\n- bullet").blocks

        XCTAssertEqual(blocks, [
            .list(items: [MarkdownListItem(ordered: true, text: "first")]),
            .list(items: [MarkdownListItem(ordered: false, text: "bullet")])
        ])
    }

    func testAYearIsNotAnOrderedListItem() {
        let blocks = MarkdownDocument(source: "2024 was a good year").blocks

        XCTAssertEqual(blocks, [.paragraph("2024 was a good year")])
    }

    func testFencedCodeKeepsItsLanguageAndVerbatimContent() {
        let blocks = MarkdownDocument(source: "```swift\nlet x = 1\nlet y = 2\n```").blocks

        XCTAssertEqual(blocks, [.code(language: "swift", code: "let x = 1\nlet y = 2")])
    }

    func testAFenceWithoutALanguageIsStillACodeBlock() {
        let blocks = MarkdownDocument(source: "```\nplain\n```").blocks

        XCTAssertEqual(blocks, [.code(language: nil, code: "plain")])
    }

    func testAnUnclosedFenceSwallowsTheRestOfTheDocument() {
        let blocks = MarkdownDocument(source: "```\ncode\nmore code").blocks

        XCTAssertEqual(blocks, [.code(language: nil, code: "code\nmore code")])
    }

    func testBlockQuotesAreMergedIntoOneBlock() {
        let blocks = MarkdownDocument(source: "> first\n> second\n\nafter").blocks

        XCTAssertEqual(blocks, [
            .quote("first\nsecond"),
            .paragraph("after")
        ])
    }

    func testHorizontalRulesAreRecognised() {
        let blocks = MarkdownDocument(source: "---\n***\n___").blocks

        XCTAssertEqual(blocks, [.rule, .rule, .rule])
    }

    func testAListIsInterruptedByAParagraph() {
        let blocks = MarkdownDocument(source: "- one\n- two\n\nparagraph").blocks

        XCTAssertEqual(blocks.count, 2)
        XCTAssertEqual(blocks[0], .list(items: [
            MarkdownListItem(ordered: false, text: "one"),
            MarkdownListItem(ordered: false, text: "two")
        ]))
        XCTAssertEqual(blocks[1], .paragraph("paragraph"))
    }

    func testCRLFLineEndingsParseLikeLF() {
        let lf = MarkdownDocument(source: "# Title\n- a\r\n- b")
        let blocks = MarkdownDocument(source: "# Title\r\n- a\r\n- b").blocks

        XCTAssertEqual(blocks, lf.blocks)
        XCTAssertEqual(blocks.count, 2)
    }

    func testChineseTextParsesLikeEnglish() {
        let blocks = MarkdownDocument(source: "# 标题\n\n- 第一项\n- 第二项").blocks

        XCTAssertEqual(blocks, [
            .heading(level: 1, text: "标题"),
            .list(items: [
                MarkdownListItem(ordered: false, text: "第一项"),
                MarkdownListItem(ordered: false, text: "第二项")
            ])
        ])
    }

    // MARK: - Inline

    func testInlineBoldProducesAStronglyEmphasizedRun() {
        let attributed = MarkdownParser.inline("plain **bold** plain")

        let intents = attributed.runs.compactMap(\.inlinePresentationIntent)
        XCTAssertTrue(intents.contains(.stronglyEmphasized))
    }

    func testInlineItalicAndCodeAreRecognised() {
        let attributed = MarkdownParser.inline("*em* and `code`")
        let intents = attributed.runs.compactMap(\.inlinePresentationIntent)

        XCTAssertTrue(intents.contains(.emphasized))
        XCTAssertTrue(intents.contains(.code))
    }

    func testInlineLinksKeepTheirDestination() {
        let attributed = MarkdownParser.inline("[Veyra](https://example.com)")
        let links = attributed.runs.compactMap(\.link)

        XCTAssertEqual(links.first?.scheme, "https")
        XCTAssertEqual(links.first?.host(percentEncoded: false), "example.com")
    }

    func testInlineFallsBackToPlainTextWhenParsingFails() {
        let attributed = MarkdownParser.inline("[unclosed](")

        XCTAssertEqual(String(attributed.characters), "[unclosed](")
    }
}
