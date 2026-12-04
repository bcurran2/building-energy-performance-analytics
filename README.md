# Building Energy Performance Analytics

Weather-normalized electricity use for 975 commercial buildings across 8 sites in the open BDG2 dataset, comparing 2017 to 2016. The project separates how much of a year-over-year change is explained by weather from how much is left over, flags buildings whose unexplained change is large, and estimates demand and cost scenarios.

**Live Dashboards:** [Building Energy Performance Analytics on Tableau Public](https://public.tableau.com/app/profile/brian.curran/viz/BuildingEnergyPerformanceAnalytics/PortfolioOverview)

![Portfolio Overview](assets/portfolio_overview_tableau.png)

## The Question

Raw year-over-year energy numbers mix two things: a hotter or colder year, and a change in how a building actually performs. For each building this project fits a weather baseline on 2016, predicts what 2017 should have looked like under 2017 weather, and splits the change:

    raw change = weather effect + underlying change

Underlying change is what weather does not explain. Buildings are flagged when it is 10% or more of their 2016 use (a project-defined threshold, not an industry standard).

## Data

- **Source:** Building Data Genome Project 2 (BDG2), hourly electricity meters and site weather, 2016-2017. Miller, C., et al. (2020), *Scientific Data* 7, 368. https://github.com/buds-lab/building-data-genome-project-2
- **Scope:** electricity only, 8 sites (Bull, Fox, Panther, Cockatoo, Hog, Rat, Bear, Peacock).
- **Usable buildings:** at least 200 complete days in 2016, at least 270 in 2017, and under 10% zero-use days (`int_building_quality`).

## Method

1. **Baseline models** (`src/fit_baselines.py`). For each building, a grid search over cooling and heating balance-point temperatures. At each pair, a non-negative least squares fit estimates separate weekday and weekend base loads plus cooling and heating slopes. The pair with the lowest error on 2016 is kept. 2017 is predicted from that model.
2. **Fit quality** is labeled by CV(RMSE) on the 2016 fit: good at 0.15 or below, fair at 0.30 or below, otherwise low confidence. These cutoffs are project-defined. Low-confidence buildings get their own flag instead of an anomaly call.
3. **Year-over-year decomposition** on calendar-matched days only, so missing days in one year do not distort the comparison.
4. **Setpoint scenario.** Each building's fitted cooling balance point is raised 2°F and its heating balance point lowered 2°F, and the model is re-run on 2017 weather. The difference is the modeled savings. A balance point is a statistical property of the building's load, not a measured thermostat setpoint, so this is a modeled what-if, not a measurement.
5. **Demand.** Peak kW is the highest hourly reading in a building-month, and load factor is average kW divided by peak kW. Data is hourly, so true 15-minute peaks are not visible.

## Pipeline

    BDG2 raw tables (BigQuery, bdg2_raw)
      -> dbt staging and intermediate models
      -> src/fit_baselines.py (baseline_models, daily_expected)
      -> dbt marts
      -> src/export_csvs.py (exports/bep_*.csv)
      -> Tableau Public dashboards

The raw BDG2 tables are loaded into BigQuery separately; the load step is not part of this repo. Everything runs in the BigQuery free sandbox, so there are no cloud costs. The Tableau workbook reads the exported CSVs.

### Marts

| Model | Grain | Used for |
|---|---|---|
| `mart_building_yoy` | building | Decomposition, fit quality |
| `mart_site_monthly` | site-month | Portfolio timeline |
| `mart_building_monthly` | building-month | Building drill-down |
| `mart_building_anomalies` | building | Anomaly status and ranking |
| `mart_building_monthly_demand` | building-month | Peak kW, load factor, cost |
| `mart_setpoint_scenario` | building | Modeled 2°F setpoint savings |

## Dashboards

### Portfolio Overview

Monthly actual vs weather-expected use, year-over-year use per building day, and the decomposition into total, weather and underlying change, filterable by site.

![Portfolio Overview](assets/portfolio_overview_tableau.png)

### Building Drill-Down

Top 15 buildings by underlying change per site, with a monthly actual vs expected view that follows the selected building. Filters for site, space use and anomaly status.

![Building Drill-Down](assets/building_drill_down_tableau.png)

### Demand and Cost

Energy and demand cost, average load factor by space use, and modeled setpoint savings by site and space use.

![Demand and Cost](assets/demand_and_cost_tableau.png)

A Power BI version is planned.

## Cost Assumptions

All dollar figures use **illustrative placeholder rates, not taken from any utility tariff or other source**:

- Energy: $0.10 per kWh (`energy_rate_per_kwh`)
- Demand: $12 per kW of monthly peak (`demand_rate_per_kw`)

Demand cost is calculated per building and summed, so it adds up each building's own peak and does not reflect the site's coincident peak. Treat the dollar values as a way to size relative differences, not as a bill estimate. Change the rates in `dbt/dbt_project.yml` or pass `--vars`.

## Limitations

- Results are weather-normalized performance change, not proof of cause. The dataset has no retrofit, controls or occupancy dates.
- Two years of data. The baseline is one year, and 2017 days outside the 2016 temperature range are marked `in_baseline_range = false`.
- Electricity only. No gas, steam or chilled water.
- Hourly resolution, so demand figures are hourly peaks.
- Panther and Cockatoo have gaps in 2016; matched-day comparison is used for that reason.
- Setpoint savings are modeled from fitted balance points and are not measured.

## Running It

Requires Python, dbt Core with the BigQuery adapter, and a BigQuery project (default `bdg2-energy`, override with the `GCP_PROJECT` environment variable) with the raw BDG2 tables loaded.

    pip install -r requirements.txt

    cd dbt
    dbt deps
    dbt build --select path:models/staging path:models/intermediate
    cd ..

    python src/fit_baselines.py

    cd dbt
    dbt build --select path:models/marts
    cd ..

    python src/export_csvs.py

Run `src/` scripts from the repo root. Optional dbt vars: `anomaly_threshold_pct` (default 0.10), `setpoint_shift_f` (default 2).

## Repository Layout

    assets/                   dashboard screenshots
    dbt/models/staging        typed views over the raw tables
    dbt/models/intermediate   daily rollups and data-quality screen
    dbt/models/marts          dashboard-ready tables
    src/fit_baselines.py      per-building baseline fits
    src/export_csvs.py        CSV exports for Tableau
    exports/                  bep_*.csv