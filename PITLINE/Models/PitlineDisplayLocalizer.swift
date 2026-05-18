import Foundation

enum PitlineDisplayLocalizer {
    static func text(_ value: String) -> String {
        replacements.reduce(value) { partial, replacement in
            partial.replacingOccurrences(of: replacement.0, with: replacement.1)
        }
    }

    static func driverName(_ value: String?) -> String? {
        guard let value = clean(value) else { return nil }
        return text(value)
    }

    static func teamName(id: String?, name: String?) -> String? {
        if let id, let localized = teamNames[id] {
            return localized
        }
        guard let name = clean(name) else { return nil }
        return teamNames[name.lowercased()] ?? text(name)
    }

    static func country(_ value: String?) -> String? {
        guard let value = clean(value) else { return nil }
        return countries[value.uppercased()] ?? countries[value.lowercased()] ?? value
    }

    static func teamCountry(teamId: String) -> String? {
        teamCountries[teamId].flatMap { country($0) }
    }

    static func teamCountry(team: Team) -> String? {
        country(team.country) ?? teamCountry(teamId: team.id)
    }

    static func year(_ value: Int) -> String {
        String(format: "%04d", value)
    }

    static func shortYear(_ value: Int) -> String {
        String(format: "%02d", abs(value) % 100)
    }

    static func seasonLabel(_ value: Int) -> String {
        "\(year(value)) 赛季"
    }

    static func raceLocation(city: String?, country: String?, countryCode: String?) -> String {
        let countryLabel = Self.country(country) ?? Self.country(countryCode)
        let cityLabel = clean(city).flatMap { value -> String? in
            // Several archive rows currently carry the country in the city field
            // and leave country blank. Avoid rendering "Canada · 加拿大".
            if Self.country(value) == countryLabel { return nil }
            return value
        }

        let parts = [cityLabel, countryLabel].compactMap { $0 }
        return parts.isEmpty ? "地点待补充" : parts.joined(separator: " · ")
    }

    static func raceCity(city: String?, country: String?, countryCode: String?) -> String {
        let countryLabel = Self.country(country) ?? Self.country(countryCode)
        guard let cityLabel = clean(city), Self.country(cityLabel) != countryLabel else {
            return countryLabel ?? "地点待补充"
        }
        return cityLabel
    }

    static func circuitName(id: String?, fallback: String?) -> String {
        if let id, let localized = circuitNames[id.lowercased()] {
            return localized
        }
        guard let fallback = clean(fallback) else { return "赛道待补充" }
        return circuitNames[fallback.lowercased()] ?? text(fallback)
    }

    private static func clean(_ value: String?) -> String? {
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed?.isEmpty == false ? trimmed : nil
    }

    private static let teamNames: [String: String] = [
        "alpine": "阿尔派",
        "aston-martin": "阿斯顿·马丁",
        "aston martin": "阿斯顿·马丁",
        "audi": "奥迪",
        "cadillac": "凯迪拉克",
        "ferrari": "法拉利",
        "haas": "哈斯",
        "mclaren": "迈凯伦",
        "mercedes": "梅赛德斯",
        "racing-bulls": "小红牛",
        "racing bulls": "小红牛",
        "red-bull": "红牛车队",
        "red bull": "红牛车队",
        "red bull racing": "红牛车队",
        "sauber": "索伯",
        "williams": "威廉姆斯"
    ]

    private static let teamCountries: [String: String] = [
        "alpine": "FRA",
        "aston-martin": "GBR",
        "audi": "GER",
        "cadillac": "USA",
        "ferrari": "ITA",
        "haas": "USA",
        "mclaren": "GBR",
        "mercedes": "GER",
        "racing-bulls": "ITA",
        "red-bull": "AUT",
        "sauber": "SUI",
        "williams": "GBR"
    ]

    private static let countries: [String: String] = [
        "arg": "阿根廷",
        "aus": "澳大利亚",
        "au": "澳大利亚",
        "australia": "澳大利亚",
        "az": "阿塞拜疆",
        "aze": "阿塞拜疆",
        "azerbaijan": "阿塞拜疆",
        "aut": "奥地利",
        "at": "奥地利",
        "austria": "奥地利",
        "bel": "比利时",
        "be": "比利时",
        "belgium": "比利时",
        "bra": "巴西",
        "br": "巴西",
        "brazil": "巴西",
        "can": "加拿大",
        "ca": "加拿大",
        "canada": "加拿大",
        "chn": "中国",
        "cn": "中国",
        "china": "中国",
        "de": "德国",
        "ger": "德国",
        "germany": "德国",
        "esp": "西班牙",
        "es": "西班牙",
        "spain": "西班牙",
        "fr": "法国",
        "fra": "法国",
        "france": "法国",
        "gb": "英国",
        "gbr": "英国",
        "uk": "英国",
        "united kingdom": "英国",
        "it": "意大利",
        "ita": "意大利",
        "italy": "意大利",
        "jpn": "日本",
        "jp": "日本",
        "japan": "日本",
        "mex": "墨西哥",
        "mx": "墨西哥",
        "mexico": "墨西哥",
        "mon": "摩纳哥",
        "mco": "摩纳哥",
        "mc": "摩纳哥",
        "monaco": "摩纳哥",
        "ned": "荷兰",
        "nl": "荷兰",
        "netherlands": "荷兰",
        "nzl": "新西兰",
        "qat": "卡塔尔",
        "qa": "卡塔尔",
        "qatar": "卡塔尔",
        "sgp": "新加坡",
        "sg": "新加坡",
        "singapore": "新加坡",
        "sui": "瑞士",
        "ch": "瑞士",
        "switzerland": "瑞士",
        "tha": "泰国",
        "uae": "阿联酋",
        "ae": "阿联酋",
        "united arab emirates": "阿联酋",
        "us": "美国",
        "usa": "美国",
        "united states": "美国"
    ]

    private static let circuitNames: [String: String] = [
        "albert-park-grand-prix-circuit": "阿尔伯特公园赛道",
        "albert park grand prix circuit": "阿尔伯特公园赛道",
        "shanghai-international-circuit": "上海国际赛车场",
        "shanghai international circuit": "上海国际赛车场",
        "suzuka-circuit": "铃鹿赛道",
        "suzuka circuit": "铃鹿赛道",
        "miami-international-autodrome": "迈阿密国际赛道",
        "miami international autodrome": "迈阿密国际赛道",
        "circuit-gilles-villeneuve": "吉尔·维伦纽夫赛道",
        "circuit gilles-villeneuve": "吉尔·维伦纽夫赛道",
        "circuit-de-monaco": "摩纳哥赛道",
        "circuit de monaco": "摩纳哥赛道",
        "circuit-de-barcelona-catalunya": "巴塞罗那-加泰罗尼亚赛道",
        "circuit de barcelona-catalunya": "巴塞罗那-加泰罗尼亚赛道",
        "red-bull-ring": "红牛环",
        "red bull ring": "红牛环",
        "silverstone-circuit": "银石赛道",
        "silverstone circuit": "银石赛道",
        "circuit-de-spa-francorchamps": "斯帕-弗朗科尔尚赛道",
        "circuit de spa-francorchamps": "斯帕-弗朗科尔尚赛道",
        "hungaroring": "亨格罗宁赛道",
        "circuit-zandvoort": "赞德沃特赛道",
        "circuit zandvoort": "赞德沃特赛道",
        "autodromo-nazionale-monza": "蒙扎国家赛车场",
        "autodromo nazionale monza": "蒙扎国家赛车场",
        "madring": "Madring 马德里赛道",
        "baku-city-circuit": "巴库城市赛道",
        "baku city circuit": "巴库城市赛道",
        "marina-bay-street-circuit": "滨海湾街道赛道",
        "marina bay street circuit": "滨海湾街道赛道",
        "circuit-of-the-americas": "美洲赛道",
        "circuit of the americas": "美洲赛道",
        "aut-dromo-hermanos-rodr-guez": "罗德里格斯兄弟赛道",
        "autodromo hermanos rodriguez": "罗德里格斯兄弟赛道",
        "aut-dromo-jos-carlos-pace": "若泽·卡洛斯·帕塞赛道",
        "autodromo jose carlos pace": "若泽·卡洛斯·帕塞赛道",
        "las-vegas-strip-circuit": "拉斯维加斯大道赛道",
        "las vegas strip circuit": "拉斯维加斯大道赛道",
        "lusail-international-circuit": "卢赛尔国际赛道",
        "lusail international circuit": "卢赛尔国际赛道",
        "yas-marina-circuit": "亚斯码头赛道",
        "yas marina circuit": "亚斯码头赛道"
    ]

    private static let replacements: [(String, String)] = [
        ("Kimi Antonelli", "基米·安东内利"),
        ("Lewis Hamilton", "刘易斯·汉密尔顿"),
        ("Max Verstappen", "马克斯·维斯塔潘"),
        ("Lando Norris", "兰多·诺里斯"),
        ("Oscar Piastri", "奥斯卡·皮亚斯特里"),
        ("George Russell", "乔治·拉塞尔"),
        ("Charles Leclerc", "夏尔·勒克莱尔"),
        ("Carlos Sainz", "卡洛斯·塞恩斯"),
        ("Sergio Perez", "塞尔吉奥·佩雷兹"),
        ("Sergio Pérez", "塞尔吉奥·佩雷兹"),
        ("Valtteri Bottas", "瓦尔特利·博塔斯"),
        ("Pierre Gasly", "皮埃尔·加斯利"),
        ("Esteban Ocon", "埃斯坦·奥康"),
        ("Daniel Ricciardo", "丹尼尔·里卡多"),
        ("Nico Hulkenberg", "尼科·霍肯伯格"),
        ("Nico Hülkenberg", "尼科·霍肯伯格"),
        ("Fernando Alonso", "费尔南多·阿隆索"),
        ("Michael Schumacher", "迈克尔·舒马赫"),
        ("Sebastian Vettel", "塞巴斯蒂安·维特尔"),
        ("Lance Stroll", "兰斯·斯托尔"),
        ("Alex Albon", "亚历山大·阿尔本"),
        ("Yuki Tsunoda", "角田裕毅"),
        ("Zhou Guanyu", "周冠宇"),
        ("Hamilton", "汉密尔顿"),
        ("Schumacher", "舒马赫"),
        ("Verstappen", "维斯塔潘"),
        ("Norris", "诺里斯"),
        ("Piastri", "皮亚斯特里"),
        ("Russell", "拉塞尔"),
        ("Leclerc", "勒克莱尔"),
        ("Sainz", "塞恩斯"),
        ("Perez", "佩雷兹"),
        ("Pérez", "佩雷兹"),
        ("Bottas", "博塔斯"),
        ("Gasly", "加斯利"),
        ("Ocon", "奥康"),
        ("Ricciardo", "里卡多"),
        ("Hulkenberg", "霍肯伯格"),
        ("Hülkenberg", "霍肯伯格"),
        ("Alonso", "阿隆索"),
        ("Vettel", "维特尔"),
        ("Stroll", "斯托尔"),
        ("Albon", "阿尔本"),
        ("Antonelli", "安东内利"),
        ("Red Bull Racing", "红牛车队"),
        ("Aston Martin", "阿斯顿·马丁"),
        ("Racing Bulls", "小红牛"),
        ("Mercedes", "梅赛德斯"),
        ("Ferrari", "法拉利"),
        ("McLaren", "迈凯伦"),
        ("Red Bull", "红牛"),
        ("Williams", "威廉姆斯"),
        ("Sauber", "索伯"),
        ("Alpine", "阿尔派"),
        ("Haas", "哈斯"),
        ("Cadillac", "凯迪拉克"),
        ("Audi", "奥迪")
    ].sorted { $0.0.count > $1.0.count }
}
