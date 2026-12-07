//
//  PhaseReason.swift
//  Akasha
//

/// A reason of a refusal at one phase.
protocol PhaseReason: Equatable, Sendable {
    /// Its fields as a refusal writes them, in the order the table gives them, which orders reasons.
    var members: [JSONMember] { get }
    /// For help, its form, and a line for each field: its name and what it holds, a field inside another indented by
    /// two more spaces than it.
    static var form: String { get }
    static var fields: [String] { get }
}
