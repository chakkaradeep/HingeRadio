import Foundation

public struct Station: Codable, Hashable, Identifiable, Sendable {
    public let callSign: String, name: String, licenceCity: String
    public let frequency: Double            // MHz
    public let streamURL: URL
    public let homepage: URL?, radioBrowserID: String?
    public var id: String { callSign }

    public init(callSign: String, name: String, licenceCity: String, frequency: Double,
                streamURL: URL, homepage: URL? = nil, radioBrowserID: String? = nil) {
        self.callSign = callSign
        self.name = name
        self.licenceCity = licenceCity
        self.frequency = frequency
        self.streamURL = streamURL
        self.homepage = homepage
        self.radioBrowserID = radioBrowserID
    }
}
