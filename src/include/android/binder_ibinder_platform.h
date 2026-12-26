#pragma once
#include <android/binder_ibinder.h>

#ifdef __cplusplus
extern "C" {
#endif

#ifndef FLAG_CLEAR_BUF
#define FLAG_CLEAR_BUF 0x20
#endif

void AIBinder_markVintfStability(AIBinder* binder);

#ifdef __cplusplus
}
#endif
