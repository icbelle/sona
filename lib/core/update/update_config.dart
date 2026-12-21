/// Keep this fallback aligned with pubspec.yaml for builds outside the installer tool.
const kAppVersion = String.fromEnvironment(
  'SONA_APP_VERSION',
  defaultValue: '1.0.0',
);

/// Public GitHub owner/repo. An empty value disables automatic checks.
const kUpdateRepo = String.fromEnvironment(
  'SONA_UPDATE_REPO',
  defaultValue: 'icbelle/sona',
);
