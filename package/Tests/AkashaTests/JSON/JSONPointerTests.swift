//
//  JSONPointerTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("JSON Pointer Tests")
struct JSONPointerTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("a pointer writes each token after a slash, a tilde as ~0 and a slash as ~1, even before a combining mark")
    func escapesTokens() {
        // Given
        let sut = JSONPointer()
        
        // When
        let pointer = sut.appending("effects").appending(3).appending("a/b~c").appending("~\u{301}")
        
        // Then
        #expect(sut.text == "")
        #expect(pointer.text == "/effects/3/a~1b~0c/~0\u{301}")
    }
    
    // MARK: - Public
    // MARK: - Private
}
