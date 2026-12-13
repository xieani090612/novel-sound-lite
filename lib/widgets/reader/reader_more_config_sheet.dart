import 'package:material_ui/material_ui.dart';

import '../../services/reader_menu_settings.dart';
import '../../services/reader_preferences.dart';
import 'reader_menu_settings_sheet.dart';
import 'settings/reader_settings_widgets.dart';

Future<void> showReaderMoreConfigSheet({
  required BuildContext context,
  required ReaderThemePreset preset,
  required ReaderMenuSettings settings,
  required ValueChanged<ReaderMenuSettings> onChanged,
  required ValueChanged<ReaderBottomTool> onToolSelected,
  required VoidCallback onPageTurning,
}) => showReaderMenuSheet(
  context: context,
  preset: preset,
  title: '更多设置',
  builder: (context) => _ReaderMoreConfigEditor(
    preset: preset,
    settings: settings,
    onChanged: onChanged,
    onToolSelected: onToolSelected,
    onPageTurning: onPageTurning,
  ),
);

Future<void> showReaderPageTurningSettingsSheet({
  required BuildContext context,
  required ReaderThemePreset preset,
  required ReaderMenuSettings settings,
  required ValueChanged<ReaderMenuSettings> onChanged,
  required Widget pageSettings,
}) => showReaderMenuSheet(
  context: context,
  preset: preset,
  title: '翻页设置',
  builder: (context) => _ReaderMoreConfigEditor(
    preset: preset,
    settings: settings,
    onChanged: onChanged,
    onToolSelected: (_) {},
    onPageTurning: () {},
    pageSettings: pageSettings,
    pageTurningOnly: true,
  ),
);

class _ReaderMoreConfigEditor extends StatefulWidget {
  const _ReaderMoreConfigEditor({
    required this.preset,
    required this.settings,
    required this.onChanged,
    required this.onToolSelected,
    required this.onPageTurning,
    this.pageTurningOnly = false,
    this.pageSettings,
  });
  final ReaderThemePreset preset;
  final ReaderMenuSettings settings;
  final ValueChanged<ReaderMenuSettings> onChanged;
  final ValueChanged<ReaderBottomTool> onToolSelected;
  final VoidCallback onPageTurning;
  final bool pageTurningOnly;
  final Widget? pageSettings;

  @override
  State<_ReaderMoreConfigEditor> createState() =>
      _ReaderMoreConfigEditorState();
}

class _ReaderMoreConfigEditorState extends State<_ReaderMoreConfigEditor> {
  late ReaderMenuSettings _settings = widget.settings;

  void _commit(ReaderMenuSettings next) {
    setState(() => _settings = next);
    widget.onChanged(next);
  }

  void _update(String key, dynamic value) => _commit(
    _settings.update({
      key: value,
      if (value == true && key == 'readBodyToLh')
        'paddingDisplayCutouts': false,
      if (value == true && key == 'paddingDisplayCutouts')
        'readBodyToLh': false,
    }),
  );

  void _open(ReaderBottomTool tool) {
    Navigator.pop(context);
    widget.onToolSelected(tool);
  }

  Widget _flag(String label, String key) => SwitchListTile(
    contentPadding: ReaderPanelStyle.rowPadding,
    title: Text(label),
    value: _settings.flag(key),
    onChanged: (value) => _update(key, value),
  );

  Widget _choice(String label, String key, Map<String, String> options) =>
      ReaderMenuChoice(
        title: label,
        value: _settings.text(key),
        options: options,
        onChanged: (value) => _update(key, value),
      );

  Widget _number(String label, String key, int max) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: TextFormField(
      initialValue: '${_settings.integer(key)}',
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        labelText: label,
        helperText: '0 使用系统默认，范围 0–$max 像素',
      ),
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: (text) {
        final value = int.tryParse(text ?? '');
        return value == null || value < 0 || value > max
            ? '请输入 0–$max 的整数'
            : null;
      },
      onChanged: (text) {
        final value = int.tryParse(text);
        if (value != null && value >= 0 && value <= max) _update(key, value);
      },
    ),
  );

  Widget _keys(String label, String key) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: TextFormField(
      initialValue: _settings.strings(key).join(', '),
      keyboardType: TextInputType.text,
      decoration: InputDecoration(
        labelText: label,
        helperText: '键码以逗号分隔，留空使用默认按键',
      ),
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: (text) =>
          text == null ||
              text.trim().isEmpty ||
              text
                  .split(RegExp(r'[,，\s]+'))
                  .where((value) => value.isNotEmpty)
                  .every((value) => int.tryParse(value) != null)
          ? null
          : '请输入用逗号分隔的数字键码',
      onChanged: (text) {
        final keys = text
            .split(RegExp(r'[,，\s]+'))
            .where((value) => value.isNotEmpty)
            .toSet()
            .toList();
        if (keys.every((value) => int.tryParse(value) != null)) {
          _update(key, keys);
        }
      },
    ),
  );

  List<Widget> _pageSettings() => [
    if (widget.pageSettings != null) widget.pageSettings!,
    const ReaderSettingsSectionHeader(title: '页面布局'),
    _choice('横屏与平板分栏', 'doubleHorizontalPage', const {
      '0': '始终单页',
      '1': '始终双页',
      '2': '横屏双页',
      '3': '平板或横屏双页',
    }),
    const ReaderSettingsSectionHeader(title: '按键翻页'),
    _flag('长按按键连续翻页', 'keyPageOnLongPress'),
    _keys('上一页键码', 'prevKeyCodes'),
    _keys('下一页键码', 'nextKeyCodes'),
  ];

  @override
  Widget build(BuildContext context) => ReaderPanelSections(
    children: widget.pageTurningOnly
        ? _pageSettings()
        : [
            // 精简版只保留页面布局与按键翻页；底部工具栏定制、工具快捷方式、
            // 屏幕方向/主题覆盖、触摸距离微调都已移除。
            ..._pageSettings(),
          ],
  );

}
