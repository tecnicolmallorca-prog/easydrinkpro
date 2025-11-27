import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final masterKey = TextEditingController();
  final eventIdController = TextEditingController();
  final newRateController = TextEditingController();
  bool accessGranted = false;

  void validateKey() {
    if (masterKey.text.trim() == 'EASYDRINK_MASTER_2025') {
      setState(() => accessGranted = true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Llave incorrecta')),
      );
    }
  }

  void updateCommission() async {
    final eventId = eventIdController.text.trim();
    final newRate = double.tryParse(newRateController.text.trim());

    if (eventId.isNotEmpty && newRate != null) {
      await FirebaseFirestore.instance.collection('organizadores').doc(eventId).update({
        'comision': newRate,
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Comisión actualizada')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: const Text('Panel Propietario'), backgroundColor: Colors.black),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: accessGranted
            ? Column(
                children: [
                  TextField(
                    controller: eventIdController,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'ID del organizador',
                      labelStyle: TextStyle(color: Colors.white),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: newRateController,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Nuevo porcentaje de comisión (ej: 0.15)',
                      labelStyle: TextStyle(color: Colors.white),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: updateCommission,
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.pinkAccent),
                    child: const Text('Actualizar comisión'),
                  ),
                ],
              )
            : Column(
                children: [
                  TextField(
                    controller: masterKey,
                    obscureText: true,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Llave maestra',
                      labelStyle: TextStyle(color: Colors.white),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: validateKey,
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.pinkAccent),
                    child: const Text('Acceder'),
                  ),
                ],
              ),
      ),
    );
  }
}
