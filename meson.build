project('nova', 'c', version: '7.1.0', license: 'GPL-3.0-only',
        default_options: ['c_std=gnu99'], meson_version: '>=0.61')

# Arch Linux frontend only. Never install a second libalpm or makepkg.
alpm = dependency('libalpm', version: ['>=16', '<17'])
archive = dependency('libarchive')
subdir('src/common')
subdir('src/nova')
executable('nova', nova_sources, libcommon_sources,
  include_directories: include_directories('src/common'),
  dependencies: [alpm, archive, dependency('libcurl'), dependency('json-c')],
  c_args: ['-include', 'nova-config.h'],
  install: true)
install_data('AUTHORS', 'LICENSE', 'COPYING', 'TRANSLATORS',
  install_dir: get_option('datadir') / 'licenses/nova-lungo')
