# Product research and priorities

TrioPC is a Nightscout companion and remains a prototype, especially for remote bolus requests. Product design must make data freshness, missing data and the limits of remote-control evidence clear.

## Useful information

- **Glucose history and range:** the commonly used 70–180 mg/dL reference range is not everyone's personal target. The CDC describes time in range as the proportion of time in an individual's target range; targets vary by person. TrioPC's 24-hour panel reports the percentage of available readings, not clinical time in range, and does not assume missing readings are in range. The 288-entry fetch limit can further reduce available history. [CDC: continuous glucose monitors](https://www.cdc.gov/diabetes/treatment/continuous-glucose-monitors.html)
- **Longer-term patterns:** the ADA describes 10–14 days of data with at least 70% CGM activity for assessing glycemic status. A proper longer-term report needs a bounded historical fetch, coverage calculation, gaps, deduplication and clear individual targets. Do not present a partial 24-hour sample as an AGP or GMI. [ADA Standards of Care 2025](https://diabetesjournals.org/care/article/48/Supplement_1/S128/157561/6-Glycemic-Goals-and-Hypoglycemia-Standards-of)
- **Active insulin and carbs:** Trio displays IOB and COB from its most recent loop cycle, alongside basal information. Trio's Nightscout upload schema includes `openaps.iob`, `suggested`, `enacted` and pump fields, but each value and timestamp needs validation before use. Preserve provenance and distinguish unavailable data from zero; do not infer pump delivery. [Trio interface](https://triodocs.org/usage/interface/); [Trio Nightscout status model, v1.0.2 baseline](https://github.com/nightscout/Trio/blob/0b29cd53415e7f0e668677749cad8daf81c68c2f/Trio/Sources/Models/NightscoutStatus.swift)
- **Treatment context:** meal, bolus and basal history help explain changes, but records can be delayed or incomplete. Avoid adding them up as delivered insulin without reconciling source semantics and duplicates.
- **Connectivity and onboarding:** make sample data and stale readings obvious, explain connection errors in plain language, and provide a stable signed distribution so Keychain and notifications behave consistently across upgrades.

## Next steps

1. Validate IOB/COB fields and their independent timestamps against synthetic fixtures based on Trio's serializer and a user-controlled test server, then display last-known values with source and age.
2. Design a history view with explicit coverage and personalized thresholds before adding multi-day statistics.
3. Improve onboarding, accessibility, empty/error states, and packaging; test with real users without collecting their health data.
4. Keep remote control separately opt-in and retain the existing journal and uncertainty safeguards. Reliable delivery confirmation requires the phone-side protocol and reconciliation work in `control-design.md`.
