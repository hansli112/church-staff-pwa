import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/components.dart';
import '../../data/backend.dart';
import '../../domain/holidays.dart';
import '../../l10n/app_localizations.dart';
import '../../state/providers.dart';
import '../common/errors.dart';
import '../common/holidays.dart';
import '../common/saving_indicator.dart';

/// 國家或地區: whose 國定假日 the church's calendar shows, picked by an
/// admin. Unset, it is its time zone's; 其他 shows none.
class CountryScreen extends ConsumerWidget {
  const CountryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final church = ref.watch(churchProvider).value;
    final current = church?.holidayCountry;

    // Ticked at once, 儲存中… while the backend has it; back if refused.
    Future<void> pick(String code) async {
      if (church?.country == code) return;
      try {
        await ref.churchData.save(ChurchFields(country: code));
      } catch (e) {
        if (context.mounted) showToast(context, saveErrorText(l10n, e));
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.countryOrRegion), actions: const [SavingIndicator()]),
      body: ListView(
        children: [
          ListSection(
            children: [
              for (final country in HolidayCountry.values)
                ListRow(
                  title: countryName(l10n, country),
                  selected: country == current,
                  onTap: () => pick(country.code),
                ),
              ListRow(
                title: l10n.countryOther,
                selected: church != null && current == null,
                onTap: () => pick(HolidayCountry.other),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
