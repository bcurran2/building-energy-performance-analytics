"""Fit a weather baseline per building on 2016 and predict expected use for both years.

For each building, search a grid of cooling and heating balance points (base temperatures)
and keep the pair that fits the baseline year best. Coefficients are constrained to be
non-negative: separate weekday and weekend base loads, plus cooling and heating slopes.
"""
import os

import numpy as np
import pandas as pd
from google.cloud import bigquery
from scipy.optimize import nnls

PROJECT = os.environ.get("GCP_PROJECT", "bdg2-energy")
DATASET = "bdg2_energy_perf"
LOCATION = "US"

COOLING_BASES = range(50, 79, 2)
HEATING_BASES = range(44, 69, 2)

client = bigquery.Client(project=PROJECT, location=LOCATION)


def load_daily():
    sql = f"""
        select building_id, site_id, obs_date, period, is_weekend, kwh, avg_temp_f
        from `{PROJECT}.{DATASET}.int_building_daily`
    """
    return client.query(sql).to_dataframe()


def build_X(df, cooling_base, heating_base):
    temp = df["avg_temp_f"].to_numpy(dtype=float)
    weekend = df["is_weekend"].to_numpy(dtype=float)
    return np.column_stack([
        1 - weekend,
        weekend,
        np.maximum(temp - cooling_base, 0),
        np.maximum(heating_base - temp, 0),
    ])


def fit_building(train):
    y = train["kwh"].to_numpy(dtype=float)
    best = None
    for cooling_base in COOLING_BASES:
        for heating_base in HEATING_BASES:
            if heating_base > cooling_base:
                continue
            X = build_X(train, cooling_base, heating_base)
            coef, rnorm = nnls(X, y)
            if best is None or rnorm < best[0]:
                best = (rnorm, cooling_base, heating_base, coef)

    _, cooling_base, heating_base, coef = best
    X = build_X(train, cooling_base, heating_base)
    resid = y - X @ coef
    n, p = X.shape
    ss_res = float(resid @ resid)
    ss_tot = float(((y - y.mean()) ** 2).sum())
    rmse = np.sqrt(ss_res / (n - p))
    weather_kwh = coef[2] * X[:, 2].mean() + coef[3] * X[:, 3].mean()
    stats = {
        "cooling_base_f": cooling_base,
        "heating_base_f": heating_base,
        "n_train_days": n,
        "r_squared": 1 - ss_res / ss_tot if ss_tot > 0 else np.nan,
        "cv_rmse": rmse / y.mean(),
        "weather_driven_share": weather_kwh / y.mean(),
    }
    return coef, stats


def fit_all(daily):
    models, predictions = [], []
    for building_id, grp in daily.groupby("building_id"):
        train = grp[grp["period"] == "baseline"]
        if len(train) < 30:
            continue
        coef, stats = fit_building(train)
        cooling_base = stats["cooling_base_f"]
        heating_base = stats["heating_base_f"]
        X = build_X(grp, cooling_base, heating_base)

        out = grp[["building_id", "site_id", "obs_date", "period", "kwh", "avg_temp_f", "is_weekend"]].copy()
        out = out.rename(columns={"kwh": "actual_kwh"})
        out["cdd_fit"] = X[:, 2]
        out["hdd_fit"] = X[:, 3]
        out["expected_kwh"] = X @ coef
        train_X = build_X(train, cooling_base, heating_base)
        out["in_baseline_range"] = (
            (out["cdd_fit"] <= train_X[:, 2].max()) & (out["hdd_fit"] <= train_X[:, 3].max())
        )
        predictions.append(out)

        models.append({
            "building_id": building_id,
            "site_id": grp["site_id"].iloc[0],
            "weekday_base_kwh": coef[0],
            "weekend_base_kwh": coef[1],
            "cdd_coef": coef[2],
            "hdd_coef": coef[3],
            **stats,
        })

    models_df = pd.DataFrame(models)
    models_df["fit_quality"] = np.select(
        [models_df["cv_rmse"] <= 0.15, models_df["cv_rmse"] <= 0.30],
        ["good", "fair"],
        default="low confidence",
    )
    return models_df, pd.concat(predictions, ignore_index=True)


def write_table(df, name):
    table_id = f"{PROJECT}.{DATASET}.{name}"
    job_config = bigquery.LoadJobConfig(write_disposition="WRITE_TRUNCATE")
    client.load_table_from_dataframe(df, table_id, job_config=job_config).result()
    print(f"Wrote {len(df):,} rows to {table_id}")


def main():
    daily = load_daily()
    print(f"Loaded {len(daily):,} building-days")
    models_df, predictions_df = fit_all(daily)
    write_table(models_df, "baseline_models")
    write_table(predictions_df, "daily_expected")
    print(models_df["fit_quality"].value_counts().to_string())


if __name__ == "__main__":
    main()