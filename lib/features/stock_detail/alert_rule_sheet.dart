import 'package:flutter/material.dart';
import '../../app/theme.dart';
import '../../models/alert_rule.dart';
import '../../services/supabase_service.dart';

class AlertRuleSheet extends StatefulWidget {
  final String symbol;
  final String exchange;
  final double currentPrice;
  final VoidCallback onSaved;

  const AlertRuleSheet({
    super.key,
    required this.symbol,
    required this.exchange,
    required this.currentPrice,
    required this.onSaved,
  });

  @override
  State<AlertRuleSheet> createState() => _AlertRuleSheetState();
}

class _AlertRuleSheetState extends State<AlertRuleSheet> {
  AlertType _type = AlertType.priceAbove;
  final _thresholdCtrl = TextEditingController();
  bool _notifyWa = true;
  bool _notifyPush = true;
  bool _saving = false;

  final _priceTypes = [AlertType.priceAbove, AlertType.priceBelow, AlertType.percentChange];
  final _eventTypes = [AlertType.wk52High, AlertType.wk52Low, AlertType.dividend,
                       AlertType.results, AlertType.boardMeeting, AlertType.bulkDeal];

  bool get _needsThreshold => _priceTypes.contains(_type);

  Future<void> _save() async {
    if (_needsThreshold && _thresholdCtrl.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a threshold value')));
      return;
    }
    setState(() => _saving = true);
    try {
      await SupabaseService.createAlertRule(
        symbol: widget.symbol,
        exchange: widget.exchange,
        alertType: _type.value,
        threshold: _needsThreshold ? double.tryParse(_thresholdCtrl.text) : null,
        notifyWa: _notifyWa,
        notifyPush: _notifyPush,
      );
      widget.onSaved();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() => _saving = false);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  void initState() {
    super.initState();
    _thresholdCtrl.text = widget.currentPrice.toStringAsFixed(2);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('Set Alert — ${widget.symbol}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  const Spacer(),
                  IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(context)),
                ],
              ),
              const SizedBox(height: 16),

              const Text('Alert Type', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),

              // Price alerts
              const Text('Price Alerts', style: TextStyle(fontSize: 11, color: Colors.grey)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8, runSpacing: 8,
                children: _priceTypes.map((t) => _TypeChip(
                  label: t.label,
                  selected: _type == t,
                  onTap: () => setState(() => _type = t),
                )).toList(),
              ),
              const SizedBox(height: 12),

              // Event alerts
              const Text('Event Alerts', style: TextStyle(fontSize: 11, color: Colors.grey)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8, runSpacing: 8,
                children: _eventTypes.map((t) => _TypeChip(
                  label: t.label,
                  selected: _type == t,
                  onTap: () => setState(() => _type = t),
                )).toList(),
              ),

              if (_needsThreshold) ...[
                const SizedBox(height: 20),
                Text(
                  _type == AlertType.percentChange ? 'Change % threshold' : 'Price threshold (₹)',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _thresholdCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    prefixText: _type == AlertType.percentChange ? '' : '₹ ',
                    suffixText: _type == AlertType.percentChange ? '%' : '',
                    hintText: widget.currentPrice.toStringAsFixed(2),
                  ),
                ),
              ],

              const SizedBox(height: 20),
              const Text('Notify via', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Row(
                children: [
                  _NotifyToggle(
                    label: 'WhatsApp',
                    icon: Icons.chat_outlined,
                    value: _notifyWa,
                    onChanged: (v) => setState(() => _notifyWa = v),
                  ),
                  const SizedBox(width: 12),
                  _NotifyToggle(
                    label: 'Push',
                    icon: Icons.notifications_outlined,
                    value: _notifyPush,
                    onChanged: (v) => setState(() => _notifyPush = v),
                  ),
                ],
              ),

              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _saving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  child: _saving
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                      : const Text('Save Alert'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _TypeChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primary : Colors.black.withOpacity(0.04),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: selected ? AppTheme.primary : Colors.black.withOpacity(0.1)),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : Theme.of(context).colorScheme.onSurface,
            fontSize: 13,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }
}

class _NotifyToggle extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _NotifyToggle({required this.label, required this.icon, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: () => onChanged(!value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: value ? AppTheme.primary.withOpacity(0.1) : Colors.black.withOpacity(0.04),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: value ? AppTheme.primary : Colors.black.withOpacity(0.1)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: value ? AppTheme.primary : Colors.grey),
              const SizedBox(width: 6),
              Text(label, style: TextStyle(color: value ? AppTheme.primary : Colors.grey, fontWeight: FontWeight.w600, fontSize: 13)),
            ],
          ),
        ),
      ),
    );
  }
}
