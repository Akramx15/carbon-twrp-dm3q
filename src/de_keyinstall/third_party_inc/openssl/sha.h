#pragma once
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define SHA512_DIGEST_LENGTH 64
#define SHA512_CBLOCK 128

typedef struct sha512_state_st {
    uint64_t h[8];
    uint64_t Nl, Nh;
    union {
        uint64_t d[16];
        uint8_t p[SHA512_CBLOCK];
    } u;
    unsigned num, md_len;
} SHA512_CTX;

int SHA512_Init(SHA512_CTX* sha);
int SHA512_Update(SHA512_CTX* sha, const void* data, size_t len);
int SHA512_Final(uint8_t out[SHA512_DIGEST_LENGTH], SHA512_CTX* sha);

#ifdef __cplusplus
}
#endif
