#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <linux/android/binder.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <unistd.h>

#define HWBINDER_DEV "/dev/hwbinder"
#define MAP_SIZE (128 * 1024)
#define ALIGN4(x) (((x) + 3U) & ~3U)
#define ALIGN8(x) (((x) + 7U) & ~7U)

#define TX_GET_SERVICE  1   /* IServiceManager@1.0::get(fqName, name) */
#define TX_GET_CONFIG   1   /* IWeaver@1.0::getConfig() */
#define TX_READ         3   /* IWeaver@1.0::read(slotId, key) */

struct hidl_string_wire {
    uint64_t buffer;
    uint32_t size;
    uint8_t owns;
    uint8_t pad[3];
};

struct hidl_vec_wire {
    uint64_t buffer;
    uint32_t size;
    uint8_t owns;
    uint8_t pad[3];
};

struct weaver_config_wire {
    uint32_t slots;
    uint32_t key_size;
    uint32_t value_size;
};

struct weaver_read_resp_wire {
    uint32_t timeout;
    uint32_t pad;
    struct hidl_vec_wire value;
};

struct tx_buf {
    uint8_t data[2048];
    size_t data_len;
    binder_size_t offsets[16];
    size_t num_offsets;
    size_t buffers_size;
};

static void tx_init(struct tx_buf* t) {
    memset(t, 0, sizeof(*t));
}

static void tx_write_cstr(struct tx_buf* t, const char* s) {
    size_t n = strlen(s) + 1;
    size_t padded = ALIGN4(n);
    memset(t->data + t->data_len, 0, padded);
    memcpy(t->data + t->data_len, s, n);
    t->data_len += padded;
}

static void tx_write_u32(struct tx_buf* t, uint32_t v) {
    memcpy(t->data + t->data_len, &v, 4);
    t->data_len += 4;
}

static size_t tx_write_bbo(struct tx_buf* t, const void* ptr, size_t len,
                           int has_parent, binder_size_t parent, binder_size_t parent_offset) {
    size_t off = t->data_len;
    struct binder_buffer_object bbo;
    memset(&bbo, 0, sizeof(bbo));
    bbo.hdr.type = BINDER_TYPE_PTR;
    bbo.flags = has_parent ? BINDER_BUFFER_FLAG_HAS_PARENT : 0;
    bbo.buffer = (binder_uintptr_t)(uintptr_t)ptr;
    bbo.length = (binder_size_t)len;
    bbo.parent = parent;
    bbo.parent_offset = parent_offset;
    memcpy(t->data + off, &bbo, sizeof(bbo));
    t->data_len += sizeof(bbo);
    size_t idx = t->num_offsets++;
    t->offsets[idx] = (binder_size_t)off;
    t->buffers_size += ALIGN8(len);
    return idx;
}

static int hwbinder_free_buffer(int fd, binder_uintptr_t ptr) {
    struct {
        uint32_t cmd;
        binder_uintptr_t ptr;
    } __attribute__((packed)) free_cmd;
    free_cmd.cmd = BC_FREE_BUFFER;
    free_cmd.ptr = ptr;

    struct binder_write_read bwr;
    memset(&bwr, 0, sizeof(bwr));
    bwr.write_size = sizeof(free_cmd);
    bwr.write_buffer = (binder_uintptr_t)(uintptr_t)&free_cmd;
    return ioctl(fd, BINDER_WRITE_READ, &bwr);
}

static int hwbinder_tx_sg(int fd, uint32_t handle, uint32_t code,
                          const struct tx_buf* t,
                          struct binder_transaction_data* out_reply) {
    struct {
        uint32_t cmd;
        struct binder_transaction_data_sg tr_sg;
    } __attribute__((packed)) wr;
    memset(&wr, 0, sizeof(wr));
    wr.cmd = BC_TRANSACTION_SG;
    wr.tr_sg.transaction_data.target.handle = handle;
    wr.tr_sg.transaction_data.code = code;
    wr.tr_sg.transaction_data.flags = 0;
    wr.tr_sg.transaction_data.data_size = t->data_len;
    wr.tr_sg.transaction_data.offsets_size = t->num_offsets * sizeof(binder_size_t);
    wr.tr_sg.transaction_data.data.ptr.buffer = (binder_uintptr_t)(uintptr_t)t->data;
    wr.tr_sg.transaction_data.data.ptr.offsets = (binder_uintptr_t)(uintptr_t)t->offsets;
    wr.tr_sg.buffers_size = t->buffers_size;

    uint8_t rbuf[512];
    int sent = 0;
    for (;;) {
        struct binder_write_read bwr;
        memset(&bwr, 0, sizeof(bwr));
        if (!sent) {
            bwr.write_size = sizeof(wr);
            bwr.write_buffer = (binder_uintptr_t)(uintptr_t)&wr;
            sent = 1;
        }
        bwr.read_size = sizeof(rbuf);
        bwr.read_buffer = (binder_uintptr_t)(uintptr_t)rbuf;
        if (ioctl(fd, BINDER_WRITE_READ, &bwr) < 0) {
            perror("hwbinder BINDER_WRITE_READ");
            return -1;
        }
        size_t pos = 0;
        while (pos + 4 <= bwr.read_consumed) {
            uint32_t cmd;
            memcpy(&cmd, rbuf + pos, 4);
            pos += 4;
            switch (cmd) {
                case BR_NOOP:
                case BR_TRANSACTION_COMPLETE:
                    break;
                case BR_INCREFS:
                case BR_ACQUIRE:
                case BR_RELEASE:
                case BR_DECREFS:
                    pos += sizeof(struct binder_ptr_cookie);
                    break;
                case BR_FAILED_REPLY:
                    fprintf(stderr, "hwbinder: BR_FAILED_REPLY\n");
                    return -1;
                case BR_DEAD_REPLY:
                    fprintf(stderr, "hwbinder: BR_DEAD_REPLY\n");
                    return -1;
                case BR_REPLY:
                    memcpy(out_reply, rbuf + pos, sizeof(*out_reply));
                    return 0;
                case BR_ERROR: {
                    int32_t err = 0;
                    memcpy(&err, rbuf + pos, 4);
                    fprintf(stderr, "hwbinder: BR_ERROR %d\n", err);
                    return -1;
                }
                default:
                    /* Unknown command without reply payload; keep going */
                    break;
            }
        }
    }
}

static int hwbinder_get_service(int fd, const char* fqname, const char* instance,
                                uint32_t* out_handle) {
    struct tx_buf t;
    tx_init(&t);
    tx_write_cstr(&t, "android.hidl.manager@1.0::IServiceManager");

    struct hidl_string_wire hs_fq, hs_in;
    memset(&hs_fq, 0, sizeof(hs_fq));
    hs_fq.size = (uint32_t)strlen(fqname);
    hs_fq.owns = 1;
    size_t fq_idx = tx_write_bbo(&t, &hs_fq, sizeof(hs_fq), 0, 0, 0);
    tx_write_bbo(&t, fqname, strlen(fqname) + 1, 1, fq_idx, 0);

    memset(&hs_in, 0, sizeof(hs_in));
    hs_in.size = (uint32_t)strlen(instance);
    hs_in.owns = 1;
    size_t in_idx = tx_write_bbo(&t, &hs_in, sizeof(hs_in), 0, 0, 0);
    tx_write_bbo(&t, instance, strlen(instance) + 1, 1, in_idx, 0);

    struct binder_transaction_data reply;
    if (hwbinder_tx_sg(fd, 0, TX_GET_SERVICE, &t, &reply) != 0) {
        fprintf(stderr, "hwbinder_get_service: tx failed\n");
        return -1;
    }

    int rc = -1;
    const uint8_t* rd = (const uint8_t*)(uintptr_t)reply.data.ptr.buffer;
    if (reply.data_size >= 4 + sizeof(struct flat_binder_object)) {
        int32_t status = -1;
        memcpy(&status, rd, 4);
        struct flat_binder_object fbo;
        memcpy(&fbo, rd + 4, sizeof(fbo));
        if (status == 0 && (fbo.hdr.type == BINDER_TYPE_HANDLE || fbo.hdr.type == BINDER_TYPE_WEAK_HANDLE)) {
            *out_handle = fbo.handle;
            /* CRITICAL: acquire BEFORE BC_FREE_BUFFER, or kernel releases the handle! */
            struct {
                uint32_t inc_cmd;
                uint32_t inc_handle;
                uint32_t acq_cmd;
                uint32_t acq_handle;
            } __attribute__((packed)) refs = {
                BC_INCREFS, fbo.handle, BC_ACQUIRE, fbo.handle
            };
            struct binder_write_read ref_bwr;
            memset(&ref_bwr, 0, sizeof(ref_bwr));
            ref_bwr.write_size = sizeof(refs);
            ref_bwr.write_buffer = (binder_uintptr_t)(uintptr_t)&refs;
            ioctl(fd, BINDER_WRITE_READ, &ref_bwr);
            rc = 0;
        } else {
            fprintf(stderr, "hwbinder getService: status=%d type=0x%x data_size=%llu\n",
                    status, fbo.hdr.type, (unsigned long long)reply.data_size);
        }
    } else {
        fprintf(stderr, "hwbinder getService: short reply data_size=%llu\n",
                (unsigned long long)reply.data_size);
    }

    hwbinder_free_buffer(fd, reply.data.ptr.buffer);
    return rc;
}

static int hex_nibble(char c) {
    if (c >= '0' && c <= '9') return c - '0';
    if (c >= 'a' && c <= 'f') return c - 'a' + 10;
    if (c >= 'A' && c <= 'F') return c - 'A' + 10;
    return -1;
}

static int parse_hex(const char* s, uint8_t* out, size_t max_len, size_t* out_len) {
    size_t slen = strlen(s);
    if (slen % 2 != 0 || slen / 2 > max_len) return -1;
    for (size_t i = 0; i < slen / 2; i++) {
        int hi = hex_nibble(s[i * 2]);
        int lo = hex_nibble(s[i * 2 + 1]);
        if (hi < 0 || lo < 0) return -1;
        out[i] = (uint8_t)((hi << 4) | lo);
    }
    *out_len = slen / 2;
    return 0;
}

int main(int argc, char** argv) {
    if (argc < 2) {
        fprintf(stderr, "Usage: %s --get-config | <slot> <key_hex>\n", argv[0]);
        return 2;
    }

    int fd = open(HWBINDER_DEV, O_RDWR | O_CLOEXEC);
    if (fd < 0) {
        perror("open " HWBINDER_DEV);
        return 1;
    }

    struct binder_version ver;
    memset(&ver, 0, sizeof(ver));
    if (ioctl(fd, BINDER_VERSION, &ver) < 0) {
        perror("BINDER_VERSION");
        close(fd);
        return 1;
    }

    uint32_t max_threads = 0;
    ioctl(fd, BINDER_SET_MAX_THREADS, &max_threads);

    uint32_t enter_cmd = BC_ENTER_LOOPER;
    struct binder_write_read looper_bwr;
    memset(&looper_bwr, 0, sizeof(looper_bwr));
    looper_bwr.write_size = sizeof(enter_cmd);
    looper_bwr.write_buffer = (binder_uintptr_t)(uintptr_t)&enter_cmd;
    ioctl(fd, BINDER_WRITE_READ, &looper_bwr);

    void* map = mmap(NULL, MAP_SIZE, PROT_READ, MAP_PRIVATE, fd, 0);
    if (map == MAP_FAILED) {
        perror("mmap " HWBINDER_DEV);
        close(fd);
        return 1;
    }

    uint32_t weaver_handle = 0;
    if (hwbinder_get_service(fd, "android.hardware.weaver@1.0::IWeaver", "default", &weaver_handle) != 0) {
        fprintf(stderr, "weaver_hidl_read: IWeaver@1.0/default not found\n");
        munmap(map, MAP_SIZE);
        close(fd);
        return 1;
    }
    fprintf(stderr, "got IWeaver handle=%u\n", weaver_handle);

    if (strcmp(argv[1], "--get-config") == 0) {
        struct tx_buf t;
        tx_init(&t);
        tx_write_cstr(&t, "android.hardware.weaver@1.0::IWeaver");

        struct binder_transaction_data reply;
        if (hwbinder_tx_sg(fd, weaver_handle, TX_GET_CONFIG, &t, &reply) != 0) {
            fprintf(stderr, "getConfig: tx failed\n");
            munmap(map, MAP_SIZE);
            close(fd);
            return 1;
        }
        const uint8_t* rd = (const uint8_t*)(uintptr_t)reply.data.ptr.buffer;
        int32_t hidl_status = -1;
        uint32_t wstatus = 99;
        if (reply.data_size >= 8) {
            memcpy(&hidl_status, rd, 4);
            memcpy(&wstatus, rd + 4, 4);
        }
        if (hidl_status == 0 && wstatus == 0) {
            struct weaver_config_wire cfg;
            memset(&cfg, 0, sizeof(cfg));
            if (reply.offsets_size >= 8 && reply.data_size >= 8 + sizeof(struct binder_buffer_object)) {
                struct binder_buffer_object bbo;
                memcpy(&bbo, rd + 8, sizeof(bbo));
                if (bbo.buffer != 0 && bbo.length >= sizeof(cfg)) {
                    memcpy(&cfg, (const void*)(uintptr_t)bbo.buffer, sizeof(cfg));
                }
            } else if (reply.data_size >= 8 + sizeof(cfg)) {
                memcpy(&cfg, rd + 8, sizeof(cfg));
            }
            printf("status=%u slots=%u keySize=%u valueSize=%u\n",
                   wstatus, cfg.slots, cfg.key_size, cfg.value_size);
        } else {
            fprintf(stderr, "getConfig failed: hidl_status=%d wstatus=%u data_size=%llu\n",
                    hidl_status, wstatus, (unsigned long long)reply.data_size);
            hwbinder_free_buffer(fd, reply.data.ptr.buffer);
            munmap(map, MAP_SIZE);
            close(fd);
            return 1;
        }
        hwbinder_free_buffer(fd, reply.data.ptr.buffer);
        munmap(map, MAP_SIZE);
        close(fd);
        return 0;
    }

    if (argc < 3) {
        fprintf(stderr, "Usage: %s --get-config | <slot> <key_hex>\n", argv[0]);
        munmap(map, MAP_SIZE);
        close(fd);
        return 2;
    }

    uint32_t slot = (uint32_t)strtoul(argv[1], NULL, 10);
    uint8_t key[256];
    size_t key_len = 0;
    if (parse_hex(argv[2], key, sizeof(key), &key_len) != 0) {
        fprintf(stderr, "weaver_hidl_read: invalid key_hex\n");
        munmap(map, MAP_SIZE);
        close(fd);
        return 2;
    }

    struct tx_buf t;
    tx_init(&t);
    tx_write_cstr(&t, "android.hardware.weaver@1.0::IWeaver");
    tx_write_u32(&t, slot);

    struct hidl_vec_wire hv;
    memset(&hv, 0, sizeof(hv));
    hv.size = (uint32_t)key_len;
    hv.owns = 1;
    size_t hv_idx = tx_write_bbo(&t, &hv, sizeof(hv), 0, 0, 0);
    if (key_len > 0) {
        tx_write_bbo(&t, key, key_len, 1, hv_idx, 0);
    }

    struct binder_transaction_data reply;
    if (hwbinder_tx_sg(fd, weaver_handle, TX_READ, &t, &reply) != 0) {
        munmap(map, MAP_SIZE);
        close(fd);
        return 1;
    }

    int rc = 1;
    const uint8_t* rd = (const uint8_t*)(uintptr_t)reply.data.ptr.buffer;
    if (reply.data_size < 8) {
        fprintf(stderr, "read failed: short reply data_size=%llu\n",
                (unsigned long long)reply.data_size);
    } else {
        int32_t hidl_status = -1;
        uint32_t rstatus = 99;
        memcpy(&hidl_status, rd, 4);
        memcpy(&rstatus, rd + 4, 4);
        if (hidl_status == 0 && reply.data_size >= 8 + sizeof(struct binder_buffer_object)) {
            struct binder_buffer_object resp_bbo;
            memcpy(&resp_bbo, rd + 8, sizeof(resp_bbo));
            const struct weaver_read_resp_wire* resp =
                (const struct weaver_read_resp_wire*)(uintptr_t)resp_bbo.buffer;
            if (rstatus == 0 && resp != NULL && resp->value.size > 0 && resp->value.buffer != 0) {
                const uint8_t* val = (const uint8_t*)(uintptr_t)resp->value.buffer;
                for (uint32_t i = 0; i < resp->value.size; i++) {
                    printf("%02x", val[i]);
                }
                printf("\n");
                rc = 0;
            } else {
                fprintf(stderr, "weaver read: hidl_status=%d rstatus=%u timeout=%u val_size=%u\n",
                        hidl_status, rstatus, resp ? resp->timeout : 0, resp ? resp->value.size : 0);
            }
        } else if (hidl_status == 0 && rstatus == 0 &&
                   reply.data_size >= 8 + sizeof(struct weaver_read_resp_wire)) {
            const struct weaver_read_resp_wire* resp =
                (const struct weaver_read_resp_wire*)(rd + 8);
            if (resp->value.size > 0 && resp->value.buffer != 0) {
                const uint8_t* val = (const uint8_t*)(uintptr_t)resp->value.buffer;
                for (uint32_t i = 0; i < resp->value.size; i++) {
                    printf("%02x", val[i]);
                }
                printf("\n");
                rc = 0;
            }
        } else {
            fprintf(stderr, "weaver read: hidl_status=%d rstatus=%u data_size=%llu\n",
                    hidl_status, rstatus, (unsigned long long)reply.data_size);
        }
    }

    hwbinder_free_buffer(fd, reply.data.ptr.buffer);
    munmap(map, MAP_SIZE);
    close(fd);
    return rc;
}
