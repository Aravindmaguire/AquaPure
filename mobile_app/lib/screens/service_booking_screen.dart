import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/service_booking_model.dart';
import '../providers/auth_provider.dart';
import '../providers/service_booking_provider.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import '../widgets/status_badge.dart';

/// Service booking form & local scheduled technician visits tracker.
class ServiceBookingScreen extends StatefulWidget {
  const ServiceBookingScreen({super.key});

  @override
  State<ServiceBookingScreen> createState() => _ServiceBookingScreenState();
}

class _ServiceBookingScreenState extends State<ServiceBookingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _modelController = TextEditingController(
    text: 'AquaPure Aura Pro 12L RO+UV+UF',
  );
  late final TextEditingController _addressController;
  late final TextEditingController _phoneController;
  final _notesController = TextEditingController();

  ServiceType _selectedType = ServiceType.roService;
  DateTime _preferredDate = DateTime.now().add(const Duration(days: 2));
  String _selectedSlot = '10:00 AM - 12:00 PM';

  static const List<String> _slots = [
    '09:00 AM - 11:00 AM',
    '10:00 AM - 12:00 PM',
    '02:00 PM - 04:00 PM',
    '04:30 PM - 06:30 PM',
  ];

  static const List<String> _popularModels = [
    'AquaPure Aura Pro 12L RO+UV+UF',
    'AquaPure Obsidian Glass RO+UV+Copper',
    'AquaPure UnderSink Compact 100GPD RO',
    'AquaPure Commercial 50 LPH RO Skid',
  ];

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().currentUser;
    _addressController = TextEditingController(
      text: user != null ? '${user.address}, ${user.city}' : '',
    );
    _phoneController = TextEditingController(text: user?.phone ?? '');
  }

  @override
  void dispose() {
    _modelController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _preferredDate,
      firstDate: DateTime(now.year, now.month, now.day + 1),
      lastDate: now.add(const Duration(days: 60)),
    );
    if (picked != null) {
      setState(() => _preferredDate = picked);
    }
  }

  Future<void> _submitBooking() async {
    if (!_formKey.currentState!.validate()) return;
    final userId = context.read<AuthProvider>().currentUser?.id;
    final provider = context.read<ServiceBookingProvider>();
    if (userId == null || provider.isSubmitting) return;
    try {
      final created = await provider.createBooking(
        userId: userId,
        serviceType: _selectedType,
        productModel: _modelController.text,
        preferredDate: _preferredDate,
        timeSlot: _selectedSlot,
        address: _addressController.text,
        phone: _phoneController.text,
        notes: _notesController.text,
      );

      if (!mounted) return;
      _notesController.clear();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Booking ${created.id} requested for ${AppFormatters.formatDate(created.preferredDate)}',
            ),
          ),
        );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Unable to save your visit. Check your connection and booking details.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bookingProvider = context.watch<ServiceBookingProvider>();
    final bookings = bookingProvider.bookings;

    return Scaffold(
      appBar: AppBar(title: const Text('RO Service & AMC')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            // Hero Info Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: const LinearGradient(
                  colors: [AppColors.deepBlue, AppColors.oceanBlue],
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.aqua.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.engineering_rounded,
                      color: AppColors.aquaBright,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Service request',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'Save a request to your account. No technician will be dispatched.',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            Text('1. Select Service Type', style: theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ServiceType.values.map((type) {
                final selected = _selectedType == type;
                return ChoiceChip(
                  label: Text(type.title),
                  selected: selected,
                  onSelected: (_) => setState(() => _selectedType = type),
                );
              }).toList(),
            ),
            const SizedBox(height: 6),
            Text(_selectedType.subtitle, style: theme.textTheme.bodySmall),

            const SizedBox(height: 18),
            Text(
              '2. Purifier / System Model',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _modelController,
              validator: (v) =>
                  AppValidators.requiredField(v, label: 'Product model'),
              decoration: const InputDecoration(
                labelText: 'Product Model Name',
                prefixIcon: Icon(Icons.water_drop_outlined),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _popularModels.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final model = _popularModels[index];
                  return ActionChip(
                    label: Text(model.replaceFirst('AquaPure ', '')),
                    onPressed: () {
                      _modelController.text = model;
                    },
                  );
                },
              ),
            ),

            const SizedBox(height: 18),
            Text(
              '3. Preferred Visit Schedule',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            Card(
              child: ListTile(
                onTap: _pickDate,
                leading: const Icon(Icons.calendar_today_rounded),
                title: Text(AppFormatters.formatDate(_preferredDate)),
                subtitle: const Text('Tap to choose visit date'),
                trailing: const Icon(Icons.chevron_right_rounded),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _slots.map((slot) {
                return ChoiceChip(
                  label: Text(slot),
                  selected: _selectedSlot == slot,
                  onSelected: (_) => setState(() => _selectedSlot = slot),
                );
              }).toList(),
            ),

            const SizedBox(height: 18),
            Text(
              '4. Site Address & Contact',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _addressController,
              maxLines: 2,
              validator: (v) =>
                  AppValidators.requiredField(v, label: 'Service address'),
              decoration: const InputDecoration(
                labelText: 'Service Address',
                prefixIcon: Icon(Icons.location_on_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              validator: AppValidators.phone,
              decoration: const InputDecoration(
                labelText: 'Contact Phone',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notesController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Issue / Notes (Optional)',
                hintText: 'E.g., low output flow or high TDS reading',
                prefixIcon: Icon(Icons.notes_rounded),
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: bookingProvider.isSubmitting ? null : _submitBooking,
                icon: const Icon(Icons.event_available_rounded),
                label: bookingProvider.isSubmitting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Book Technician Visit'),
              ),
            ),

            const SizedBox(height: 28),
            Text(
              'My Bookings (${bookings.length})',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            if (bookings.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'No service visits scheduled yet.',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              )
            else
              ...bookings.map(
                (booking) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  booking.serviceType.title,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              StatusBadge(
                                compact: true,
                                label: booking.status.label,
                                color: booking.status == ServiceStatus.completed
                                    ? AppColors.success
                                    : AppColors.aqua,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${booking.id} • ${booking.productModel}',
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Icon(Icons.schedule_rounded, size: 15),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  '${AppFormatters.formatDate(booking.preferredDate)} • ${booking.timeSlot}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (booking.notes.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              booking.notes,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
