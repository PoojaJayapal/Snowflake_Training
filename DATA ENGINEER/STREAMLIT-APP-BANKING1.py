# Objective

# Build a simple Streamlit application inside Snowflake that lets users search banking transactions by Customer ID.
# ----------------
# Business Scenario

# The Banking Operations team wants a simple application where they can enter a Customer ID and instantly view that customer's transactions.
# ---------------
# Create a Streamlit App

# In Snowsight:

# Go to Projects (or Streamlit, depending on your UI).
# Click + Streamlit App.

# Name it:
# Banking Dashboard
import streamlit as st
from snowflake.snowpark.context import get_active_session

session = get_active_session()

st.title("🏦 Banking Transaction Search")

customer_id = st.number_input(
    "Enter Customer ID",
    min_value=1,
    step=1
)

if st.button("Search"):

    query = f"""
    SELECT
        TRANSACTION_ID,
        CUSTOMER_ID,
        MERCHANT_NAME,
        TRANSACTION_AMOUNT,
        CITY,
        STATUS
    FROM BANKING_RT.CURATED.CC_TRANSACTIONS
    WHERE CUSTOMER_ID = {customer_id}
    """

    df = session.sql(query).to_pandas()

    st.dataframe(df)
