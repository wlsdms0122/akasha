//
//  MatrixBorder.swift
//  Akasha
//

/// The rows and columns that border a distance matrix with more nodes: each cell of the bordered matrix that the matrix
/// lacks, in ascending order of its index there, as `DistanceMatrix` stores one.
struct MatrixBorder: Hashable {
    // MARK: - Property
    /// How many nodes it adds.
    let count: Int
    let values: [Int]
    let kinds: [UInt8]
    let wideValues: [Int: BigInteger]
    
    // MARK: - Initializer
    init(count: Int, values: [Int], kinds: [UInt8], wideValues: [Int: BigInteger]) {
        self.count = count
        self.values = values
        self.kinds = kinds
        self.wideValues = wideValues
    }
    
    // MARK: - Public
    func hash(into hasher: inout Hasher) {
        values.withUnsafeBytes { hasher.combine(bytes: $0) }
    }
    
    // MARK: - Private
}
