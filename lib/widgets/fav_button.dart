import 'package:material_ui/material_ui.dart';
import '../services/favs.dart';
import '../theme.dart';

/// The heart that puts a surah, an episode, a video or a channel into «مفضلاتي».
class FavButton extends StatefulWidget {
  final SavedMedia item;
  final double size;
  final Color? color;
  const FavButton(this.item, {super.key, this.size = 26, this.color});
  @override
  State<FavButton> createState() => _FavButtonState();
}

class _FavButtonState extends State<FavButton> {
  @override
  void initState() {
    super.initState();
    Favs.load(); // the notifier redraws this once read
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<List<SavedMedia>>(
        valueListenable: Favs.items,
        builder: (_, _, _) {
          final on = Favs.has(widget.item.kind, widget.item.id);
          return IconButton(
            tooltip: on ? 'إزالة من مفضلاتي' : 'أضف إلى مفضلاتي',
            onPressed: () async {
              final now = await Favs.toggle(widget.item);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(content: Text(now ? 'أُضيف إلى مفضلاتي' : 'أُزيل من مفضلاتي'), duration: const Duration(seconds: 2)));
            },
            icon: Icon(on ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: on ? C.rose : (widget.color ?? C.muted), size: widget.size),
          );
        },
      );
}
