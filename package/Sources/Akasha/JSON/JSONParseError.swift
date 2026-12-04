//
//  JSONParseError.swift
//  Akasha
//

enum JSONParseError: Error, Equatable {
    // MARK: - Property
    case notUTF8
    case syntax(offset: Int)
    case duplicateName(offset: Int)
    case loneSurrogate(offset: Int)
    case numberOutOfRange(offset: Int)
    case tooDeep(offset: Int)
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
