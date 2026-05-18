import Foundation

/// Verified v3 career timeline copy for the current 2026 driver grid.
///
/// Source: `/Users/xc/Desktop/f1_2026_current_drivers_career_highlights_verified_v3_optimized.md`
/// Verified at: 2026-05-11, after Miami GP.
enum DriverCareerTimelineCatalog {
    static func highlights(for driverId: String) -> [DriverDetailHighlight]? {
        guard let entries = records[driverId], entries.isEmpty == false else {
            return nil
        }

        return entries.enumerated().map { index, entry in
            DriverDetailHighlight(
                id: "verified-timeline-\(driverId)-\(index)-\(entry.year)",
                year: entry.year,
                title: entry.title,
                subtitle: entry.subtitle,
                systemImage: systemImage(title: entry.title, subtitle: entry.subtitle)
            )
        }
    }

    private static func systemImage(title: String, subtitle: String) -> String {
        let text = "\(title) \(subtitle)"
        if text.contains("冠军") || text.contains("封王") || text.contains("首冠") || text.contains("七冠") || text.contains("四冠") || text.contains("双冠") {
            return "crown.fill"
        }
        if text.contains("首胜") || text.contains("胜利") || text.contains("胜") || text.contains("加冕") {
            return "trophy.fill"
        }
        if text.contains("领奖台") || text.contains("登台") || text.contains("podium") {
            return "medal.fill"
        }
        if text.contains("杆位") {
            return "flag.2.crossed.fill"
        }
        if text.contains("遗憾") || text.contains("低谷") || text.contains("失去") || text.contains("失守") || text.contains("争议") {
            return "exclamationmark.triangle.fill"
        }
        if text.contains("雨") || text.contains("湿干") {
            return "cloud.rain.fill"
        }
        if text.contains("加盟") || text.contains("升入") || text.contains("转入") || text.contains("回归") || text.contains("接班") || text.contains("新项目") || text.contains("席位") {
            return "arrow.triangle.branch"
        }
        if text.contains("新秀") || text.contains("少年") || text.contains("年轻") || text.contains("首秀") {
            return "sparkles"
        }
        if text.contains("P2") || text.contains("P4") || text.contains("P7") || text.contains("积分榜") || text.contains("复苏") {
            return "chart.line.uptrend.xyaxis"
        }
        return "flag.checkered"
    }

    private static let records: [String: [Entry]] = [
        "lando-norris": [
            .init(year: 2019, title: "进入 F1", subtitle: "McLaren 新时代核心登场"),
            .init(year: 2020, title: "首次登台", subtitle: "Austria 拿到生涯首个 podium"),
            .init(year: 2021, title: "索契遗憾", subtitle: "领先到最后，却被降雨改写命运"),
            .init(year: 2024, title: "首胜时刻", subtitle: "Miami 击败 Verstappen"),
            .init(year: 2025, title: "主场胜利", subtitle: "Silverstone 湿干转换中取胜"),
            .init(year: 2025, title: "世界冠军", subtitle: "Abu Dhabi P3 锁定首冠"),
            .init(year: 2026, title: "卫冕压力", subtitle: "1 号车回到 McLaren")
        ],
        "oscar-piastri": [
            .init(year: 2021, title: "F2 冠军", subtitle: "低级别履历完成封顶"),
            .init(year: 2023, title: "Sprint 首胜", subtitle: "Qatar 证明速度与成熟度"),
            .init(year: 2024, title: "正赛首胜", subtitle: "Hungary 迎来 Grand Prix 首胜"),
            .init(year: 2024, title: "Baku 硬仗", subtitle: "顶住 Leclerc 长时间追击"),
            .init(year: 2025, title: "Spa 关键胜", subtitle: "McLaren 队内冠军线白热化")
        ],
        "george-russell": [
            .init(year: 2018, title: "F2 冠军", subtitle: "Mercedes 青训完成晋升"),
            .init(year: 2020, title: "Sakhir 遗憾", subtitle: "胜利两次从手中滑走"),
            .init(year: 2021, title: "Williams 登台", subtitle: "Spa 雨战奇迹"),
            .init(year: 2022, title: "首胜时刻", subtitle: "São Paulo 带回 Mercedes 胜利"),
            .init(year: 2026, title: "新时代开局", subtitle: "Australia 率 Mercedes 1-2")
        ],
        "kimi-antonelli": [
            .init(year: 2024, title: "跳级路线", subtitle: "绕过 F3 直入 F2"),
            .init(year: 2025, title: "接班 Hamilton", subtitle: "Mercedes 把未来交给他"),
            .init(year: 2026, title: "首胜时刻", subtitle: "China 拿下 Grand Prix 首胜"),
            .init(year: 2026, title: "登顶积分榜", subtitle: "Japan 后成为年轻领跑者"),
            .init(year: 2026, title: "三连胜", subtitle: "Miami 顶住 Norris 压力")
        ],
        "max-verstappen": [
            .init(year: 2015, title: "少年入场", subtitle: "17 岁破格进入 F1"),
            .init(year: 2016, title: "18 岁首胜", subtitle: "Red Bull 首秀即胜"),
            .init(year: 2021, title: "时代交替", subtitle: "Abu Dhabi 首冠，但争议阴影伴随"),
            .init(year: 2023, title: "统治力天花板", subtitle: "单季 19 胜、10 连胜"),
            .init(year: 2024, title: "雨中逆袭", subtitle: "São Paulo 从 P17 到 P1"),
            .init(year: 2024, title: "四冠加冕", subtitle: "Las Vegas 锁定第四冠"),
            .init(year: 2025, title: "王朝受挑战", subtitle: "赢下收官战仍两分失冠")
        ],
        "isack-hadjar": [
            .init(year: 2025, title: "首秀低谷", subtitle: "Australia 出师不利"),
            .init(year: 2025, title: "首次积分", subtitle: "Japan 完成反弹"),
            .init(year: 2025, title: "首登领奖台", subtitle: "Zandvoort 打出新秀代表作"),
            .init(year: 2026, title: "升入 Red Bull", subtitle: "进入最残酷的队友环境")
        ],
        "charles-leclerc": [
            .init(year: 2017, title: "F2 冠军", subtitle: "Ferrari 青训核心完成晋升"),
            .init(year: 2019, title: "首胜时刻", subtitle: "Spa 挡住 Hamilton 的追击"),
            .init(year: 2019, title: "Monza 加冕", subtitle: "Tifosi 的红色主场胜利"),
            .init(year: 2024, title: "Monaco 圆梦", subtitle: "终于赢下家门口的比赛"),
            .init(year: 2024, title: "再胜 Monza", subtitle: "一停策略点燃 Ferrari 主场")
        ],
        "lewis-hamilton": [
            .init(year: 2007, title: "新秀即争冠", subtitle: "第一年就站上冠军战中心"),
            .init(year: 2008, title: "最后一弯首冠", subtitle: "Interlagos 用第五名夺冠"),
            .init(year: 2013, title: "押注 Mercedes", subtitle: "离开 McLaren 的历史级决定"),
            .init(year: 2014, title: "王朝开端", subtitle: "Abu Dhabi 第二冠"),
            .init(year: 2020, title: "92 胜改写历史", subtitle: "超越 Schumacher 胜场纪录"),
            .init(year: 2020, title: "雨中七冠", subtitle: "Turkey 追平 Schumacher 七冠"),
            .init(year: 2021, title: "百胜先生", subtitle: "Sochi 拿到第 100 胜"),
            .init(year: 2021, title: "争议收官", subtitle: "Abu Dhabi 失去第八冠机会"),
            .init(year: 2024, title: "945 天后再胜", subtitle: "Silverstone 情绪释放"),
            .init(year: 2025, title: "红色新篇章", subtitle: "加盟 Ferrari")
        ],
        "pierre-gasly": [
            .init(year: 2019, title: "跌回小牛", subtitle: "Red Bull 正队梦碎"),
            .init(year: 2019, title: "巴西冲线", subtitle: "抢下职业首个 podium"),
            .init(year: 2020, title: "Monza 首胜", subtitle: "爆冷赢下意大利大奖赛"),
            .init(year: 2024, title: "São Paulo 反弹", subtitle: "Alpine 双车登台")
        ],
        "franco-colapinto": [
            .init(year: 2024, title: "突然上位", subtitle: "Williams 给出 F1 正赛机会"),
            .init(year: 2024, title: "Baku 得分", subtitle: "替补身份打出说服力"),
            .init(year: 2025, title: "转入 Alpine", subtitle: "等待新的正赛窗口"),
            .init(year: 2026, title: "Miami P7", subtitle: "追平个人最佳完赛名次")
        ],
        "esteban-ocon": [
            .init(year: 2019, title: "失去席位", subtitle: "职业路径被迫暂停"),
            .init(year: 2020, title: "Sakhir 登台", subtitle: "拿到职业首个 podium"),
            .init(year: 2021, title: "Hungary 首胜", subtitle: "混乱中抓住职业最大机会"),
            .init(year: 2024, title: "São Paulo P2", subtitle: "Alpine 雨战奇迹"),
            .init(year: 2025, title: "加盟 Haas", subtitle: "进入职业新阶段")
        ],
        "oliver-bearman": [
            .init(year: 2024, title: "临危受命", subtitle: "Saudi Arabia 代打 Ferrari"),
            .init(year: 2024, title: "首秀得分", subtitle: "一战进入 F1 视野"),
            .init(year: 2025, title: "Haas 正赛席位", subtitle: "正式进入 F1"),
            .init(year: 2025, title: "Mexico P4", subtitle: "个人最佳，追平 Haas 队史级表现")
        ],
        "liam-lawson": [
            .init(year: 2023, title: "替补登场", subtitle: "Ricciardo 受伤后获得机会"),
            .init(year: 2023, title: "Singapore 首分", subtitle: "临时代打打出结果"),
            .init(year: 2025, title: "Red Bull 两站考验", subtitle: "高压席位迅速失守"),
            .init(year: 2025, title: "回到 Racing Bulls", subtitle: "职业重启开始")
        ],
        "arvid-lindblad": [
            .init(year: 2025, title: "F2 年轻胜者", subtitle: "低级别速度被确认"),
            .init(year: 2025, title: "提前拿到超级驾照", subtitle: "Red Bull 为其晋升铺路"),
            .init(year: 2026, title: "F1 首秀", subtitle: "Australia 进入 Q3 并拿到 P8"),
            .init(year: 2026, title: "新秀观察", subtitle: "Racing Bulls 新周期开始")
        ],
        "carlos-sainz": [
            .init(year: 2022, title: "首胜时刻", subtitle: "Silverstone 把杆位变成胜利"),
            .init(year: 2023, title: "Singapore 控场", subtitle: "唯一打破 Red Bull 全年胜利垄断"),
            .init(year: 2024, title: "术后复出", subtitle: "Australia 两周后回归即胜"),
            .init(year: 2025, title: "Williams 登台", subtitle: "新项目中继续证明价值")
        ],
        "alexander-albon": [
            .init(year: 2019, title: "被火速提拔", subtitle: "从 Toro Rosso 升入 Red Bull"),
            .init(year: 2020, title: "首登 podium", subtitle: "Mugello 拿下职业首个领奖台"),
            .init(year: 2021, title: "离开正赛席位", subtitle: "职业被迫暂停"),
            .init(year: 2022, title: "Williams 回归", subtitle: "重启 F1 生涯"),
            .init(year: 2025, title: "车队复苏", subtitle: "帮助 Williams 回到中游前列")
        ],
        "nico-hulkenberg": [
            .init(year: 2010, title: "Brazil 杆位", subtitle: "雨中打出职业早期神迹"),
            .init(year: 2020, title: "替补回归", subtitle: "临时上阵仍保持竞争力"),
            .init(year: 2023, title: "Haas 全职回归", subtitle: "重新拿到正赛席位"),
            .init(year: 2025, title: "首个 podium", subtitle: "Silverstone 终于站上领奖台"),
            .init(year: 2026, title: "Audi 新项目", subtitle: "老将成为新厂队经验核心")
        ],
        "gabriel-bortoleto": [
            .init(year: 2023, title: "F3 冠军", subtitle: "低级别首年封王"),
            .init(year: 2024, title: "F2 冠军", subtitle: "连续完成首年夺冠"),
            .init(year: 2025, title: "进入 F1", subtitle: "加入 Sauber/Audi 项目"),
            .init(year: 2025, title: "首个积分", subtitle: "Austria 完成 F1 破冰"),
            .init(year: 2026, title: "Audi 新阶段", subtitle: "与 Hulkenberg 组成新厂队阵容")
        ],
        "sergio-perez": [
            .init(year: 2020, title: "Sakhir 首胜", subtitle: "从最后追到第一"),
            .init(year: 2021, title: "Red Bull 首胜", subtitle: "Baku 把握 Verstappen 爆胎后的机会"),
            .init(year: 2022, title: "Monaco 胜利", subtitle: "街道赛专家代表作"),
            .init(year: 2023, title: "年度 P2", subtitle: "Red Bull 生涯最高排名"),
            .init(year: 2026, title: "Cadillac 回归", subtitle: "老将开启新厂队项目")
        ],
        "valtteri-bottas": [
            .init(year: 2017, title: "Mercedes 机会", subtitle: "接替 Rosberg 加入冠军车队"),
            .init(year: 2017, title: "Russia 首胜", subtitle: "挡住 Vettel 追击完成突破"),
            .init(year: 2019, title: "年度 P2", subtitle: "进入个人 Mercedes 高峰"),
            .init(year: 2021, title: "十胜车手", subtitle: "完成 Mercedes 生涯主要成就"),
            .init(year: 2026, title: "Cadillac 回归", subtitle: "新队经验核心")
        ],
        "fernando-alonso": [
            .init(year: 2001, title: "Minardi 初露锋芒", subtitle: "未来冠军材料登场"),
            .init(year: 2003, title: "年轻首胜", subtitle: "Hungary 开启冠军级生涯"),
            .init(year: 2005, title: "首次封王", subtitle: "终结 Schumacher-Ferrari 王朝"),
            .init(year: 2006, title: "完成双冠", subtitle: "Renault 黄金时代封顶"),
            .init(year: 2012, title: "Valencia 奇迹", subtitle: "从 P11 逆袭主场胜利"),
            .init(year: 2021, title: "防守大师课", subtitle: "Hungary 帮助 Ocon 首胜"),
            .init(year: 2021, title: "七年后再登台", subtitle: "Qatar 完成回归证明"),
            .init(year: 2023, title: "Aston Martin 回春", subtitle: "八次 podium 的老将复兴"),
            .init(year: 2026, title: "第 23 个赛季", subtitle: "继续刷新长寿传奇")
        ],
        "lance-stroll": [
            .init(year: 2017, title: "年轻登台", subtitle: "Baku 拿到职业首个 podium"),
            .init(year: 2020, title: "土耳其杆位", subtitle: "雨战排位打出职业最佳单圈"),
            .init(year: 2023, title: "伤后回归", subtitle: "Bahrain 带伤完赛并拿分"),
            .init(year: 2026, title: "继续 Aston Martin", subtitle: "长期项目进入新周期")
        ]
    ]
}

private struct Entry: Hashable, Sendable {
    var year: Int
    var title: String
    var subtitle: String
}
