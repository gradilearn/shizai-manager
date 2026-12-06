import 'dart:io';

import 'package:flutter/material.dart';

import 'l10n.dart';
import 'models.dart';
import 'theme.dart';

/// Notifier global: dinaikkan setiap kali data berubah supaya semua halaman refresh.
final ValueNotifier<int> dataVersion = ValueNotifier<int>(0);
void bumpData() => dataVersion.value++;

void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

Future<bool> confirm(BuildContext context,
    {required String title,
    required String message,
    String? ok,
    bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actionsOverflowDirection: VerticalDirection.down,
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(tr('cancel'))),
        TextButton(
          onPressed: () => Navigator.pop(c, true),
          style: danger ? TextButton.styleFrom(foregroundColor: C.danger) : null,
          child: Text(ok ?? tr('yes')),
        ),
      ],
    ),
  );
  return r ?? false;
}

class AppCard extends StatelessWidget {
  const AppCard(
      {super.key,
      required this.child,
      this.onTap,
      this.padding = const EdgeInsets.all(14)});
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: C.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: C.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.icon});
  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
          color: C.soft, borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: C.steel),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Text(text,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w600, color: C.fg)),
        ),
      ]),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
        child: Text(text,
            style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.w700, color: C.text)),
      );
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.icon, this.title, {super.key, this.subtitle});
  final IconData icon;
  final String title;
  final String? subtitle;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(color: C.soft, shape: BoxShape.circle),
              child: Icon(icon, size: 34, color: C.steel),
            ),
            const SizedBox(height: 16),
            Text(title,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w600, color: C.text)),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(subtitle!,
                  textAlign: TextAlign.center, style: TextStyle(color: C.text2)),
            ],
          ]),
        ),
      );
}

class SearchField extends StatelessWidget {
  const SearchField(
      {super.key,
      required this.controller,
      required this.hint,
      this.onChanged,
      this.onSubmitted,
      this.focusNode});
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        focusNode: focusNode,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: Icon(Icons.search, color: C.steel),
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (_, v, __) => v.text.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      controller.clear();
                      onChanged?.call('');
                    }),
          ),
        ),
      );
}

/// Menu titik tiga: Edit, Copy, Hapus.
Widget rowMenu(
        {required VoidCallback onEdit,
        required VoidCallback onCopy,
        required VoidCallback onDelete}) =>
    PopupMenuButton<String>(
      onSelected: (v) {
        if (v == 'edit') {
          onEdit();
        } else if (v == 'copy') {
          onCopy();
        } else {
          onDelete();
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(value: 'edit', child: Text(tr('edit'))),
        PopupMenuItem(value: 'copy', child: Text(tr('copy'))),
        PopupMenuItem(
            value: 'delete',
            child: Text(tr('delete'), style: TextStyle(color: C.danger))),
      ],
    );

/// Foto produk persegi (atau ikon bila belum ada foto).
class ProductPhoto extends StatelessWidget {
  const ProductPhoto(
      {super.key, required this.path, required this.size, this.recipe = false});
  final String? path;
  final double size;
  final bool recipe;

  @override
  Widget build(BuildContext context) {
    final has = path != null && path!.isNotEmpty && File(path!).existsSync();
    return ClipRRect(
      borderRadius: BorderRadius.circular(size > 60 ? 16 : 12),
      child: has
          ? Image.file(File(path!),
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _fallback())
          : _fallback(),
    );
  }

  Widget _fallback() => Container(
        width: size,
        height: size,
        color: C.soft,
        child: Icon(recipe ? Icons.menu_book_outlined : Icons.inventory_2_outlined,
            color: C.fg, size: size * 0.45),
      );
}

/// Kartu produk yang dipakai di Home, Produk, dan hasil pencarian.
class ProductCard extends StatelessWidget {
  const ProductCard(
      {super.key,
      required this.row,
      required this.onTap,
      this.menu,
      this.handle,
      this.showKind = false});
  final Map<String, Object?> row;
  final VoidCallback onTap;
  final Widget? menu;
  final Widget? handle; // gagang untuk menggeser urutan
  final bool showKind; // tampilkan label "Resep" bila baris adalah resep

  @override
  Widget build(BuildContext context) {
    final jp = s(row['japanese_name']);
    final isRecipe = toInt(row['kind']) == 1;
    return AppCard(
      onTap: onTap,
      child: Row(children: [
        if (handle != null) handle!,
        ProductPhoto(
            path: row['photo_path'] as String?, size: 52, recipe: isRecipe),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (showKind && isRecipe)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Tag(tr('recipe'), icon: Icons.menu_book_outlined),
              ),
            Text(s(row['name']),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w700, color: C.text)),
            if (jp.isNotEmpty)
              Text(jp,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: C.text2, fontSize: 13)),
          ]),
        ),
        if (menu != null) menu!,
      ]),
    );
  }
}
