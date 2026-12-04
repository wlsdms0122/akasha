//
//  AgeRange.swift
//  Akasha
//

// An entity's ages at a point as AKASHA-8 writes them (Ranges, lengths and ages): the least and the most over the
// histories in which it has one, `nil` where unbounded on that side.
struct AgeRange: Equatable {
    // MARK: - Property
    let least: Int?
    let most: Int?
    
    // MARK: - Initializer
    init(least: Int?, most: Int?) {
        self.least = least
        self.most = most
    }
    
    // Ages from personal time counted in granules of `length`: an age is whole granules lived, and below 0 there is
    // none. `nil` where personal time is below 0 in every history.
    init?(personalTime: DistanceRange, length: Int) {
        if let most = personalTime.most, most.value < 0 || most.value == 0 && most.isStrict {
            return nil
        }
        
        let least = personalTime.least.map { max(0, $0.value.flooredDivision(by: length)) } ?? 0
        let most = personalTime.most.map { bound in
            let whole = bound.value.flooredDivision(by: length)
            
            return bound.isStrict && bound.value.isMultiple(of: length) ? whole - 1 : whole
        }
        self.init(least: least, most: most)
    }
    
    // MARK: - Public
    // MARK: - Private
}
