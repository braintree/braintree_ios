import Foundation

// swiftlint:disable identifier_name
/// A locale code to use for a transaction.
@objc public enum BTPayPalLocaleCode: Int {
    /// No locale code; PayPal chooses the locale.
    case none
    /// Danish (Denmark).
    case da_DK
    /// German (Germany).
    case de_DE
    /// English (Australia).
    case en_AU
    /// English (United Kingdom).
    case en_GB
    /// English (United States).
    case en_US
    /// Spanish (Spain).
    case es_ES
    /// Spanish (international, including Latin America).
    case es_XC
    /// French (Canada).
    case fr_CA
    /// French (France).
    case fr_FR
    /// French (international).
    case fr_XC
    /// Indonesian (Indonesia).
    case id_ID
    /// Italian (Italy).
    case it_IT
    /// Japanese (Japan).
    case ja_JP
    /// Korean (South Korea).
    case ko_KR
    /// Dutch (Netherlands).
    case nl_NL
    /// Norwegian (Norway).
    case no_NO
    /// Polish (Poland).
    case pl_PL
    /// Portuguese (Brazil).
    case pt_BR
    /// Portuguese (Portugal).
    case pt_PT
    /// Russian (Russia).
    case ru_RU
    /// Swedish (Sweden).
    case sv_SE
    /// Thai (Thailand).
    case th_TH
    /// Turkish (Turkey).
    case tr_TR
    /// Chinese (China).
    case zh_CN
    /// Chinese (Hong Kong).
    case zh_HK
    /// Chinese (Taiwan).
    case zh_TW
    /// Chinese (international).
    case zh_XC
    // swiftlint:enable identifier_name

    var stringValue: String? {
        switch self {
        case .none:
            return nil
        case .da_DK:
            return "da_DK"
        case .de_DE:
            return "de_DE"
        case .en_AU:
            return "en_AU"
        case .en_GB:
            return "en_GB"
        case .en_US:
            return "en_US"
        case .es_ES:
            return "es_ES"
        case .es_XC:
            return "es_XC"
        case .fr_CA:
            return "fr_CA"
        case .fr_FR:
            return "fr_FR"
        case .fr_XC:
            return "fr_XC"
        case .id_ID:
            return "id_ID"
        case .it_IT:
            return "it_IT"
        case .ja_JP:
            return "ja_JP"
        case .ko_KR:
            return "ko_KR"
        case .nl_NL:
            return "nl_NL"
        case .no_NO:
            return "no_NO"
        case .pl_PL:
            return "pl_PL"
        case .pt_BR:
            return "pt_BR"
        case .pt_PT:
            return "pt_PT"
        case .ru_RU:
            return "ru_RU"
        case .sv_SE:
            return "sv_SE"
        case .th_TH:
            return "th_TH"
        case .tr_TR:
            return "tr_TR"
        case .zh_CN:
            return "zh_CN"
        case .zh_HK:
            return "zh_HK"
        case .zh_TW:
            return "zh_TW"
        case .zh_XC:
            return "zh_XC"
        }
    }
}
