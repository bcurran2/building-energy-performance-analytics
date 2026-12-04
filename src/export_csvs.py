from pathlib import Path

from google.cloud import bigquery

PROJECT = "bdg2-energy"
DATASET = "bdg2_energy_perf"
PREFIX = "bep_"
TABLES = [
    "mart_building_yoy",
    "mart_site_monthly",
    "mart_building_monthly_demand",
    "mart_setpoint_scenario",
    "mart_building_anomalies",
    "mart_building_monthly",
]
OUT_DIR = Path(__file__).resolve().parent.parent / "exports"


def main():
    OUT_DIR.mkdir(exist_ok=True)
    client = bigquery.Client(project=PROJECT)
    for table in TABLES:
        sql = f"select * from `{PROJECT}.{DATASET}.{table}`"
        df = client.query(sql).to_dataframe()
        path = OUT_DIR / f"{PREFIX}{table.removeprefix('mart_')}.csv"
        df.to_csv(path, index=False)
        print(f"{path.name}: {len(df):,} rows")


if __name__ == "__main__":
    main()