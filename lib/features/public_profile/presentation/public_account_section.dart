import 'dart:async';

import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/utils/motion.dart';
import 'package:anilord/core/widgets/app_button.dart';
import 'package:anilord/core/widgets/app_sheet.dart';
import 'package:anilord/core/widgets/app_toast.dart';
import 'package:anilord/core/widgets/toast_messages.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:anilord/features/library/domain/library_section.dart';
import 'package:anilord/features/library/presentation/library_labels.dart';
import 'package:anilord/features/public_profile/data/public_profile_images.dart';
import 'package:anilord/features/public_profile/data/public_profile_providers.dart';
import 'package:anilord/features/public_profile/domain/public_profile_models.dart';
import 'package:anilord/features/settings/presentation/widgets/settings_group.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

enum _CoverAction { add, change, remove }

/// «الحساب العام» in the profile page: one settings block with the public
/// switch, cover, bio, shown library sections and the preview button.
class PublicAccountSection extends ConsumerStatefulWidget {
  const PublicAccountSection({super.key});

  @override
  ConsumerState<PublicAccountSection> createState() =>
      _PublicAccountSectionState();
}

class _PublicAccountSectionState extends ConsumerState<PublicAccountSection> {
  bool _loading = true;
  bool _saving = false;
  PublicProfileSettings _settings = const PublicProfileSettings();
  bool _hasCover = false;
  bool _bioCleared = false;
  bool _coverCleared = false;
  String? _loadedUid;

  void _scheduleLoad(AppUser user) {
    if (user.isGuest || _loadedUid == user.id) return;
    _loadedUid = user.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_load(user));
    });
  }

  Future<void> _load(AppUser user) async {
    if (!mounted) return;
    setState(() => _loading = true);
    final state = await ref
        .read(publicProfileServiceProvider)
        .loadOwnState(user.id);
    if (!mounted || _loadedUid != user.id) return;
    setState(() {
      _settings = state.settings;
      _hasCover = state.hasCover;
      _bioCleared = state.bioCleared;
      _coverCleared = state.coverCleared;
      _loading = false;
    });
  }

  void _toast(ToastKey key, {AppToastKind kind = AppToastKind.success}) {
    if (!mounted) return;
    AppToast.show(context, ToastMessage(key), kind: kind);
  }

  Future<void> _save(AppUser user, PublicProfileSettings next) async {
    if (_saving) return;
    setState(() {
      _settings = next;
      _saving = true;
    });
    try {
      await ref
          .read(publicProfileServiceProvider)
          .saveSettings(user: user, settings: next);
    } on Object {
      _toast(ToastKey.errorUnknown, kind: AppToastKind.error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openCover(AppUser user) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final _CoverAction? action = await AppSheets.show<_CoverAction>(
      context,
      title: l10n.publicCoverLabel,
      body: Builder(
        builder: (BuildContext sheetContext) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (_hasCover)
              ListTile(
                leading: const Icon(AppIcons.image),
                title: Text(l10n.publicCoverChange),
                onTap: () =>
                    Navigator.of(sheetContext).pop(_CoverAction.change),
              ),
            if (_hasCover)
              ListTile(
                leading: Icon(
                  AppIcons.trash,
                  color: Theme.of(sheetContext).colorScheme.error,
                ),
                title: Text(
                  l10n.publicCoverRemove,
                  style: Theme.of(sheetContext).textTheme.bodyLarge?.copyWith(
                    color: Theme.of(sheetContext).colorScheme.error,
                  ),
                ),
                onTap: () =>
                    Navigator.of(sheetContext).pop(_CoverAction.remove),
              ),
            if (!_hasCover)
              ListTile(
                leading: const Icon(AppIcons.image),
                title: Text(l10n.publicCoverAdd),
                onTap: () => Navigator.of(sheetContext).pop(_CoverAction.add),
              ),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;
    if (action == _CoverAction.remove) {
      final bool? confirmed = await AppSheets.dialog<bool>(
        context,
        title: l10n.publicCoverRemove,
        secondaryLabel: l10n.cancel,
        secondaryValue: false,
        primaryLabel: l10n.publicCoverRemove,
        primaryValue: true,
        destructive: true,
      );
      if (confirmed != true || !mounted) return;
      try {
        await ref.read(publicProfileServiceProvider).deleteCover(user.id);
        if (mounted) {
          setState(() => _hasCover = false);
          _toast(ToastKey.profileUpdated);
        }
      } on Object {
        _toast(ToastKey.errorUnknown, kind: AppToastKind.error);
      }
      return;
    }
    if (!mounted) return;
    final String dataUrl;
    try {
      final String? picked = await pickAndCompressCover(context, l10n: l10n);
      if (picked == null || !mounted) return;
      dataUrl = picked;
    } on CoverTooLargeException {
      _toast(ToastKey.photoTooLarge, kind: AppToastKind.error);
      return;
    } on Object {
      _toast(ToastKey.errorUnknown, kind: AppToastKind.error);
      return;
    }
    try {
      await ref.read(publicProfileServiceProvider).saveCover(user.id, dataUrl);
      if (mounted) {
        setState(() => _hasCover = true);
        _toast(ToastKey.profileUpdated);
      }
    } on Object {
      _toast(ToastKey.errorUnknown, kind: AppToastKind.error);
    }
  }

  Future<void> _editBio(AppUser user) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String? result = await AppSheets.show<String>(
      context,
      title: l10n.publicBioTitle,
      body: _BioEditor(initial: _settings.bio, saveLabel: l10n.saveChanges),
    );
    if (result == null || !mounted) return;
    String bio = result.trim();
    if (bio.length > kPublicBioMaxLength) {
      bio = bio.substring(0, kPublicBioMaxLength);
    }
    await _save(user, _settings.copyWith(bio: bio));
  }

  Future<void> _editSections(AppUser user) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final Set<LibrarySection>? result =
        await AppSheets.show<Set<LibrarySection>>(
          context,
          title: l10n.publicLibrarySectionsLabel,
          body: _SectionsEditor(
            initial: _settings.sections,
            l10n: l10n,
            saveLabel: l10n.saveChanges,
          ),
        );
    if (result == null || !mounted) return;
    await _save(
      user,
      _settings.copyWith(sections: Set<LibrarySection>.from(result)),
    );
  }

  String _sectionsSummary(AppLocalizations l10n) {
    if (_settings.sections.isEmpty) return l10n.notSet;
    if (_settings.sections.length == LibrarySection.values.length) {
      return l10n.publicLibraryAll;
    }
    return <String>[
      for (final LibrarySection section in LibrarySection.values)
        if (_settings.sections.contains(section)) section.label(l10n),
    ].join(l10n.wipeListSeparator);
  }

  @override
  Widget build(BuildContext context) {
    final AppUser user = ref.watch(authControllerProvider).asData?.value ??
        const AppUser.guest();
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (user.isGuest) return const SizedBox.shrink();
    _scheduleLoad(user);
    final bool enabled = !_loading && !_saving && _settings.visible;
    final bool sectionsEnabled = enabled && _settings.showLibrary;

    final Widget content;
    if (_loading) {
      content = const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    } else {
      content = SettingsSection(
        title: l10n.publicAccountSection,
        children: <Widget>[
          SettingsSwitchRow(
            icon: AppIcons.globe,
            title: l10n.publicVisibleLabel,
            value: _settings.visible,
            enabled: !_saving,
            onChanged: (bool value) =>
                unawaited(_save(user, _settings.copyWith(visible: value))),
          ),
          SettingsRow(
            icon: AppIcons.image,
            title: l10n.publicCoverLabel,
            value: _coverCleared
                ? l10n.adminUserCoverCleared
                : (_hasCover ? l10n.publicCoverChange : l10n.publicCoverAdd),
            enabled: enabled && !_coverCleared,
            onTap: _coverCleared ? null : () => unawaited(_openCover(user)),
          ),
          SettingsRow(
            icon: AppIcons.pencilSimple,
            title: l10n.publicBioLabel,
            value: _bioCleared
                ? l10n.adminUserBioCleared
                : (_settings.bio.isEmpty ? l10n.notSet : _settings.bio),
            enabled: enabled && !_bioCleared,
            onTap: _bioCleared ? null : () => unawaited(_editBio(user)),
          ),
          SettingsSwitchRow(
            icon: AppIcons.books,
            title: l10n.publicLibraryLabel,
            value: _settings.showLibrary,
            enabled: enabled,
            onChanged: (bool value) =>
                unawaited(_save(user, _settings.copyWith(showLibrary: value))),
          ),
          SettingsRow(
            icon: AppIcons.listChecks,
            title: l10n.publicLibrarySectionsLabel,
            value: _sectionsSummary(l10n),
            enabled: sectionsEnabled,
            onTap: () => unawaited(_editSections(user)),
          ),
          SettingsRow(
            icon: AppIcons.eye,
            title: l10n.publicPreviewAction,
            enabled: enabled,
            onTap: () => context.push('/u/${user.id}'),
          ),
        ],
      );
    }
    return AnimatedSize(
      duration: prefersReducedMotion(context)
          ? Duration.zero
          : AppDurations.standard,
      curve: AppCurves.standard,
      alignment: Alignment.topCenter,
      child: content,
    );
  }
}

class _BioEditor extends StatefulWidget {
  const _BioEditor({required this.initial, required this.saveLabel});

  final String initial;
  final String saveLabel;

  @override
  State<_BioEditor> createState() => _BioEditorState();
}

class _BioEditorState extends State<_BioEditor> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          TextField(
            controller: _controller,
            autofocus: true,
            maxLength: kPublicBioMaxLength,
            maxLines: 4,
            minLines: 2,
            inputFormatters: <TextInputFormatter>[
              LengthLimitingTextInputFormatter(kPublicBioMaxLength),
            ],
            decoration: const InputDecoration(border: OutlineInputBorder()),
          ),
          const SizedBox(height: AppSpacing.xs),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppButton(
              label: widget.saveLabel,
              compact: true,
              onPressed: () =>
                  Navigator.of(context).pop(_controller.text.trim()),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionsEditor extends StatefulWidget {
  const _SectionsEditor({
    required this.initial,
    required this.l10n,
    required this.saveLabel,
  });

  final Set<LibrarySection> initial;
  final AppLocalizations l10n;
  final String saveLabel;

  @override
  State<_SectionsEditor> createState() => _SectionsEditorState();
}

class _SectionsEditorState extends State<_SectionsEditor> {
  late Set<LibrarySection> _selected = Set<LibrarySection>.from(
    widget.initial,
  );

  bool get _all => _selected.length == LibrarySection.values.length;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.sm,
        0,
        AppSpacing.sm,
        AppSpacing.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          CheckboxListTile(
            value: _all,
            title: Text(widget.l10n.publicLibraryAll),
            onChanged: (bool? value) {
              setState(() {
                _selected = value == true
                    ? Set<LibrarySection>.from(LibrarySection.values)
                    : <LibrarySection>{};
              });
            },
          ),
          const Divider(height: 1),
          for (final LibrarySection section in LibrarySection.values)
            CheckboxListTile(
              value: _selected.contains(section),
              title: Text(section.label(widget.l10n)),
              secondary: Icon(section.icon, size: 20),
              onChanged: (bool? value) {
                setState(() {
                  if (value == true) {
                    _selected.add(section);
                  } else {
                    _selected.remove(section);
                  }
                });
              },
            ),
          const SizedBox(height: AppSpacing.sm),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: AppButton(
                label: widget.saveLabel,
                compact: true,
                onPressed: () => Navigator.of(
                  context,
                ).pop(Set<LibrarySection>.from(_selected)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
