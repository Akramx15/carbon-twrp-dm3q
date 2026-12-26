#pragma once
#include <stddef.h>
#include <stdint.h>
#include <openssl/evp.h>

#ifdef __cplusplus
extern "C" {
#endif

uint8_t* HMAC(const EVP_MD* evp_md, const void* key, size_t key_len,
              const uint8_t* data, size_t data_len,
              uint8_t* out, unsigned int* out_len);

#ifdef __cplusplus
}
#endif
