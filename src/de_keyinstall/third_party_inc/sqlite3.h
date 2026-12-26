#pragma once

#ifdef __cplusplus
extern "C" {
#endif

typedef struct sqlite3 sqlite3;
typedef struct sqlite3_stmt sqlite3_stmt;
typedef void (*sqlite3_destructor_type)(void*);

#define SQLITE_OK  0
#define SQLITE_ROW 100

#define SQLITE_OPEN_READONLY 0x00000001
#define SQLITE_OPEN_URI      0x00000040

#define SQLITE_TRANSIENT ((sqlite3_destructor_type)-1)

int sqlite3_open_v2(const char* filename, sqlite3** ppDb, int flags, const char* zVfs);
int sqlite3_close(sqlite3* db);
int sqlite3_prepare_v2(sqlite3* db, const char* zSql, int nByte,
                       sqlite3_stmt** ppStmt, const char** pzTail);
int sqlite3_bind_text(sqlite3_stmt* stmt, int idx, const char* val, int n,
                      sqlite3_destructor_type dtor);
int sqlite3_step(sqlite3_stmt* stmt);
const unsigned char* sqlite3_column_text(sqlite3_stmt* stmt, int iCol);
const void* sqlite3_column_blob(sqlite3_stmt* stmt, int iCol);
int sqlite3_column_bytes(sqlite3_stmt* stmt, int iCol);
int sqlite3_finalize(sqlite3_stmt* pStmt);

#ifdef __cplusplus
}
#endif
