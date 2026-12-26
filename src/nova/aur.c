/* SPDX-License-Identifier: GPL-3.0-only */
/* Nova's AUR client. Only makepkg evaluates recipes, always as a regular user. */
#include <curl/curl.h>
#include <json-c/json.h>
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <grp.h>
#include <limits.h>
#include <pwd.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>
#include "nova.h"
#include "conf.h"

#define AUR "https://aur.archlinux.org"

static int valid_name(const char *name)
{
	return name && *name && name[0] != '.' && name[0] != '-' && strlen(name) <= 255
		&& name[strspn(name, "abcdefghijklmnopqrstuvwxyz0123456789_+.-")] == '\0';
}

int aur_is_target(const char *name)
{
	if(strncmp(name, "aur/", 4) == 0) {
		return valid_name(name + 4);
	}
	if(!valid_name(name)) {
		return 0;
	}
	alpm_list_t *dbs = alpm_get_syncdbs(config->handle);
	for(alpm_list_t *i = dbs; i; i = i->next) {
		if(alpm_db_get_pkg(i->data, name)) {
			return 0;
		}
	}
	/* Keep virtual packages and groups under libalpm's normal resolution. */
	for(alpm_list_t *i = dbs; i; i = i->next) {
		if(alpm_db_get_group(i->data, name)
				|| alpm_find_satisfier(alpm_db_get_pkgcache(i->data), name)) {
			return 0;
		}
	}
	return 1;
}

struct response {
	char *data;
	size_t size, capacity;
};

static size_t receive(char *data, size_t size, size_t n, void *ctx)
{
	struct response *r = ctx;
	size_t len = size * n;
	if(len > 8 * 1024 * 1024 - r->size) {
		return 0;
	}
	if(r->size + len + 1 > r->capacity) {
		r->capacity = 2 * (r->size + len + 1);
		char *tmp = realloc(r->data, r->capacity);
		if(!tmp) {
			return 0;
		}
		r->data = tmp;
	}
	memcpy(r->data + r->size, data, len);
	r->size += len;
	r->data[r->size] = '\0';
	return len;
}

static json_object *request(const char *name, int search)
{
	CURL *curl = curl_easy_init();
	struct response r = {0};
	char url[1024];
	if(!curl) {
		return NULL;
	}
	char *escaped = curl_easy_escape(curl, name, 0);
	if(!escaped) {
		curl_easy_cleanup(curl);
		return NULL;
	}
	snprintf(url, sizeof(url), AUR "/rpc/v5/%s/%s", search ? "search" : "info", escaped);
	curl_free(escaped);
	curl_easy_setopt(curl, CURLOPT_URL, url);
	curl_easy_setopt(curl, CURLOPT_USERAGENT, "Nova/" PACKAGE_VERSION);
	curl_easy_setopt(curl, CURLOPT_FAILONERROR, 1L);
	curl_easy_setopt(curl, CURLOPT_TIMEOUT, search ? 6L : 20L);
	curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, receive);
	curl_easy_setopt(curl, CURLOPT_WRITEDATA, &r);
	CURLcode code = curl_easy_perform(curl);
	curl_easy_cleanup(curl);
	json_object *root = code == CURLE_OK && r.data ? json_tokener_parse(r.data) : NULL;
	free(r.data);
	const char *type = root ? json_object_get_string(json_object_object_get(root, "type")) : NULL;
	if(!type || strcmp(type, search ? "search" : "multiinfo")
			|| !json_object_is_type(json_object_object_get(root, "results"), json_type_array)) {
		fprintf(stderr, "Nova: AUR request failed: %s\n",
				code == CURLE_OK ? "invalid response" : curl_easy_strerror(code));
		json_object_put(root);
		return NULL;
	}
	return root;
}

static int child_status(pid_t pid)
{
	int status;
	if(pid < 0) {
		perror("fork");
		return 1;
	}
	while(waitpid(pid, &status, 0) < 0) {
		if(errno != EINTR) {
			return 1;
		}
	}
	return !WIFEXITED(status) || WEXITSTATUS(status) != 0;
}

static int run(char **args)
{
	fflush(NULL);
	pid_t pid = fork();
	if(pid == 0) {
		execv(args[0], args);
		perror(args[0]);
		_exit(1);
	}
	return child_status(pid);
}

static int become_builder(void)
{
	if(geteuid() != 0) {
		return 0;
	}
	const char *uid = getenv("SUDO_UID");
	char *end;
	unsigned long id = uid ? strtoul(uid, &end, 10) : 0;
	struct passwd *user = id && id < UINT_MAX && !*end ? getpwuid(id) : NULL;
	if(!user || initgroups(user->pw_name, user->pw_gid) || setgid(user->pw_gid)
			|| setuid(user->pw_uid) || clearenv() || setenv("HOME", user->pw_dir, 1)
			|| setenv("USER", user->pw_name, 1) || setenv("PATH", "/usr/bin", 1)) {
		fprintf(stderr, "Nova: AUR builds require a regular user. Run nova without root.\n");
		return 1;
	}
	return 0;
}

static int review(void)
{
	int fd = open("PKGBUILD", O_RDONLY | O_NOFOLLOW | O_NONBLOCK);
	struct stat st;
	if(fd < 0 || fstat(fd, &st) || !S_ISREG(st.st_mode)) {
		if(fd >= 0) {
			close(fd);
		}
		fprintf(stderr, "Nova: missing or unsafe PKGBUILD\n");
		return 1;
	}
	FILE *fp = fdopen(fd, "r");
	if(!fp) {
		close(fd);
		return 1;
	}
	int c;
	while((c = fgetc(fp)) != EOF) {
		if(c == '\n' || c == '\t' || (c >= 32 && c < 127)) {
			putchar(c);
		} else {
			printf("\\x%02x", c);
		}
	}
	int failed = ferror(fp);
	fclose(fp);
	if(failed) {
		return 1;
	}
	printf("\nAUR recipes run arbitrary code as your user. Review all files.\n"
			"Build with makepkg and resolve repository dependencies? [y/N] ");
	fflush(stdout);
	char answer[16];
	return !fgets(answer, sizeof(answer), stdin) || strcasecmp(answer, "y\n") != 0;
}

static int build(const char *name, const char *base, int install)
{
	char dir[] = "/tmp/nova-XXXXXX", url[320], path[PATH_MAX];
	char *nova = realpath("/proc/self/exe", NULL);
	if(!nova || become_builder()) {
		return 1;
	}
	if(!mkdtemp(dir) || chdir(dir) || setenv("PKGDEST", dir, 1)
			|| setenv("PACMAN", nova, 1) || setenv("GIT_TERMINAL_PROMPT", "0", 1)) {
		perror("Nova: preparing AUR build");
		return 1;
	}
	printf("Review directory: %s/recipe\n", dir);
	snprintf(url, sizeof(url), AUR "/%s.git", base);
	if(run((char *[]){"/usr/bin/git", "clone", "--depth=1", "--", url, "recipe", NULL})
			|| chdir("recipe") || review()) {
		fprintf(stderr, "Nova: AUR build cancelled or recipe unavailable\n");
		return 1;
	}
	if(run((char *[]){"/usr/bin/makepkg", "--syncdeps", "--clean", NULL})) {
		return 1;
	}
	DIR *out = opendir(dir);
	if(!out) {
		return 1;
	}
	struct dirent *entry;
	while((entry = readdir(out))) {
		alpm_pkg_t *pkg = NULL;
		struct stat st;
		snprintf(path, sizeof(path), "%s/%s", dir, entry->d_name);
		if(!strstr(entry->d_name, ".pkg.tar") || lstat(path, &st) || !S_ISREG(st.st_mode)
				|| alpm_pkg_load(config->handle, path, 0, 0, &pkg)) {
			continue;
		}
		int matches = strcmp(name, alpm_pkg_get_name(pkg)) == 0;
		alpm_pkg_free(pkg);
		if(matches) {
			closedir(out);
			printf("Built: %s\n", path);
			return install ? run((char *[]){"/usr/bin/sudo", "--", nova, "-U", path,
					config->flags & ALPM_TRANS_FLAG_NEEDED ? "--needed" : NULL, NULL}) : 0;
		}
	}
	closedir(out);
	fprintf(stderr, "Nova: no archive for %s in %s\n", name, dir);
	return 1;
}

/* Do not pass terminal control sequences from remote package metadata through. */
static const char *field(json_object *pkg, const char *key)
{
	const char *text = json_object_get_string(json_object_object_get(pkg, key));
	if(text) {
		for(const unsigned char *p = (const unsigned char *)text; *p; p++) {
			if(*p < 32 || *p == 127) {
				return NULL;
			}
		}
	}
	return text;
}

int aur_query(const char *name, const char *action)
{
	int search = strcmp(action, "search") == 0, ret = 1;
	if(strncmp(name, "aur/", 4) == 0) {
		name += 4;
	}
	if(!valid_name(name) || (search && strlen(name) < 2)) {
		if(!search) {
			fprintf(stderr, "Nova: invalid AUR name\n");
		}
		return 1;
	}
	json_object *root = request(name, search);
	if(!root) {
		return 1;
	}
	json_object *results = json_object_object_get(root, "results");
	for(size_t i = 0; i < json_object_array_length(results); i++) {
		json_object *pkg = json_object_array_get_idx(results, i);
		const char *pkgname = field(pkg, "Name");
		const char *base = field(pkg, "PackageBase");
		const char *version = field(pkg, "Version");
		const char *desc = field(pkg, "Description");
		if(!valid_name(pkgname) || !valid_name(base) || !version || (!search && strcmp(name, pkgname))) {
			continue;
		}
		if(!desc) {
			desc = "";
		}
		if(search && config->quiet) {
			puts(pkgname);
		} else if(config->style == STYLE_APT) {
			printf("%s/aur %s\n    %s\n", pkgname, version, desc);
		} else if(config->style == STYLE_DNF) {
			printf("%s : %s (%s, aur)\n", pkgname, desc, version);
		} else {
			printf("aur/%s %s\n    %s\n", pkgname, version, desc);
		}
		ret = 0;
		if(!search && strcmp(action, "info") != 0) {
			if(config->flags & ALPM_TRANS_FLAG_NEEDED) {
				alpm_pkg_t *local = alpm_db_get_pkg(alpm_get_localdb(config->handle), name);
				if(local && alpm_pkg_vercmp(alpm_pkg_get_version(local), version) == 0) {
					printf("Nova: %s is already up to date\n", name);
					break;
				}
			}
			fflush(NULL);
			pid_t pid = fork();
			if(pid == 0) {
				int result = build(name, base, strcmp(action, "install") == 0);
				fflush(NULL);
				_exit(result);
			}
			ret = child_status(pid);
			break;
		}
	}
	if(!search && !json_object_array_length(results)) {
		fprintf(stderr, "Nova: package not found in AUR: %s\n", name);
	}
	json_object_put(root);
	return ret;
}
