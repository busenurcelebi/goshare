import 'package:flutter/material.dart';
import '../models/ride.dart';
import '../services/ride_service.dart';

class EditRidePage extends StatefulWidget {
  final Ride ride;
  const EditRidePage({super.key, required this.ride});

  @override
  State<EditRidePage> createState() => _EditRidePageState();
}

class _EditRidePageState extends State<EditRidePage> {
  final _svc = RideService();

  late final _from = TextEditingController(text: widget.ride.fromCity);
  late final _to = TextEditingController(text: widget.ride.toCity);
  late final _seats = TextEditingController(text: widget.ride.seats.toString());
  late final _price = TextEditingController(text: widget.ride.price.toStringAsFixed(0));
  late final _note = TextEditingController(text: widget.ride.note ?? '');
  bool _isCityInside = true;
  late DateTime _date;

  @override
  void initState() {
    super.initState();
    _isCityInside = widget.ride.isCityInside;
    _date = widget.ride.date;
  }

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    _seats.dispose();
    _price.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _save() async {
    await _svc.updateRide(
      widget.ride.id,
      fromCity: _from.text.trim(),
      toCity: _to.text.trim(),
      date: _date,
      seats: int.tryParse(_seats.text.trim()) ?? widget.ride.seats,
      price: double.tryParse(_price.text.trim()) ?? widget.ride.price,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      isCityInside: _isCityInside,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('İlan güncellendi')),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('İlanı Düzenle')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _from,
            decoration: const InputDecoration(labelText: 'Kalkış (İl/İlçe)'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _to,
            decoration: const InputDecoration(labelText: 'Varış (İl/İlçe)'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _seats,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Boş koltuk'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _price,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Ücret (₺)'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            decoration: const InputDecoration(labelText: 'Not (opsiyonel)'),
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            title: const Text('Şehir içi'),
            value: _isCityInside,
            onChanged: (v) => setState(() => _isCityInside = v),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Tarih'),
            subtitle: Text('${_date.day}.${_date.month}.${_date.year}'),
            trailing: OutlinedButton(
              onPressed: _pickDate,
              child: const Text('Seç'),
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _save,
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
  }
}
