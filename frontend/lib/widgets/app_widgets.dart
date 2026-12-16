import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

class SearchBox extends StatelessWidget {
  final VoidCallback onTap;
  const SearchBox({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(16),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: navy.withValues(alpha: .04),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: const Row(
        children: [
          Icon(Icons.search_rounded, color: blue),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Search rooms, labs, offices...',
              style: TextStyle(color: muted, fontSize: 13),
            ),
          ),
          Icon(Icons.tune_rounded, color: muted),
        ],
      ),
    ),
  );
}

class SectionHeading extends StatelessWidget {
  final String title;
  final String action;
  final VoidCallback? onAction;
  const SectionHeading({
    super.key,
    required this.title,
    required this.action,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Text(
        title,
        style: const TextStyle(
          color: ink,
          fontSize: 17,
          fontWeight: FontWeight.w800,
        ),
      ),
      const Spacer(),
      if (onAction == null)
        Text(
          action,
          style: const TextStyle(
            color: blue,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        )
      else
        TextButton(onPressed: onAction, child: Text(action)),
    ],
  );
}

class CategoryTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color color;
  final VoidCallback? onTap;

  const CategoryTile({
    super.key,
    required this.icon,
    required this.title,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(17),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(17),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 39,
            height: 39,
            decoration: BoxDecoration(
              color: color.withValues(alpha: .11),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: color, size: 21),
          ),
          const SizedBox(height: 9),
          Text(
            title,
            style: const TextStyle(
              fontSize: 11,
              color: ink,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    ),
  );
}

class DestinationRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String distance;
  final Widget? trailingAction;
  final VoidCallback? onTap;

  const DestinationRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.distance,
    this.trailingAction,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(vertical: 3),
    onTap: onTap,
    leading: Container(
      width: 43,
      height: 43,
      decoration: BoxDecoration(
        color: paleBlue,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Icon(icon, color: blue),
    ),
    title: Text(
      title,
      style: const TextStyle(
        color: ink,
        fontWeight: FontWeight.w700,
        fontSize: 13,
      ),
    ),
    subtitle: Text(
      subtitle,
      style: const TextStyle(color: muted, fontSize: 10),
    ),
    trailing: trailingAction == null
        ? Text(
            distance,
            style: const TextStyle(
              color: blue,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                distance,
                style: const TextStyle(
                  color: blue,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
              trailingAction!,
            ],
          ),
  );
}

class StepRow extends StatelessWidget {
  final String number;
  final String title;
  final String subtitle;
  final bool active;

  const StepRow({
    super.key,
    required this.number,
    required this.title,
    required this.subtitle,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 13),
    child: Row(
      children: [
        CircleAvatar(
          radius: 15,
          backgroundColor: active ? blue : const Color(0xFFE8EDF4),
          child: Text(
            number,
            style: TextStyle(
              color: active ? Colors.white : muted,
              fontWeight: FontWeight.w800,
              fontSize: 11,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(color: muted, fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class ApiNotice extends StatelessWidget {
  final String message;
  const ApiNotice(this.message, {super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF4E5),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      'Unable to load campus data. Check the backend connection and try again.\n$message',
      style: const TextStyle(color: Color(0xFF77552D), fontSize: 11),
    ),
  );
}

IconData iconForCategory(String category) {
  switch (category.toLowerCase()) {
    case 'classroom':
      return Icons.school_rounded;
    case 'laboratory':
      return Icons.computer_rounded;
    case 'office':
      return Icons.apartment_rounded;
    case 'facility':
      return Icons.local_library_rounded;
    default:
      return Icons.place_rounded;
  }
}
