//
//  JSONWriter.swift
//  Akasha
//

struct JSONWriter {
    // MARK: - Property
    let form: TextForm
    
    // MARK: - Initializer
    init(form: TextForm) {
        self.form = form
    }
    
    // MARK: - Public
    func write(_ value: JSONValue) -> String {
        var text = ""
        write(value, indentation: 0, into: &text)
        
        return text
    }
    
    // MARK: - Private
    private func write(_ value: JSONValue, indentation: Int, into text: inout String) {
        switch value {
        case .null:
            text += "null"
            
        case let .bool(truth):
            text += truth ? "true" : "false"
            
        case let .number(number):
            write(number, into: &text)
            
        case let .string(string):
            write(string, into: &text)
            
        case let .array(elements):
            write(elements, indentation: indentation, into: &text)
            
        case let .object(object):
            write(object, indentation: indentation, into: &text)
        }
    }
    
    private func write(_ elements: [JSONValue], indentation: Int, into text: inout String) {
        guard !elements.isEmpty else {
            text += "[]"
            return
        }
        
        text += "["
        for (index, element) in elements.enumerated() {
            text += index == 0 ? "" : ","
            text += lineBreak(indentation: indentation + 2)
            write(element, indentation: indentation + 2, into: &text)
        }
        text += lineBreak(indentation: indentation) + "]"
    }
    
    private func write(_ object: JSONObject, indentation: Int, into text: inout String) {
        guard !object.members.isEmpty else {
            text += "{}"
            return
        }
        
        text += "{"
        for (index, member) in object.members.enumerated() {
            text += index == 0 ? "" : ","
            text += lineBreak(indentation: indentation + 2)
            write(member.name, into: &text)
            text += form == .indented ? ": " : ":"
            write(member.value, indentation: indentation + 2, into: &text)
        }
        text += lineBreak(indentation: indentation) + "}"
    }
    
    /// The value in decimal without an exponent: the digits, then as many zeros as a positive exponent, or a point
    /// placed by a negative one, with `0.` and zeros before digits that are all fraction.
    private func write(_ number: JSONNumber, into text: inout String) {
        guard !number.digits.isEmpty else {
            text += "0"
            return
        }
        
        let zero = UInt8(ascii: "0")
        let point = number.digits.count + number.exponent
        var bytes: [UInt8] = number.isNegative ? [UInt8(ascii: "-")] : []
        if number.exponent >= 0 {
            bytes += number.digits + Array(repeating: zero, count: number.exponent)
        } else if point > 0 {
            bytes += number.digits[..<point] + [UInt8(ascii: ".")] + number.digits[point...]
        } else {
            bytes += [zero, UInt8(ascii: ".")] + Array(repeating: zero, count: -point) + number.digits
        }
        text += String(decoding: bytes, as: UTF8.self)
    }
    
    private func write(_ string: String, into text: inout String) {
        text += "\""
        for scalar in string.unicodeScalars {
            switch scalar {
            case "\"":
                text += "\\\""
                
            case "\\":
                text += "\\\\"
                
            case "\u{08}":
                text += "\\b"
                
            case "\u{09}":
                text += "\\t"
                
            case "\u{0A}":
                text += "\\n"
                
            case "\u{0C}":
                text += "\\f"
                
            case "\u{0D}":
                text += "\\r"
                
            case "\u{00}"..."\u{1F}":
                let hex = String(scalar.value, radix: 16)
                text += "\\u00" + (hex.count == 1 ? "0" : "") + hex
                
            default:
                text.unicodeScalars.append(scalar)
            }
        }
        text += "\""
    }
    
    private func lineBreak(indentation: Int) -> String {
        form == .indented ? "\n" + String(repeating: " ", count: indentation) : ""
    }
}
