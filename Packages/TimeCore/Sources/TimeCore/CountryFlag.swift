import Foundation

/// Emoji flags from ISO 3166-1 alpha-2 codes ("FR" → 🇫🇷), using regional indicator symbols.
public enum CountryFlag {
    public static func emoji(for countryCode: String) -> String? {
        let code = countryCode.uppercased()
        guard code.unicodeScalars.count == 2,
              code.unicodeScalars.allSatisfy({ ("A"..."Z").contains($0) })
        else { return nil }
        var scalars = String.UnicodeScalarView()
        for scalar in code.unicodeScalars {
            guard let indicator = Unicode.Scalar(0x1F1E6 + scalar.value - 65) else { return nil }
            scalars.append(indicator)
        }
        return String(scalars)
    }
}
