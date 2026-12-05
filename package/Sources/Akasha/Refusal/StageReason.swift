//
//  StageReason.swift
//  Akasha
//

/// A reason of a refusal at one stage (AKASHA-1, Refusals).
protocol StageReason: Equatable, Sendable {
    /// Its fields as a refusal writes them, in the order the table gives them, which orders reasons.
    var members: [JSONMember] { get }
}
