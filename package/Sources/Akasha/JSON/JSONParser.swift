//
//  JSONParser.swift
//  Akasha
//

struct JSONParser {
    // MARK: - Property
    /// RFC 8259 lets a reader limit nesting. Parsing, writing and comparing a value each recurse once for a level, so a
    /// bound keeps a deep text from overflowing the stack of a test or a command.
    private let depthLimit = 128
    
    // MARK: - Initializer
    init() { }
    
    // MARK: - Public
    func parse(_ text: String) throws(JSONParseError) -> JSONValue {
        try parse(Array(text.utf8))
    }
    
    func parse(_ bytes: [UInt8]) throws(JSONParseError) -> JSONValue {
        guard String(validating: bytes, as: UTF8.self) != nil else { throw .notUTF8 }
        
        var offset = 0
        skipSpace(in: bytes, at: &offset)
        let value = try value(in: bytes, at: &offset, depth: 0)
        skipSpace(in: bytes, at: &offset)
        guard offset == bytes.count else { throw .syntax(offset: offset) }
        
        return value
    }
    
    // MARK: - Private
    private func value(in bytes: [UInt8], at offset: inout Int, depth: Int) throws(JSONParseError) -> JSONValue {
        guard offset < bytes.count else { throw .syntax(offset: offset) }
        
        switch bytes[offset] {
        case UInt8(ascii: "{"):
            return try object(in: bytes, at: &offset, depth: depth + 1)
            
        case UInt8(ascii: "["):
            return try array(in: bytes, at: &offset, depth: depth + 1)
            
        case UInt8(ascii: "\""):
            return .string(try string(in: bytes, at: &offset))
            
        case UInt8(ascii: "t"):
            try literal("true", in: bytes, at: &offset)
            return .bool(true)
            
        case UInt8(ascii: "f"):
            try literal("false", in: bytes, at: &offset)
            return .bool(false)
            
        case UInt8(ascii: "n"):
            try literal("null", in: bytes, at: &offset)
            return .null
            
        default:
            return .number(try number(in: bytes, at: &offset))
        }
    }
    
    private func object(in bytes: [UInt8], at offset: inout Int, depth: Int) throws(JSONParseError) -> JSONValue {
        let start = offset
        guard depth <= depthLimit else { throw .tooDeep(offset: start) }
        
        offset += 1
        skipSpace(in: bytes, at: &offset)
        var members: [JSONMember] = []
        if byte(in: bytes, at: offset) == UInt8(ascii: "}") {
            offset += 1
        } else {
            repeat {
                skipSpace(in: bytes, at: &offset)
                guard byte(in: bytes, at: offset) == UInt8(ascii: "\"") else { throw .syntax(offset: offset) }
                
                let name = try string(in: bytes, at: &offset)
                skipSpace(in: bytes, at: &offset)
                try expect(UInt8(ascii: ":"), in: bytes, at: &offset)
                skipSpace(in: bytes, at: &offset)
                members.append(JSONMember(name: name, value: try value(in: bytes, at: &offset, depth: depth)))
                skipSpace(in: bytes, at: &offset)
            } while try separates(closing: UInt8(ascii: "}"), in: bytes, at: &offset)
        }
        guard let object = JSONObject(members: members) else { throw .duplicateName(offset: start) }
        
        return .object(object)
    }
    
    private func array(in bytes: [UInt8], at offset: inout Int, depth: Int) throws(JSONParseError) -> JSONValue {
        guard depth <= depthLimit else { throw .tooDeep(offset: offset) }
        
        offset += 1
        skipSpace(in: bytes, at: &offset)
        var elements: [JSONValue] = []
        if byte(in: bytes, at: offset) == UInt8(ascii: "]") {
            offset += 1
        } else {
            repeat {
                skipSpace(in: bytes, at: &offset)
                elements.append(try value(in: bytes, at: &offset, depth: depth))
                skipSpace(in: bytes, at: &offset)
            } while try separates(closing: UInt8(ascii: "]"), in: bytes, at: &offset)
        }
        
        return .array(elements)
    }
    
    /// Reads the `,` before a further member or element, or the closing bracket after the last.
    private func separates(closing: UInt8, in bytes: [UInt8], at offset: inout Int) throws(JSONParseError) -> Bool {
        switch byte(in: bytes, at: offset) {
        case UInt8(ascii: ","):
            offset += 1
            return true
            
        case closing:
            offset += 1
            return false
            
        default:
            throw .syntax(offset: offset)
        }
    }
    
    private func string(in bytes: [UInt8], at offset: inout Int) throws(JSONParseError) -> String {
        offset += 1
        var text: [UInt8] = []
        while true {
            guard let current = byte(in: bytes, at: offset) else { throw .syntax(offset: offset) }
            
            switch current {
            case UInt8(ascii: "\""):
                offset += 1
                return String(decoding: text, as: UTF8.self)
                
            case UInt8(ascii: "\\"):
                try escape(in: bytes, at: &offset, into: &text)
                
            case 0x00..<0x20:
                throw .syntax(offset: offset)
                
            default:
                text.append(current)
                offset += 1
            }
        }
    }
    
    private func escape(in bytes: [UInt8], at offset: inout Int, into text: inout [UInt8]) throws(JSONParseError) {
        let start = offset
        guard let letter = byte(in: bytes, at: offset + 1) else { throw .syntax(offset: offset) }
        
        offset += 2
        switch letter {
        case UInt8(ascii: "\""), UInt8(ascii: "\\"), UInt8(ascii: "/"):
            text.append(letter)
            
        case UInt8(ascii: "b"):
            text.append(0x08)
            
        case UInt8(ascii: "f"):
            text.append(0x0C)
            
        case UInt8(ascii: "n"):
            text.append(0x0A)
            
        case UInt8(ascii: "r"):
            text.append(0x0D)
            
        case UInt8(ascii: "t"):
            text.append(0x09)
            
        case UInt8(ascii: "u"):
            let scalar = try escapedScalar(in: bytes, at: &offset, start: start)
            UTF8.encode(scalar) { text.append($0) }
            
        default:
            throw .syntax(offset: start)
        }
    }
    
    /// Reads the hex digits after `\u`, and a low surrogate's escape after a high surrogate's.
    private func escapedScalar(
        in bytes: [UInt8],
        at offset: inout Int,
        start: Int
    ) throws(JSONParseError) -> Unicode.Scalar {
        let unit = try codeUnit(in: bytes, at: &offset)
        var value = unit
        switch unit {
        case 0xD800...0xDBFF:
            guard byte(in: bytes, at: offset) == UInt8(ascii: "\\"),
                byte(in: bytes, at: offset + 1) == UInt8(ascii: "u")
            else {
                throw .loneSurrogate(offset: start)
            }
            
            offset += 2
            let low = try codeUnit(in: bytes, at: &offset)
            guard (0xDC00...0xDFFF).contains(low) else { throw .loneSurrogate(offset: start) }
            
            value = 0x10000 + ((unit - 0xD800) << 10) + (low - 0xDC00)
            
        case 0xDC00...0xDFFF:
            throw .loneSurrogate(offset: start)
            
        default:
            break
        }
        guard let scalar = Unicode.Scalar(value) else { throw .loneSurrogate(offset: start) }
        
        return scalar
    }
    
    private func codeUnit(in bytes: [UInt8], at offset: inout Int) throws(JSONParseError) -> UInt32 {
        guard offset + 4 <= bytes.count else { throw .syntax(offset: offset) }
        
        var unit: UInt32 = 0
        for byte in bytes[offset..<offset + 4] {
            guard let digit = hexDigit(byte) else { throw .syntax(offset: offset) }
            
            unit = unit * 16 + digit
        }
        offset += 4
        
        return unit
    }
    
    private func hexDigit(_ byte: UInt8) -> UInt32? {
        switch byte {
        case UInt8(ascii: "0")...UInt8(ascii: "9"):
            return UInt32(byte - UInt8(ascii: "0"))
            
        case UInt8(ascii: "a")...UInt8(ascii: "f"):
            return UInt32(byte - UInt8(ascii: "a") + 10)
            
        case UInt8(ascii: "A")...UInt8(ascii: "F"):
            return UInt32(byte - UInt8(ascii: "A") + 10)
            
        default:
            return nil
        }
    }
    
    /// Holds the text to the number grammar of RFC 8259; `JSONNumber` reads the value of what it spans.
    private func number(in bytes: [UInt8], at offset: inout Int) throws(JSONParseError) -> JSONNumber {
        let start = offset
        if byte(in: bytes, at: offset) == UInt8(ascii: "-") {
            offset += 1
        }
        if byte(in: bytes, at: offset) == UInt8(ascii: "0") {
            offset += 1
        } else {
            try digits(in: bytes, at: &offset)
        }
        if byte(in: bytes, at: offset) == UInt8(ascii: ".") {
            offset += 1
            try digits(in: bytes, at: &offset)
        }
        if byte(in: bytes, at: offset) == UInt8(ascii: "e") || byte(in: bytes, at: offset) == UInt8(ascii: "E") {
            offset += 1
            if byte(in: bytes, at: offset) == UInt8(ascii: "-") || byte(in: bytes, at: offset) == UInt8(ascii: "+") {
                offset += 1
            }
            try digits(in: bytes, at: &offset)
        }
        guard let number = JSONNumber(text: bytes[start..<offset]) else { throw .numberOutOfRange(offset: start) }
        
        return number
    }
    
    /// Reads one or more digits.
    private func digits(in bytes: [UInt8], at offset: inout Int) throws(JSONParseError) {
        let start = offset
        while let current = byte(in: bytes, at: offset), (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(current) {
            offset += 1
        }
        guard offset > start else { throw .syntax(offset: offset) }
    }
    
    private func literal(_ word: String, in bytes: [UInt8], at offset: inout Int) throws(JSONParseError) {
        guard bytes[offset...].starts(with: word.utf8) else { throw .syntax(offset: offset) }
        
        offset += word.utf8.count
    }
    
    private func expect(_ expected: UInt8, in bytes: [UInt8], at offset: inout Int) throws(JSONParseError) {
        guard byte(in: bytes, at: offset) == expected else { throw .syntax(offset: offset) }
        
        offset += 1
    }
    
    private func skipSpace(in bytes: [UInt8], at offset: inout Int) {
        let space: [UInt8] = [0x20, 0x09, 0x0A, 0x0D]
        while let current = byte(in: bytes, at: offset), space.contains(current) {
            offset += 1
        }
    }
    
    private func byte(in bytes: [UInt8], at offset: Int) -> UInt8? {
        offset < bytes.count ? bytes[offset] : nil
    }
}
