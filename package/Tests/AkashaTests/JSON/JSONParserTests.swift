//
//  JSONParserTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("JSON Parser Tests")
struct JSONParserTests {
    // MARK: - Property
    private let sut = JSONParser()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a text of every kind of value parses into those values")
    func parsesEveryKindOfValue() throws {
        // Given
        let text = #" { "a" : [ null , true , false , -1.5e2 , "x\n\u00e9\ud83d\ude00" ] , "b" : { } } "#
        
        // When
        let value = try sut.parse(text)
        
        // Then
        let elements: [JSONValue] = [
            .null,
            .bool(true),
            .bool(false),
            .number(try number("-150")),
            .string("x\n\u{E9}\u{1F600}")
        ]
        let members = [
            JSONMember(name: "a", value: .array(elements)),
            JSONMember(name: "b", value: .object(try #require(JSONObject(members: []))))
        ]
        #expect(value == .object(try #require(JSONObject(members: members))))
    }
    
    @Test("an object that holds one name twice is not JSON to Akasha, however the name is written")
    func refusesDuplicateName() {
        // Given
        let text = #"{"id": 1, "\u0069d": 2}"#
        
        // When
        let result = Result { () throws(JSONParseError) in try sut.parse(text) }
        
        // Then
        #expect(result == .failure(.duplicateName(offset: 0)))
    }
    
    @Test("names of one canonical form but different code points are two names")
    func keepsNamesOfDifferentCodePoints() throws {
        // Given
        let text = "{\"\u{E9}\": 1, \"e\u{301}\": 2}"
        
        // When
        let value = try sut.parse(text)
        
        // Then
        guard case let .object(object) = value else {
            Issue.record("\(text) gave \(value)")
            return
        }
        
        #expect(object.members.count == 2)
    }
    
    @Test("a string holding a lone surrogate is not JSON to Akasha", arguments: [
        #""\ud800""#,
        #""\udc00""#,
        #""\ud800\u0041""#,
        #""\ud800\n""#,
        #""a\ud83d""#
    ])
    func refusesLoneSurrogate(text: String) {
        // Given
        let bytes = Array(text.utf8)
        
        // When
        let result = Result { () throws(JSONParseError) in try sut.parse(bytes) }
        
        // Then
        guard case .failure(.loneSurrogate) = result else {
            Issue.record("\(text) gave \(result)")
            return
        }
    }
    
    @Test("a text that is not UTF-8 is not JSON to Akasha", arguments: [
        [0x22, 0xC0, 0xAF, 0x22],
        [0x22, 0xED, 0xA0, 0x80, 0x22],
        [0x22, 0xE2, 0x82, 0x22],
        [0x22, 0xF5, 0x80, 0x80, 0x80, 0x22],
        [0x22, 0xFF, 0x22]
    ] as [[UInt8]])
    func refusesNonUTF8(bytes: [UInt8]) {
        // Given
        let text = bytes
        
        // When
        let result = Result { () throws(JSONParseError) in try sut.parse(text) }
        
        // Then
        #expect(result == .failure(.notUTF8))
    }
    
    @Test("a text outside the grammar of RFC 8259 is refused", arguments: [
        "",
        " ",
        "01",
        "-01",
        "1.",
        ".5",
        "+1",
        "-",
        "1e",
        "1e+",
        "0x10",
        "NaN",
        "Infinity",
        "tru",
        "nul",
        "True",
        "[1,]",
        "[,1]",
        "{\"a\":1,}",
        "{\"a\" 1}",
        "{a:1}",
        "'a'",
        "\"a",
        "\"\t\"",
        "\"\\x\"",
        "\"\\u12\"",
        "\"\\u12G4\"",
        "1 2",
        "[1] x",
        "\u{FEFF}1",
        "[1}",
        "{\"a\":1]"
    ])
    func refusesTextOutsideGrammar(text: String) {
        // Given
        let bytes = Array(text.utf8)
        
        // When
        let result = Result { () throws(JSONParseError) in try sut.parse(bytes) }
        
        // Then
        guard case .failure(.syntax) = result else {
            Issue.record("\(text.debugDescription) gave \(result)")
            return
        }
    }
    
    @Test("any value may stand alone as a text, with space around it", arguments: [
        "0",
        " -0 ",
        "\"\"",
        "\ttrue\r\n",
        "null",
        "[]",
        "1E+2",
        "1e-2",
        "\"\\/\\b\\f\\r\\t\\\"\\\\\""
    ])
    func parsesLoneValue(text: String) {
        // Given
        let bytes = Array(text.utf8)
        
        // When
        let result = Result { () throws(JSONParseError) in try sut.parse(bytes) }
        
        // Then
        #expect((try? result.get()) != nil)
    }
    
    @Test("a number keeps whether it was written as an integer in the range of AKASHA-1", arguments: [
        ("12", 12),
        ("-0", 0),
        ("0", 0),
        ("9007199254740991", 9_007_199_254_740_991),
        ("-9007199254740991", -9_007_199_254_740_991),
        ("9007199254740992", nil),
        ("-9007199254740992", nil),
        ("100000000000000000000", nil),
        ("1.0", nil),
        ("1e2", nil),
        ("1E0", nil),
        ("0.5", nil)
    ] as [(String, Int?)])
    func keepsWrittenInteger(text: String, integer: Int?) throws {
        // Given
        let bytes = Array(text.utf8)
        
        // When
        let value = try sut.parse(bytes)
        
        // Then
        guard case let .number(number) = value else {
            Issue.record("\(text) gave \(value)")
            return
        }
        
        #expect(number.integer == integer)
    }
    
    @Test("nesting is read to 128 levels and refused beyond")
    func boundsNesting() {
        // Given
        let deepest = String(repeating: "[", count: 128) + String(repeating: "]", count: 128)
        let deeper = String(repeating: "[", count: 129) + String(repeating: "]", count: 129)
        
        // When
        let accepted = Result { () throws(JSONParseError) in try sut.parse(deepest) }
        let refused = Result { () throws(JSONParseError) in try sut.parse(deeper) }
        
        // Then
        #expect((try? accepted.get()) != nil)
        #expect(refused == .failure(.tooDeep(offset: 128)))
    }
    
    @Test("a number too long to write without an exponent is refused, and zero is zero whatever its exponent")
    func boundsNumber() throws {
        // Given
        let long = "1e1000000001"
        let zero = "0e99999999999999999999"
        
        // When
        let refused = Result { () throws(JSONParseError) in try sut.parse(long) }
        let accepted = try sut.parse(zero)
        
        // Then
        #expect(refused == .failure(.numberOutOfRange(offset: 0)))
        #expect(accepted == .number(try number("0")))
    }
    
    // MARK: - Public
    // MARK: - Private
    private func number(_ text: String) throws -> JSONNumber {
        try #require(JSONNumber(text: ArraySlice(text.utf8)))
    }
}
