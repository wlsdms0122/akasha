//
//  AbbreviatedName.swift
//  Fixture
//

import Foundation

struct AbbreviatedName {
    // MARK: - Property
    let errMsg: String
    let db: String
    
    // MARK: - Initializer
    init(errMsg: String, db: String) {
        self.errMsg = errMsg
        self.db = db
    }
    
    // MARK: - Public
    func run(at idx: Int, _ id: String) -> Bool {
        let s = "\(idx)"
        let folder = ObjCBool(true)
        for (i, value) in [id].enumerated() where value == s {
            return i == 0 && folder.boolValue
        }
        
        return [1].contains { n in n == idx }
    }
    
    func describe(
        tmp: Int,
        name: String
    ) -> String {
        if case let .some(x) = Optional(tmp) {
            return "\(x) \(name) str"
        }
        
        return name
    }
    
    // MARK: - Private
}
