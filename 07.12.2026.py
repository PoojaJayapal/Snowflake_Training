
 
# # Step 1: Connection parameters
# connection_parameters = {
#     "account": "nsuwfiq-hh10321",
#     "user": "Pooja",
#     "password": "Uq8EAC88wJTmzf9",
#     "role": "ACCOUNTADMIN",
#     "warehouse": "COMPUTE_WH",
#     "database": "SNOWFLAKE_SAMPLE_DATA",
#     "schema": "TPCH_SF1"
# }
 
# # Step 2: Create Snowpark session
# session = Session.builder.configs(
#     connection_parameters
# ).create()
 
# print("Connected to Snowflake successfully!")
from snowflake.snowpark.context import get_active_session

# Get session (you're already connected!)
session = get_active_session()

print("Connected to Snowflake successfully!") 
# Step 3: Execute SQL query
df = session.sql("""
    SELECT
        C_CUSTKEY,
        C_NAME,
        C_ACCTBAL,
        C_NATIONKEY
    FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1.CUSTOMER
    LIMIT 10
""")
 
# Step 4: Display results
df.show()
 
# Step 5: Convert to Pandas DataFrame
pandas_df = df.to_pandas()
 
print("\nPandas DataFrame:")
print(pandas_df)
 
# Step 6: Close session
session.close()
