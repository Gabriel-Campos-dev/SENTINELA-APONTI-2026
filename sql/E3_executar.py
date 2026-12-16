# Executa E3_consultas_integracao.sql no DuckDB (pip install duckdb).
import duckdb
con = duckdb.connect()
sql = open('E3_consultas_integracao.sql', encoding='utf-8').read()
for stmt in [s.strip() for s in sql.split(';\n')]:
    if stmt:
        con.execute(stmt)
print('ok')
