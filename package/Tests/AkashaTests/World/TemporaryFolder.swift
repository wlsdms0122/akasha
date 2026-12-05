//
//  TemporaryFolder.swift
//  AkashaTests
//

import Foundation

/// A folder of its own for each test, removed with it.
final class TemporaryFolder {
    // MARK: - Property
    let url: URL
    
    // MARK: - Initializer
    init() throws {
        url = FileManager.default.temporaryDirectory.appending(path: "akasha-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }
    
    // MARK: - Public
    // MARK: - Private
    deinit {
        try? FileManager.default.removeItem(at: url)
    }
}
