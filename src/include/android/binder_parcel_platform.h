#pragma once
#include <android/binder_parcel.h>

#ifdef __cplusplus
extern "C" {
#endif

void AParcel_markSensitive(const AParcel* parcel);

#ifdef __cplusplus
}
#endif
