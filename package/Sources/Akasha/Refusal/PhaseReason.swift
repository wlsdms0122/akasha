//
//  PhaseReason.swift
//  Akasha
//

/// A reason of a refusal at one phase.
protocol PhaseReason: Equatable, Sendable {
    /// Its fields as a refusal writes them, in the order the table gives them, which orders reasons.
    var members: [JSONMember] { get }
}
