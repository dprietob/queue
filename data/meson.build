desktop_file = i18n.merge_file(
  input: 'io.github.dprietob.queue.desktop.in',
  output: 'io.github.dprietob.queue.desktop',
  type: 'desktop',
  po_dir: '../po',
  install: true,
  install_dir: get_option('datadir') / 'applications',
)

desktop_file_validate = find_program('desktop-file-validate', required: false)
if desktop_file_validate.found()
  test('validate-desktop', desktop_file_validate,
    args: [desktop_file.full_path()],
    depends: desktop_file,
  )
endif

metainfo_localized = i18n.merge_file(
  input: 'io.github.dprietob.queue.metainfo.xml.in',
  output: 'io.github.dprietob.queue.metainfo.xml.localized',
  po_dir: '../po',
)

# msgfmt keeps the translatable attributes in the merged XML, but AppStream
# only allows xml:lang on description markup. Strip them before installing.
metainfo_file = custom_target(
  'metainfo',
  input: metainfo_localized,
  output: 'io.github.dprietob.queue.metainfo.xml',
  command: [
    find_program('python3'),
    files('strip-translatable.py'),
    '@INPUT@',
    '@OUTPUT@',
  ],
  install: true,
  install_dir: get_option('datadir') / 'metainfo',
)

appstreamcli = find_program('appstreamcli', required: false)
if appstreamcli.found()
  test('validate-metainfo', appstreamcli,
    args: ['validate', '--no-net', '--explain', metainfo_file.full_path()],
    depends: metainfo_file,
  )
endif

foreach size : ['64', '128', '256', '512']
  install_data(
    'icons/hicolor' / size + 'x' + size / 'apps/io.github.dprietob.queue.png',
    install_dir: get_option('datadir') / 'icons/hicolor' / size + 'x' + size / 'apps',
  )
endforeach

install_data(
  'icons/hicolor/scalable/apps/io.github.dprietob.queue.svg',
  install_dir: get_option('datadir') / 'icons/hicolor/scalable/apps',
)

install_data(
  'io.github.dprietob.queue.gschema.xml',
  install_dir: get_option('datadir') / 'glib-2.0' / 'schemas',
)

# Compile the schema into the build tree so the app runs uninstalled, and
# recompile the installed schemas after `ninja install`.
gnome.compile_schemas(
  build_by_default: true,
  depend_files: files('io.github.dprietob.queue.gschema.xml'),
)
gnome.post_install(glib_compile_schemas: true)