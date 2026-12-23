//
//  ProjectedComponent.swift
//  Akasha
//

/// A component's network projected onto the nodes some constraints read, held as the network every projection of the
/// component shares and the border of the nodes past it.
struct ProjectedComponent: Hashable {
    // MARK: - Property
    private let core: ComponentNetwork
    /// `nil` where the core holds every node read.
    private let border: MatrixBorder?
    
    /// The network, its nodes the core's and then the border's.
    var network: ComponentNetwork {
        border.map(core.bordered) ?? core
    }
    
    // MARK: - Initializer
    init(core: ComponentNetwork, border: MatrixBorder? = nil) {
        self.core = core
        self.border = border
    }
    
    // MARK: - Public
    // MARK: - Private
}
