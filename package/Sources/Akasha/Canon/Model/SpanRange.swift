//
//  SpanRange.swift
//  Akasha
//

/// What a span position holds: one span, or a range `{"least": <span>, "most": <span>}` of any span from `least` to
/// `most` (AKASHA-3, Spans). One span is the range whose `least` and `most` are that span.
struct SpanRange: Equatable {
    // MARK: - Property
    let least: Span
    let most: Span
    
    /// Whether it is one span, not written as a range.
    var isSingle: Bool {
        least == most
    }
    
    /// The value as written: the span, or the range's object.
    var value: JSONValue {
        guard !isSingle else { return .object(least.object) }
        
        return .object(
            JSONObject(distinct: [
                JSONMember(name: "least", value: .object(least.object)),
                JSONMember(name: "most", value: .object(most.object))
            ])
        )
    }
    
    // MARK: - Initializer
    init(least: Span, most: Span) {
        self.least = least
        self.most = most
    }
    
    init(_ span: Span) {
        self.init(least: span, most: span)
    }
    
    /// A span, or an object holding `least` or `most`, which is a range of two spans that are not equal: a range
    /// whose ends are one span is that span, written one way only. A range is held to its calendar as a value of its
    /// own, beside its two spans.
    init?(_ field: Field?, reader: FormReader) {
        guard let field else { return nil }
        guard
            case let .object(object) = field.value,
            object["least"] != nil || object["most"] != nil,
            var range = reader.object(field)
        else {
            guard let span = Span(field, reader: reader) else { return nil }
            
            self.init(span)
            return
        }
        
        let start = reader.problemCount
        let least = Span(range.required("least", in: reader), reader: reader)
        let most = Span(range.required("most", in: reader), reader: reader)
        range.close(in: reader)
        guard reader.problemCount == start, let least, let most else { return nil }
        guard least != most else {
            reader.report(.form, at: field.pointer)
            return nil
        }
        
        self.init(least: least, most: most)
        reader.add(.range(self, at: field.pointer))
    }
    
    // MARK: - Public
    // MARK: - Private
}
