import 'package:flutter/material.dart';
import '../models/stock_quote.dart';
import '../app/theme.dart';

class StockTile extends StatelessWidget {
  final StockQuote quote;
  final VoidCallback onTap;

  const StockTile({super.key, required this.quote, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isPositive = quote.changePct >= 0;
    // FIX: use currencySymbol from the model — no more hardcoding
    final currency = quote.currencySymbol;
    final isLoading = quote.lastPrice == 0;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: Row(
          children: [
            // Company Logo Placeholder
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: Theme.of(context).dividerColor.withOpacity(0.05)),
              ),
              child: Center(
                child: Text(
                  quote.symbol.length >= 2
                      ? quote.symbol.substring(0, 2).toUpperCase()
                      : quote.symbol.toUpperCase(),
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, color: AppTheme.primary),
                ),
              ),
            ),
            const SizedBox(width: 16),

            // Ticker & Company Name
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    quote.symbol.replaceAll('.NS', '').replaceAll('.BO', ''),
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    quote.company,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withOpacity(0.5),
                    ),
                  ),
                ],
              ),
            ),

            // Price & Percentage Change
            if (isLoading)
              _LoadingPlaceholder()
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '$currency${quote.lastPrice.toStringAsFixed(2)}',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: isPositive
                          ? AppTheme.success.withOpacity(0.1)
                          : AppTheme.danger.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${isPositive ? '+' : ''}${quote.changePct.toStringAsFixed(2)}%',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isPositive ? AppTheme.success : AppTheme.danger,
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _LoadingPlaceholder extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Container(
          width: 64,
          height: 16,
          decoration: BoxDecoration(
            color: Colors.grey.withOpacity(0.12),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: 48,
          height: 12,
          decoration: BoxDecoration(
            color: Colors.grey.withOpacity(0.08),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ],
    );
  }
}
