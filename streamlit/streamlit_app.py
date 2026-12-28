import streamlit as st
from snowflake.snowpark.context import get_active_session

session = get_active_session()
st.title("Medicare Part D drug costs, 2013-2024")
st.caption("Source: CMS Medicare Part D Prescribers by Geography and Drug (gross cost, before rebates)")

# National trend

trend = session.table("PARTD_DB.ANALYTICS.NATIONAL_TREND").to_pandas()
for col in ["COST_BILLIONS", "CLAIMS", "COST_PER_CLAIM", "YOY_COST_PCT"]:
    trend[col] = trend[col].astype(float)
trend = trend.sort_values("YEAR")
trend["YEAR"] = trend["YEAR"].astype(int).astype(str)   # show 2013, not 2,013
latest = trend.iloc[-1]

c1, c2, c3 = st.columns(3)
c1.metric(f"{int(latest['YEAR'])} total cost", f"${latest['COST_BILLIONS']:.1f}B",
          f"{latest['YOY_COST_PCT']:.1f}% vs prior year")
c2.metric("Claims", f"{latest['CLAIMS'] / 1e9:.2f}B")
c3.metric("Cost per claim", f"${latest['COST_PER_CLAIM']:.2f}")

st.subheader("Total gross drug cost by year ($ billions)")
st.line_chart(trend, x="YEAR", y="COST_BILLIONS")

# State comparison
states = session.table("PARTD_DB.ANALYTICS.STATE_COST_PER_CLAIM").to_pandas()
states["COST_PER_CLAIM"] = states["COST_PER_CLAIM"].astype(float)
states["YEAR"] = states["YEAR"].astype(int).astype(str)
picked = st.multiselect("Compare states", sorted(states["STATE"].unique()),
                        default=["California", "Pennsylvania"])
chart = (states[states["STATE"].isin(picked)]
         .pivot(index="YEAR", columns="STATE", values="COST_PER_CLAIM"))
st.subheader("Cost per claim by state")
st.line_chart(chart)
