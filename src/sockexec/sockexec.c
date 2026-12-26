#include <errno.h>
#include <grp.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/un.h>
#include <unistd.h>

#define MAX_SOCKETS 16
#define MAX_EXTRA_GIDS 16

static void usage(const char* prog) {
    fprintf(stderr,
            "Usage: %s [-u uid] [-g gid] [-G extra_gid] "
            "[-s name:octal_mode:uid:gid] ... -- <prog> [args...]\n",
            prog);
}

static int create_android_socket(const char* spec) {
    char buf[256];
    strncpy(buf, spec, sizeof(buf) - 1);
    buf[sizeof(buf) - 1] = '\0';

    char* name = strtok(buf, ":");
    char* mode_s = strtok(NULL, ":");
    char* uid_s = strtok(NULL, ":");
    char* gid_s = strtok(NULL, ":");
    if (!name || !mode_s || !uid_s || !gid_s) {
        fprintf(stderr, "sockexec: invalid socket spec: %s\n", spec);
        return -1;
    }

    mode_t mode = (mode_t)strtoul(mode_s, NULL, 8);
    uid_t uid = (uid_t)strtoul(uid_s, NULL, 10);
    gid_t gid = (gid_t)strtoul(gid_s, NULL, 10);

    if (mkdir("/dev/socket", 0755) != 0 && errno != EEXIST) {
        perror("sockexec: mkdir /dev/socket");
        return -1;
    }

    int fd = socket(AF_UNIX, SOCK_STREAM, 0);
    if (fd < 0) {
        perror("sockexec: socket");
        return -1;
    }

    struct sockaddr_un addr;
    memset(&addr, 0, sizeof(addr));
    addr.sun_family = AF_UNIX;
    int n = snprintf(addr.sun_path, sizeof(addr.sun_path), "/dev/socket/%s", name);
    if (n < 0 || (size_t)n >= sizeof(addr.sun_path)) {
        fprintf(stderr, "sockexec: socket name too long: %s\n", name);
        close(fd);
        return -1;
    }

    unlink(addr.sun_path);
    if (bind(fd, (struct sockaddr*)&addr, sizeof(addr)) != 0) {
        fprintf(stderr, "sockexec: bind %s: %s\n", addr.sun_path, strerror(errno));
        close(fd);
        return -1;
    }
    if (chmod(addr.sun_path, mode) != 0) {
        fprintf(stderr, "sockexec: chmod %s: %s\n", addr.sun_path, strerror(errno));
        close(fd);
        return -1;
    }
    if (chown(addr.sun_path, uid, gid) != 0) {
        fprintf(stderr, "sockexec: chown %s: %s\n", addr.sun_path, strerror(errno));
        close(fd);
        return -1;
    }
    if (listen(fd, 16) != 0) {
        fprintf(stderr, "sockexec: listen %s: %s\n", addr.sun_path, strerror(errno));
        close(fd);
        return -1;
    }

    char env_name[128];
    char env_val[32];
    snprintf(env_name, sizeof(env_name), "ANDROID_SOCKET_%s", name);
    snprintf(env_val, sizeof(env_val), "%d", fd);
    if (setenv(env_name, env_val, 1) != 0) {
        perror("sockexec: setenv");
        close(fd);
        return -1;
    }
    return fd;
}

int main(int argc, char** argv) {
    int has_uid = 0, has_gid = 0;
    uid_t uid = 0;
    gid_t gid = 0;
    gid_t extra_gids[MAX_EXTRA_GIDS];
    size_t num_extra_gids = 0;
    const char* sockets[MAX_SOCKETS];
    size_t num_sockets = 0;

    int i = 1;
    while (i < argc) {
        if (strcmp(argv[i], "--") == 0) {
            i++;
            break;
        } else if (strcmp(argv[i], "-u") == 0 && i + 1 < argc) {
            uid = (uid_t)strtoul(argv[++i], NULL, 10);
            has_uid = 1;
        } else if (strcmp(argv[i], "-g") == 0 && i + 1 < argc) {
            gid = (gid_t)strtoul(argv[++i], NULL, 10);
            has_gid = 1;
        } else if (strcmp(argv[i], "-G") == 0 && i + 1 < argc) {
            if (num_extra_gids >= MAX_EXTRA_GIDS) {
                fprintf(stderr, "sockexec: too many -G flags\n");
                return 1;
            }
            extra_gids[num_extra_gids++] = (gid_t)strtoul(argv[++i], NULL, 10);
        } else if (strcmp(argv[i], "-s") == 0 && i + 1 < argc) {
            if (num_sockets >= MAX_SOCKETS) {
                fprintf(stderr, "sockexec: too many -s flags\n");
                return 1;
            }
            sockets[num_sockets++] = argv[++i];
        } else {
            usage(argv[0]);
            return 1;
        }
        i++;
    }

    if (i >= argc) {
        usage(argv[0]);
        return 1;
    }

    for (size_t s = 0; s < num_sockets; s++) {
        if (create_android_socket(sockets[s]) < 0) {
            return 1;
        }
    }

    if (num_extra_gids > 0) {
        if (setgroups(num_extra_gids, extra_gids) != 0) {
            perror("sockexec: setgroups");
            return 1;
        }
    }
    if (has_gid && setgid(gid) != 0) {
        perror("sockexec: setgid");
        return 1;
    }
    if (has_uid && setuid(uid) != 0) {
        perror("sockexec: setuid");
        return 1;
    }

    execv(argv[i], &argv[i]);
    fprintf(stderr, "sockexec: execv %s: %s\n", argv[i], strerror(errno));
    return 127;
}
