import 'dart:io' show Platform, Process;
import 'package:flutter/foundation.dart';

/// Opens a native OS image file picker on Windows and macOS without requiring
/// native Flutter plugins or Windows Developer Mode symlinks.
class DesktopImagePicker {
  DesktopImagePicker._();

  /// Optional override for widget tests.
  @visibleForTesting
  static Future<String?> Function()? testPickerOverride;

  static Future<String?> pickImageFile() async {
    if (testPickerOverride != null) {
      return testPickerOverride!();
    }
    if (kIsWeb) return null;

    if (Platform.isWindows) {
      return _pickOnWindows();
    }
    if (Platform.isMacOS) {
      return _pickOnMacOS();
    }
    return null;
  }

  static Future<String?> _pickOnWindows() async {
    const script = r'''
Add-Type -AssemblyName System.Windows.Forms
[System.Windows.Forms.Application]::EnableVisualStyles()
$owner = New-Object System.Windows.Forms.Form
$owner.TopMost = $true
$dlg = New-Object System.Windows.Forms.OpenFileDialog
$dlg.Title = 'Pilih Foto Produk - Sayur Segar POS'
$dlg.Filter = 'File Gambar (*.png;*.jpg;*.jpeg;*.webp;*.bmp)|*.png;*.jpg;*.jpeg;*.webp;*.bmp|Semua File (*.*)|*.*'
$dlg.Multiselect = $false
$result = $dlg.ShowDialog($owner)
$owner.Dispose()
if ($result -eq [System.Windows.Forms.DialogResult]::OK) {
  [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
  Write-Output $dlg.FileName
}
''';

    try {
      final res = await Process.run(
        'powershell',
        ['-NoProfile', '-STA', '-WindowStyle', 'Hidden', '-Command', script],
      );
      if (res.exitCode != 0) return null;
      final path = res.stdout.toString().trim();
      return path.isEmpty ? null : path;
    } catch (_) {
      return null;
    }
  }

  static Future<String?> _pickOnMacOS() async {
    try {
      final res = await Process.run(
        'osascript',
        [
          '-e',
          'POSIX path of (choose file of type {"public.image"} with prompt "Pilih Foto Produk - Sayur Segar POS")',
        ],
      );
      if (res.exitCode != 0) return null;
      final path = res.stdout.toString().trim();
      return path.isEmpty ? null : path;
    } catch (_) {
      return null;
    }
  }
}
