import 'package:flutter/material.dart';

import 'models.dart';
import 'theme.dart';

/// Notifier global: dinaikkan setiap kali data berubah supaya semua halaman refresh.
final ValueNotifier<int> dataVersion = ValueNotifier<int>(0);
void bumpData() => dataVersion.value++;

/// Teks pencarian yang dikirim dari Home ke tab Cari Shizai.
final ValueNotifier<String> pendingSearch = ValueNotifier<String>('');

void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

Future<bool> confirm(BuildContext context,
    {required String title,
    required String message,
    String ok = 'Ya',
    bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Batal')),
        TextButton(
          onPressed: () => Navigator.pop(c, true),
          style: danger ? TextButton.styleFrom(foregroundColor: C.danger) : null,
          child: Text(ok),
        ),
      ],
    ),
  );
  return r ?? false;
}

class AppCard extends StatelessWidget {
  const AppCard(
      {super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(14)});
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: C.border),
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
              style: const TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w600, color: C.navy)),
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
            style: const TextStyle(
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
              decoration:
                  const BoxDecoration(color: C.soft, shape: BoxShape.circle),
              child: Icon(icon, size: 34, color: C.steel),
            ),
            const SizedBox(height: 16),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w600, color: C.text)),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(subtitle!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: C.text2)),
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
          prefixIcon: const Icon(Icons.search, color: C.steel),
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
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      onSelected: (v) {
        if (v == 'edit') {
          onEdit();
        } else if (v == 'copy') {
          onCopy();
        } else {
          onDelete();
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'edit', child: Text('Edit')),
        PopupMenuItem(value: 'copy', child: Text('Copy')),
        PopupMenuItem(
            value: 'delete',
            child: Text('Hapus', style: TextStyle(color: C.danger))),
      ],
    );

/// Kartu produk yang dipakai di Home, Produk, dan hasil pencarian.
class ProductCard extends StatelessWidget {
  const ProductCard(
      {super.key, required this.row, required this.onTap, this.menu});
  final Map<String, Object?> row;
  final VoidCallback onTap;
  final Widget? menu;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Row(children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
              color: C.soft, borderRadius: BorderRadius.circular(12)),
          child: const Icon(Icons.inventory_2_outlined, color: C.navy),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s(row['name']),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w700, color: C.text)),
            const SizedBox(height: 8),
            Tag('${toInt(row['sub_count'])} sub produk',
                icon: Icons.layers_outlined),
          ]),
        ),
        if (menu != null) menu!,
      ]),
    );
  }
}
