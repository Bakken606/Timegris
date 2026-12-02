import Foundation

/// Reglene for beregning av timebank. Alle verdier i minutter.
public struct Rules: Sendable, Equatable, Codable, Hashable {
    /// Under dette (arbeidstid) gir minus.
    public var lowerNormMinutes: Int
    /// Over dette (arbeidstid) gir pluss.
    public var upperNormMinutes: Int
    /// Standard lunsjtrekk.
    public var defaultLunchMinutes: Int
    /// Lunsj trekkes kun når tilstedetid er over dette.
    public var lunchThresholdMinutes: Int
    /// Frokosttrekk når frokost er valgt.
    public var breakfastMinutes: Int
    /// Perioder med kortere opphold enn dette slås sammen (geofence-margin).
    public var mergeGapMinutes: Int

    public init(
        lowerNormMinutes: Int = 450,
        upperNormMinutes: Int = 480,
        defaultLunchMinutes: Int = 30,
        lunchThresholdMinutes: Int = 300,
        breakfastMinutes: Int = 15,
        mergeGapMinutes: Int = 10
    ) {
        self.lowerNormMinutes = lowerNormMinutes
        self.upperNormMinutes = upperNormMinutes
        self.defaultLunchMinutes = defaultLunchMinutes
        self.lunchThresholdMinutes = lunchThresholdMinutes
        self.breakfastMinutes = breakfastMinutes
        self.mergeGapMinutes = mergeGapMinutes
    }

    public static let standard = Rules()
}
