import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ytmusic_client/state/settings_state.dart';
import 'package:ytmusic_client/ui/i18n/app_strings.dart';
import 'package:ytmusic_client/ui/widgets/sona_select_menu.dart';

class AnalyticsAccountFilter extends StatelessWidget {
  const AnalyticsAccountFilter({
    super.key,
    required this.settings,
    required this.strings,
    required this.selectedId,
    required this.onSelected,
  });

  final SettingsState settings;
  final AppStrings strings;
  final String? selectedId;
  final ValueChanged<String?> onSelected;

  // Keep the desktop player shortcuts from consuming menu navigation.
  static bool handlesKey(LogicalKeyboardKey key) =>
      SonaSelectMenu.handlesKey(key);

  List<SonaSelectOption<String?>> _buildOptions() {
    final accounts = settings.accounts;
    final names = [
      for (final a in accounts)
        (settings.profileName(a) ?? a.displayName).trim(),
    ];
    return [
      SonaSelectOption<String?>(
        value: null,
        label: strings.allListeningAccounts,
        itemKey: const ValueKey('analytics-filter-all'),
      ),
      for (final (i, account) in accounts.indexed)
        SonaSelectOption<String?>(
          value: account.id,
          label: names[i].isEmpty
              ? strings.savedAccountName(i + 1)
              : names.indexOf(names[i]) != i || names.lastIndexOf(names[i]) != i
              ? '${names[i]} (${account.handleOrEmail ?? i + 1})'
              : names[i],
          badge: settings.activeAccount?.id == account.id
              ? strings.accountActiveBadge
              : null,
          itemKey: ValueKey('analytics-filter-${account.id}'),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return SonaSelectMenu<String?>(
      options: _buildOptions(),
      selectedValue: selectedId,
      onSelected: onSelected,
      semanticLabel: strings.listeningAccountFilter,
      reducedMotion: settings.performanceMode,
      width: 152,
      menuWidth: 210,
      menuKey: const Key('analytics-filter-menu'),
      highlightKey: const Key('analytics-filter-highlight'),
    );
  }
}
