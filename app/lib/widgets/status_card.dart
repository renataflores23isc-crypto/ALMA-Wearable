import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class StatusCard extends StatelessWidget {
  const StatusCard({
    required this.title,
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.description,
    this.showMapLink = false,
    super.key,
  });

  final String title;
  final IconData icon;
  final Color iconColor;
  final String value;
  final String description;
  final bool showMapLink;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 123,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.secondaryText,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: showMapLink
                      ? const Color(0xFF3B2517)
                      : const Color(0xFF064E45),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(icon, color: iconColor, size: 15),
              ),
            ],
          ),
          const Spacer(),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: showMapLink ? 14 : 23,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 9),
          Text(
            description,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppTheme.secondaryText, fontSize: 10),
          ),
          if (showMapLink) ...[
            const SizedBox(height: 8),
            const Text(
              'Ver Mapa',
              style: TextStyle(color: AppTheme.primary, fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }
}
