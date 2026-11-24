import 'package:material_ui/material_ui.dart';

/// Five stars, filled up to [rating] (a half star for .5 and above).
class StarRating extends StatelessWidget {
  const StarRating(this.rating, {super.key, this.size = 16});

  final double rating;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = Colors.amber.shade700;
    return Semantics(
      label: '${rating.toStringAsFixed(1)} out of 5 stars',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 1; i <= 5; i++)
              Icon(
                rating >= i
                    ? Icons.star_rounded
                    : rating >= i - 0.5
                        ? Icons.star_half_rounded
                        : Icons.star_outline_rounded,
                size: size,
                color: color,
              ),
          ],
        ),
      ),
    );
  }
}
