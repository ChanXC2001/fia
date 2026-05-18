import Foundation

struct TeamOfficialProfile: Hashable {
    var fullName: String
    var countryCode: String
    var baseLocation: String
    var teamPrincipal: String
    var technicalChief: String
    var chassisName: String
    var engineName: String
    var firstTeamEntry: Int
    var profileUrl: String
    var wikipediaUrl: String
}

enum TeamOfficialProfileCatalog {
    static func profile(for teamId: String) -> TeamOfficialProfile? {
        profiles[teamId]
    }

    // Current-season profile fields mirror Formula1.com Team Profile data and
    // act only as a fallback when bundled SQLite/JSON rows are incomplete.
    private static let profiles: [String: TeamOfficialProfile] = [
        "alpine": .init(
            fullName: "BWT Alpine Formula One Team",
            countryCode: "FR",
            baseLocation: "Enstone, United Kingdom",
            teamPrincipal: "Flavio Briatore",
            technicalChief: "David Sanchez",
            chassisName: "A526",
            engineName: "Mercedes",
            firstTeamEntry: 1986,
            profileUrl: "https://www.formula1.com/en/teams/alpine",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Alpine_F1_Team"
        ),
        "aston-martin": .init(
            fullName: "Aston Martin Aramco Formula One Team",
            countryCode: "GB",
            baseLocation: "Silverstone, United Kingdom",
            teamPrincipal: "Adrian Newey",
            technicalChief: "Enrico Cardile",
            chassisName: "AMR26",
            engineName: "Honda",
            firstTeamEntry: 2018,
            profileUrl: "https://www.formula1.com/en/teams/aston-martin",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Aston_Martin_in_Formula_One"
        ),
        "audi": .init(
            fullName: "Audi Revolut F1 Team",
            countryCode: "DE",
            baseLocation: "Hinwil, Switzerland",
            teamPrincipal: "Mattia Binotto",
            technicalChief: "James Key",
            chassisName: "R26",
            engineName: "Audi",
            firstTeamEntry: 2026,
            profileUrl: "https://www.formula1.com/en/teams/audi",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Audi_in_Formula_One"
        ),
        "cadillac": .init(
            fullName: "Cadillac Formula 1 Team",
            countryCode: "US",
            baseLocation: "Silverstone, United Kingdom",
            teamPrincipal: "Graeme Lowdon",
            technicalChief: "Nick Chester",
            chassisName: "MAC-26",
            engineName: "Ferrari",
            firstTeamEntry: 2026,
            profileUrl: "https://www.formula1.com/en/teams/cadillac",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Cadillac_in_Formula_One"
        ),
        "ferrari": .init(
            fullName: "Scuderia Ferrari HP",
            countryCode: "IT",
            baseLocation: "Maranello, Italy",
            teamPrincipal: "Frédéric Vasseur",
            technicalChief: "Loic Serra / Enrico Gualtieri",
            chassisName: "SF-26",
            engineName: "Ferrari",
            firstTeamEntry: 1950,
            profileUrl: "https://www.formula1.com/en/teams/ferrari",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Scuderia_Ferrari"
        ),
        "haas": .init(
            fullName: "TGR Haas F1 Team",
            countryCode: "US",
            baseLocation: "Kannapolis, United States",
            teamPrincipal: "Ayao Komatsu",
            technicalChief: "Andrea De Zordo",
            chassisName: "VF-26",
            engineName: "Ferrari",
            firstTeamEntry: 2016,
            profileUrl: "https://www.formula1.com/en/teams/haas",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Haas_F1_Team"
        ),
        "mclaren": .init(
            fullName: "McLaren Mastercard F1 Team",
            countryCode: "GB",
            baseLocation: "Woking, United Kingdom",
            teamPrincipal: "Andrea Stella",
            technicalChief: "Peter Prodromou / Neil Houldey",
            chassisName: "MCL40",
            engineName: "Mercedes",
            firstTeamEntry: 1966,
            profileUrl: "https://www.formula1.com/en/teams/mclaren",
            wikipediaUrl: "https://en.wikipedia.org/wiki/McLaren"
        ),
        "mercedes": .init(
            fullName: "Mercedes-AMG PETRONAS Formula One Team",
            countryCode: "DE",
            baseLocation: "Brackley, United Kingdom",
            teamPrincipal: "Toto Wolff",
            technicalChief: "James Allison",
            chassisName: "W17",
            engineName: "Mercedes",
            firstTeamEntry: 1970,
            profileUrl: "https://www.formula1.com/en/teams/mercedes",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Mercedes-Benz_in_Formula_One"
        ),
        "racing-bulls": .init(
            fullName: "Visa Cash App Racing Bulls Formula One Team",
            countryCode: "IT",
            baseLocation: "Faenza, Italy",
            teamPrincipal: "Alan Permane",
            technicalChief: "Tim Goss",
            chassisName: "VCARB 03",
            engineName: "Red Bull Ford",
            firstTeamEntry: 1985,
            profileUrl: "https://www.formula1.com/en/teams/racing-bulls",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Racing_Bulls_S.p.A."
        ),
        "red-bull": .init(
            fullName: "Oracle Red Bull Racing",
            countryCode: "AT",
            baseLocation: "Milton Keynes, United Kingdom",
            teamPrincipal: "Laurent Mekies",
            technicalChief: "Pierre Waché",
            chassisName: "RB22",
            engineName: "Red Bull Ford",
            firstTeamEntry: 1997,
            profileUrl: "https://www.formula1.com/en/teams/red-bull-racing",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Red_Bull_Racing"
        ),
        "williams": .init(
            fullName: "Atlassian Williams F1 Team",
            countryCode: "GB",
            baseLocation: "Grove, United Kingdom",
            teamPrincipal: "James Vowles",
            technicalChief: "Pat Fry",
            chassisName: "FW48",
            engineName: "Mercedes",
            firstTeamEntry: 1978,
            profileUrl: "https://www.formula1.com/en/teams/williams",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Williams_Racing"
        )
    ]
}
