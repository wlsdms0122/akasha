//
//  PhaseReason.swift
//  Akasha
//

/// A reason of a refusal at one phase (AKASHA-1, Refusals).
protocol PhaseReason: Equatable, Sendable {
    /// Its fields as a refusal writes them, in the order the table gives them, which orders reasons.
    var members: [JSONMember] { get }
}
