from dbfread import DBF
import psycopg2
import os

# -----------------------------
# HARD-CODED SETTINGS FOR TEST
# -----------------------------
DBF_FOLDER = "/home/yourname/dbf_test"   # change this
PG_HOST = "localhost"
PG_PORT = 5432
PG_USER = "postgres"
PG_PASS = "secret"
PG_DB   = "dbf_test_db"
# -----------------------------


def map_dbf_to_pg(field):
    t = field.type
    length = field.length
    dec = field.decimal_count

    if t == "C":
        return f"varchar({length})"
    if t == "N":
        if dec == 0:
            return "integer"
        return f"numeric({length}, {dec})"
    if t == "F":
        return "double precision"
    if t == "D":
        return "date"
    if t == "L":
        return "boolean"
    if t == "M":
        return "text"
    return "text"


def create_table_from_dbf(cur, dbf_path):
    table_name = os.path.splitext(os.path.basename(dbf_path))[0].lower()
    print(f"\nProcessing: {table_name}")

    table = DBF(dbf_path, load=False)

    columns = []
    for field in table.fields:
        pg_type = map_dbf_to_pg(field)
        columns.append(f'"{field.name.lower()}" {pg_type}')

    create_sql = f"""
    CREATE TABLE IF NOT EXISTS "{table_name}" (
        {", ".join(columns)}
    );
    """

    print(create_sql)
    cur.execute(create_sql)


def main():
    conn = psycopg2.connect(
        host=PG_HOST,
        port=PG_PORT,
        user=PG_USER,
        password=PG_PASS,
        dbname=PG_DB,
    )
    conn.autocommit = True
    cur = conn.cursor()

    for f in os.listdir(DBF_FOLDER):
        if f.lower().endswith(".dbf"):
            full_path = os.path.join(DBF_FOLDER, f)
            create_table_from_dbf(cur, full_path)

    cur.close()
    conn.close()
    print("\nAll tables created.")


if __name__ == "__main__":
    main()
