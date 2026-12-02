project('muslim-assistant-pro', 'vala', 'c',
  version: '1.0.0',
  license: 'MIT',
  default_options: ['warning_level=2'])

# GTK4 + libadwaita + libsoup + json-glib
gtkdep = dependency('gtk4', version: '>=4.10')
adw = dependency('libadwaita-1', version: '>=1.4')
soup = dependency('libsoup-3.0', version: '>=3.0')
json = dependency('json-glib-1.0')
gee = dependency('gee-0.8')
geoclue = dependency('geoclue-2.0')

sources = files('src/main.vala', 'src/prayer_engine.vala')

executable('muslim-assistant-pro',
  sources,
  dependencies: [gtkdep, adw, soup, json, gee, geoclue],
  vala_args: ['--pkg=gtk4', '--pkg=libadwaita-1', '--pkg=libsoup-3.0', '--pkg=json-glib-1.0', '--pkg=gee-0.8', '--pkg=geoclue-2.0'],
  install: true)
