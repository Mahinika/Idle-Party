# Analytics and vitals reports (read only)

Two scripts read live data with the shared service account
`play-console@idle-party-505709.iam.gserviceaccount.com`. Key lookup is in
`tool/google_sa.py` (cloud: `PLAY_SERVICE_ACCOUNT_JSON_B64`). Never print the key.
Nothing here writes to Firebase, GA4 or Play.

## Firebase Analytics: `tool/analytics_report.py`

GA4 Data API on property **553483182** (Firebase `idle-party-4a2e9`).
Default stream is the Play app (`com.idleparty.app`, 15753272644);
`--stream test|capture|all` for the others.

```
python3 tool/analytics_report.py                       # all sections, 28 days
python3 tool/analytics_report.py --section ads,retention --days 14
python3 tool/analytics_report.py --event rewarded_load_fail --by appVersion
python3 tool/analytics_report.py --json
```

Sections: `overview`, `funnel`, `retention` (weekly install cohorts, D1/D3/D7/D14/D30),
`ads`, `store`, `stability` (crash-free users and `app_exception` per version),
`versions` (play and ads per active user, per app version, for before/after a release).

Access (set 2026-12-09): Google Analytics Data API enabled in Cloud project
`idle-party-505709`; the account has **Viewer** on the GA4 property.

An event param is only a report dimension after it is registered in GA4 →
Admin → Custom definitions, and only from that day on. Registered:
`reason`, `cohort`, `step_id`, and `placement` (from 2026-12-09). Not registered: `build_mode`.
The ads section prints the per-placement split; it fills from 2026-12-09 on.

BigQuery export stays off ([ANALYTICS.md](ANALYTICS.md): Spark plan, no BigQuery).
Crashlytics has no read API without BigQuery, so crash detail lives in the
Firebase console; the scripts give rates and counts.

## Play Vitals: `tool/play_vitals_report.py`

Play Developer Reporting API for `com.idleparty.app`: crash and ANR rates
(plain and user-perceived) per versionCode, plus the top error issues.

```
python3 tool/play_vitals_report.py --days 7
python3 tool/play_vitals_report.py --fail-above 1.09    # exit 1 over Play's bad-behavior line
```

Play hides vitals until enough users are on the app. Until then the
report says "No rows" rather than 0%. Access: the account's Play Console
app permission to view app information (already in place).
