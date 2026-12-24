//
//  JSONPointer.swift
//  Akasha
//

/// A JSON Pointer (RFC 6901): each reference token after a `/`, with `~` written `~0` and `/` written `~1`.
struct JSONPointer: Equatable {
    // MARK: - Property
    let text: String
    
    // MARK: - Initializer
    /// The whole value.
    init() {
        self.text = ""
    }
    
    private init(text: String) {
        self.text = text
    }
    
    // MARK: - Lifecycle
    static func == (lhs: JSONPointer, rhs: JSONPointer) -> Bool {
        CodePointString(lhs.text) == CodePointString(rhs.text)
    }
    
    // MARK: - Public
    func appending(_ name: String) -> JSONPointer {
        var token = ""
        // By scalar, since a `~` or a `/` may begin a character with the marks after it.
        for scalar in name.unicodeScalars {
            switch scalar {
            case "~":
                token += "~0"
                
            case "/":
                token += "~1"
                
            default:
                token.unicodeScalars.append(scalar)
            }
        }
        
        return JSONPointer(text: text + "/" + token)
    }
    
    func appending(_ index: Int) -> JSONPointer {
        JSONPointer(text: text + "/\(index)")
    }
    
    // MARK: - Private
}
