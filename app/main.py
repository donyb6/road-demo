import sys
from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(PROJECT_ROOT))

import pandas as pd
import streamlit as st
from sqlalchemy import text

import queries as q
from config.db import get_session

st.set_page_config(page_title="Ghana Road Accidents", page_icon="🚦", layout="wide")

@st.cache_data(ttl=300, show_spinner=False)
def run(sql: str, regions: tuple = ()) -> pd.DataFrame:
    session = get_session()
    try:
        params = {"regions": list(regions)} if ":regions" in sql else {}
        return pd.read_sql(text(sql), session.connection(), params=params)
    finally:
        session.close()

# header and filter
st.title("🚦 Ghana Road Accidents Dashboard")
st.caption("Made with synthetic data.")

SELECT_ALL = "Select all"


def on_region_change():
    pick = st.session_state.region_pick
    if pick and pick[-1] == SELECT_ALL:
        st.session_state.region_pick = [SELECT_ALL]
    elif SELECT_ALL in pick:
        pick.remove(SELECT_ALL)
        st.session_state.region_pick = pick
    if len([p for p in st.session_state.region_pick if p != SELECT_ALL]) > 2:
        st.session_state.region_pick = []
        st.session_state.region_reset = True


regions = run(q.REGIONS)["region"].tolist()
st.sidebar.multiselect(
    "Region",
    [SELECT_ALL] + regions,
    key="region_pick",
    on_change=on_region_change,
    placeholder="All regions",
)
if st.session_state.pop("region_reset", False):
    st.sidebar.warning("More than 2 regions picked, so the filter was reset to all regions.")

pick = st.session_state.region_pick
region = () if SELECT_ALL in pick else tuple(pick)

st.sidebar.markdown("---")
st.sidebar.caption("Counts by vehicle, factor and defect use bridge tables, "
                   "so one accident can appear under several categories.")

# kpis
k = run(q.KPIS, region).iloc[0]
c1, c2, c3, c4, c5 = st.columns(5)
c1.metric("Accidents", f"{int(k.accidents):,}")
c2.metric("Deaths", f"{int(k.deaths):,}")
c3.metric("Serious injuries", f"{int(k.serious_injuries):,}")
c4.metric("Minor injuries", f"{int(k.minor_injuries):,}")
c5.metric("Recorded damage (GHS)", f"{float(k.total_damage_ghs):,.0f}",
          help=f"Based on {int(k.damage_cost_recorded)} accidents with a cost recorded.")

# tabs
t_overview, t_when, t_why, t_where = st.tabs(
    ["Overview", "When", "Why", "Where"]
)

with t_overview:
    left, right = st.columns(2)
    with left:
        st.subheader("Accidents by region")
        region_data = run(q.BY_REGION)
        st.bar_chart(region_data, x="region", y="accidents", color="region")
    with right:
        st.subheader("Accidents by vehicle type")
        vehicle_data = run(q.BY_VEHICLE, region)
        st.bar_chart(vehicle_data, x="vehicle_type", y="accidents", color="vehicle_type")

with t_when:
    left, right = st.columns(2)
    with left:
        st.subheader("Accidents by hour of day")
        st.bar_chart(run(q.BY_HOUR, region).set_index("hour_of_day")["accidents"])
    with right:
        st.subheader("Accidents by day of week")
        st.bar_chart(run(q.BY_DAY, region).set_index("day_name")["accidents"])
    st.subheader("Day/night and peak/off-peak")
    st.dataframe(run(q.PERIOD_PEAK, region), use_container_width=True, hide_index=True)

with t_why:
    left, right = st.columns(2)
    with left:
        st.subheader("Primary cause")
        st.bar_chart(run(q.BY_CAUSE, region).set_index("primary_cause")["accidents"])
    with right:
        st.subheader("Contributing factors")
        st.bar_chart(run(q.BY_FACTOR, region).set_index("factor_name")["accidents"])
    st.subheader("Road defects")
    st.bar_chart(run(q.BY_DEFECT, region).set_index("defect_name")["accidents"])

with t_where:
    st.subheader("Top 10 most dangerous road segments")
    st.dataframe(run(q.TOP_ROAD_SEGMENTS, region), use_container_width=True, hide_index=True)

    pts = run(q.MAP_POINTS, region)
    total = int(k.accidents)
    st.subheader("Accident locations")
    st.caption(f"Showing {len(pts)} of {total} accidents. The rest have no coordinates in the source data.")
    if pts.empty:
        st.info("No accidents with coordinates for this selection.")
    else:
        st.map(pts)