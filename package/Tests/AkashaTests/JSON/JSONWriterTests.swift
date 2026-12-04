//
//  JSONWriterTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("JSON Writer Tests")
struct JSONWriterTests {
    // MARK: - Property
    private let parser = JSONParser()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("the indented form breaks lines, indents by two spaces and writes `: ` between a name and its value")
    func writesIndentedForm() throws {
        // Given
        let sut = JSONWriter(form: .indented)
        let value = try parser.parse(#"{"b": [1, {"d": [], "c": {}}], "a": "x"}"#)
        
        // When
        let text = sut.write(value)
        
        // Then
        let expected = """
            {
              "a": "x",
              "b": [
                1,
                {
                  "c": {},
                  "d": []
                }
              ]
            }
            """
        #expect(text == expected)
    }
    
    @Test("the compact form has no line break and no space outside strings")
    func writesCompactForm() throws {
        // Given
        let sut = JSONWriter(form: .compact)
        let value = try parser.parse(#"{ "b" : [ 1 , { "d" : [ ] , "c" : "a b" } ] , "a" : null }"#)
        
        // When
        let text = sut.write(value)
        
        // Then
        #expect(text == #"{"a":null,"b":[1,{"c":"a b","d":[]}]}"#)
    }
    
    @Test("members are in ascending code point order, which is not the order of UTF-16 units")
    func ordersMembersByCodePoint() throws {
        // Given
        let sut = JSONWriter(form: .compact)
        let value = try parser.parse("{\"\u{1F600}\": 1, \"\u{FFFF}\": 2, \"b\": 3, \"B\": 4, \"\u{E9}\": 5, \"\": 6}")
        
        // When
        let text = sut.write(value)
        
        // Then
        #expect(text == "{\"\":6,\"B\":4,\"b\":3,\"\u{E9}\":5,\"\u{FFFF}\":2,\"\u{1F600}\":1}")
    }
    
    @Test("a string escapes its quote, backslash and control characters, and writes every other character as itself")
    func escapesString() {
        // Given
        let sut = JSONWriter(form: .compact)
        let value = JSONValue.string(
            "\"\\/\u{08}\u{09}\u{0A}\u{0C}\u{0D}\u{00}\u{1F}\u{1B}\u{7F}\u{2028}\u{E9}\u{1F600}"
        )
        
        // When
        let text = sut.write(value)
        
        // Then
        #expect(text == "\"\\\"\\\\/\\b\\t\\n\\f\\r\\u0000\\u001f\\u001b\u{7F}\u{2028}\u{E9}\u{1F600}\"")
    }
    
    @Test("a number is its value in decimal without an exponent", arguments: [
        ("1e2", "100"),
        ("1E+2", "100"),
        ("1.50", "1.5"),
        ("-0", "0"),
        ("-0.0e5", "0"),
        ("0.001e-2", "0.00001"),
        ("123e-2", "1.23"),
        ("-1.5e3", "-1500"),
        ("5e-1", "0.5"),
        ("120", "120"),
        ("0.10", "0.1"),
        ("-12.034", "-12.034"),
        ("9007199254740993", "9007199254740993")
    ])
    func writesNumber(written: String, expected: String) throws {
        // Given
        let sut = JSONWriter(form: .compact)
        let value = try parser.parse(written)
        
        // When
        let text = sut.write(value)
        
        // Then
        #expect(text == expected)
    }
    
    @Test("a number made from an integer is written as that integer")
    func writesIntegerNumber() {
        // Given
        let sut = JSONWriter(form: .compact)
        let value = JSONValue.array([.number(JSONNumber(-1200)), .number(JSONNumber(0)), .number(JSONNumber(Int.min))])
        
        // When
        let text = sut.write(value)
        
        // Then
        #expect(text == "[-1200,0,-9223372036854775808]")
    }
    
    @Test("a value written in either form parses back to an equal value", arguments: [TextForm.indented, .compact])
    func roundTrips(form: TextForm) throws {
        // Given
        let sut = JSONWriter(form: form)
        let value = try parser.parse(#"{"a": [1.25e-3, "\u0001😀", {"z": null, "y": [[]]}], "b": false}"#)
        
        // When
        let text = sut.write(value)
        
        // Then
        #expect(try parser.parse(text) == value)
    }
    
    // MARK: - Public
    // MARK: - Private
}
