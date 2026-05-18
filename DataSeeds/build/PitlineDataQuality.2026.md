# PITLINE Data Quality Report

- Generated at: `2026-05-18T03:52:04Z`
- Year: `2026`
- Overall: `pass`
- Blockers: `0`
- Warnings: `1`
- Info: `0`

## Metrics

```json
{
  "archive": {
    "foreignKeyErrors": 0,
    "tableCounts": {
      "data_sources": 2671,
      "drivers": 799,
      "teams": 292,
      "circuits": 79,
      "seasons": 77,
      "race_weekends": 1171,
      "race_sessions": 460,
      "race_results": 25467,
      "qualifying_results": 8424,
      "sprint_results": 523,
      "driver_season_standings": 1677,
      "constructor_season_standings": 711
    },
    "season": {
      "year": 2026,
      "name": "2026 Formula 1 Season",
      "current_round": 5,
      "completed_rounds": 4,
      "total_rounds": 22,
      "phase": "in-progress",
      "source_id": "f1-official-2026-calendar"
    },
    "raceWeekendCount": 22,
    "raceSessionCount": 110,
    "raceStatusCounts": [
      {
        "status": "done",
        "count": 4
      },
      {
        "status": "next",
        "count": 1
      },
      {
        "status": "upcoming",
        "count": 17
      }
    ],
    "sessionTypeCounts": [
      {
        "session_type": "FP1",
        "count": 22
      },
      {
        "session_type": "FP2",
        "count": 16
      },
      {
        "session_type": "FP3",
        "count": 16
      },
      {
        "session_type": "Q",
        "count": 22
      },
      {
        "session_type": "RACE",
        "count": 22
      },
      {
        "session_type": "SPR",
        "count": 6
      },
      {
        "session_type": "SQ",
        "count": 6
      }
    ],
    "circuitsMissingCoreFacts": 71,
    "dataSourcesMissingUrl": 0
  },
  "snapshot": {
    "snapshotCounts": {
      "teams": 11,
      "drivers": 22,
      "races": 22,
      "sourceLinks": 66
    }
  }
}
```

## Issues

### Warning

- `circuit_core_facts_missing`: One or more circuits are missing length/laps/race distance.
  - context: `{"rows": [{"id": "adelaide-street-circuit", "display_name_en": "Adelaide Street Circuit"}, {"id": "ain-diab-circuit", "display_name_en": "Ain-Diab Circuit"}, {"id": "aintree-racecourse", "display_name_en": "Aintree Racecourse"}, {"id": "albert-park-grand-prix-circuit", "display_name_en": "Albert Park Grand Prix Circuit"}, {"id": "aut-dromo-do-estoril", "display_name_en": "Autódromo do Estoril"}, {"id": "aut-dromo-hermanos-rodr-guez", "display_name_en": "Autódromo Hermanos Rodríguez"}, {"id": "aut-dromo-internacional-do-rio-de-janeiro", "display_name_en": "Autódromo Internacional do Rio de Janeiro"}, {"id": "aut-dromo-jos-carlos-pace", "display_name_en": "Autódromo José Carlos Pace"}, {"id": "aut-dromo-juan-y-oscar-g-lvez", "display_name_en": "Autódromo Juan y Oscar Gálvez"}, {"id": "autodromo-internazionale-enzo-e-dino-ferrari", "display_name_en": "Autodromo Internazionale Enzo e Dino Ferrari"}, {"id": "autodromo-nazionale-monza", "display_name_en": "Autodromo Nazionale Monza"}, {"id": "automobil-verkehrs-und-bungs-stra-e", "display_name_en": "Automobil-Verkehrs und Übungs-Straße"}, {"id": "bahrain-international-circuit", "display_name_en": "Bahrain International Circuit"}, {"id": "baku-city-circuit", "display_name_en": "Baku City Circuit"}, {"id": "brands-hatch-circuit", "display_name_en": "Brands Hatch Circuit"}, {"id": "bremgarten", "display_name_en": "Bremgarten"}, {"id": "buddh-international-circuit", "display_name_en": "Buddh International Circuit"}, {"id": "bugatti-au-mans", "display_name_en": "Bugatti Au Mans"}, {"id": "caesars-palace", "display_name_en": "Caesars Palace"}, {"id": "charade-circuit", "display_name_en": "Charade Circuit"}]}`
