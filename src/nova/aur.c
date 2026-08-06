#define _GNU_SOURCE

#include <ctype.h>
#include <errno.h>
#include <glob.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>

static int is_valid_aur_pkgname(const char *pkgname)
{
    if (!pkgname || *pkgname == '\0') {
        return 0;
    }

    for (const char *p = pkgname; *p; ++p) {
        if (!(isalnum((unsigned char)*p) || *p == '_' || *p == '+' ||
              *p == '-' || *p == '.')) {
            return 0;
        }
    }

    return 1;
}

static int run_shell_command(const char *cmd)
{
    int status = system(cmd);
    if (status == -1) {
        return -1;
    }

    if (WIFEXITED(status)) {
        return WEXITSTATUS(status);
    }

    return -1;
}

static int find_built_pkgfile(const char *pkgname, char *pkgfile, size_t size)
{
    char pattern[PATH_MAX];
    glob_t gl;

    if (snprintf(pattern, sizeof(pattern), "/tmp/%s/*.pkg.tar.*", pkgname) >= (int)sizeof(pattern)) {
        return -1;
    }

    if (glob(pattern, 0, NULL, &gl) != 0 || gl.gl_pathc == 0) {
        globfree(&gl);
        return -1;
    }

    if (strlen(gl.gl_pathv[0]) >= size) {
        globfree(&gl);
        return -1;
    }

    strcpy(pkgfile, gl.gl_pathv[0]);
    globfree(&gl);
    return 0;
}

static void cleanup_tmp_path(const char *pkgname)
{
    char cmd[PATH_MAX];
    if (snprintf(cmd, sizeof(cmd), "rm -rf /tmp/%s /tmp/%s.tar.gz", pkgname, pkgname) < (int)sizeof(cmd)) {
        run_shell_command(cmd);
    }
}

int check_and_build_aur(const char *pkgname)
{
    char cmd[PATH_MAX];
    char pkgfile[PATH_MAX];
    const char *user = getenv("SUDO_USER");

    if (!user) {
        user = getenv("USER");
    }

    if (!user) {
        user = "nobody";
    }

    if (!is_valid_aur_pkgname(pkgname)) {
        fprintf(stderr, "error: invalid AUR package name: %s\n", pkgname);
        return 1;
    }

    snprintf(cmd, sizeof(cmd),
             "curl -sL --fail \"https://aur.archlinux.org/rpc/?v=5&type=info&arg[]=%s\" "
             "| grep -q '\"resultcount\"[[:space:]]*:[[:space:]]*1'",
             pkgname);

    if (run_shell_command(cmd) != 0) {
        return 1;
    }

    printf("\033[1;33m:: Package found in AUR. Building...\033[0m\n");
    cleanup_tmp_path(pkgname);

    snprintf(cmd, sizeof(cmd),
             "cd /tmp && curl -sL --fail -O "
             "https://aur.archlinux.org/cgit/aur.git/snapshot/%s.tar.gz",
             pkgname);
    if (run_shell_command(cmd) != 0) {
        fprintf(stderr, "error: Failed to download AUR package\n");
        cleanup_tmp_path(pkgname);
        return 1;
    }

    snprintf(cmd, sizeof(cmd), "cd /tmp && tar -xf %s.tar.gz", pkgname);
    if (run_shell_command(cmd) != 0) {
        fprintf(stderr, "error: Failed to extract package\n");
        cleanup_tmp_path(pkgname);
        return 1;
    }

    snprintf(cmd, sizeof(cmd), "chown -R %s:%s /tmp/%s", user, user, pkgname);
    run_shell_command(cmd);

    if (strcmp(user, "root") != 0) {
        snprintf(cmd, sizeof(cmd),
                 "su - %s -c 'cd /tmp/%s && makepkg -s --noconfirm'",
                 user, pkgname);
    } else {
        snprintf(cmd, sizeof(cmd), "cd /tmp/%s && makepkg -s --noconfirm", pkgname);
    }

    if (run_shell_command(cmd) != 0) {
        fprintf(stderr, "error: Failed to build package\n");
        cleanup_tmp_path(pkgname);
        return 1;
    }

    if (find_built_pkgfile(pkgname, pkgfile, sizeof(pkgfile)) != 0) {
        fprintf(stderr, "error: Built package not found\n");
        cleanup_tmp_path(pkgname);
        return 1;
    }

    printf("\033[1;34m:: Installing package with nova...\033[0m\n");
    snprintf(cmd, sizeof(cmd), "nova -U --noconfirm '%s'", pkgfile);
    int result = run_shell_command(cmd);

    cleanup_tmp_path(pkgname);
    return result;
}
