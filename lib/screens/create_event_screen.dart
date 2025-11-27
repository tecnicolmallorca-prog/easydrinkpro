// REEMPLAZA el archivo completo por este contenido
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import 'event_screen.dart'; // IMPORT NECESARIO PARA NAVEGAR AL PANEL ORGANIZADOR

class CreateEventScreen extends StatefulWidget {
  final String? eventId;
  const CreateEventScreen({super.key, this.eventId});

  @override
  State<CreateEventScreen> createState() => _CreateEventScreenState();
}

class _CreateEventScreenState extends State<CreateEventScreen> {
  final _formKey = GlobalKey<FormState>();

  // Controllers principales
  final companyController = TextEditingController();
  final venueController = TextEditingController();
  final titleController = TextEditingController();
  final minAgeController = TextEditingController(text: '18');
  final cifController = TextEditingController();

  // Dirección desglosada
  final viaTypeController = TextEditingController();
  final viaNameController = TextEditingController();
  final viaNumberController = TextEditingController();
  final floorController = TextEditingController();
  final doorController = TextEditingController();
  final addressNotesController = TextEditingController();

  // Barra
  final barNameController = TextEditingController();

  // Lista en memoria ya tipada para evitar JSArray -> List<dynamic> issues
  // Cada barra: { 'name': String, 'tickets': List<Map<String,dynamic>> }
  final List<Map<String, dynamic>> bars = [];

  DateTime? startDate;
  TimeOfDay? startTime;
  DateTime? endDate;
  TimeOfDay? endTime;

  XFile? pickedImageFile;
  Uint8List? previewBytes;
  String? imageUrl;
  bool isUploadingImage = false;
  bool isLoading = false;

  // Opciones de tickets
  final List<String> ticketOptions = [
    'cerveza',
    'refresco',
    'combinado',
    'energisante',
    'agua',
    'otro'
  ];

  // Paleta fija de colores (sin dependencias)
  final Map<String, Color> defaultColors = {
    'agua': const Color(0xFF87CEEB), // celeste
    'cerveza': const Color(0xFFFFD700), // amarillo
    'refresco': const Color(0xFF4CAF50), // verde
    'combinado': Colors.white,
    'energisante': const Color(0xFFFF5252), // rojo
    'otro': const Color(0xFF9E9E9E), // gris por defecto para "otro"
  };

  @override
  void initState() {
    super.initState();
    if (widget.eventId != null) _loadEvent(widget.eventId!);
  }

  @override
  void dispose() {
    companyController.dispose();
    venueController.dispose();
    titleController.dispose();
    minAgeController.dispose();
    cifController.dispose();

    viaTypeController.dispose();
    viaNameController.dispose();
    viaNumberController.dispose();
    floorController.dispose();
    doorController.dispose();
    addressNotesController.dispose();

    barNameController.dispose();

    super.dispose();
  }

  DateTime? combineDateTime(DateTime? d, TimeOfDay? t) {
    if (d == null || t == null) return null;
    return DateTime(d.year, d.month, d.day, t.hour, t.minute);
  }

  Future<void> _pickImage() async {
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (file == null) return;
      Uint8List? bytes;
      try {
        bytes = await file.readAsBytes();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        pickedImageFile = file;
        previewBytes = bytes;
        imageUrl = null; // reinicia URL para forzar nueva subida
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error seleccionando imagen: $e')),
        );
      }
    }
  }

  Future<void> uploadImage() async {
    final fileToUpload = pickedImageFile;
    if (fileToUpload == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No hay imagen seleccionada para subir')),
        );
      }
      return;
    }
    if (!mounted) return;
    setState(() => isUploadingImage = true);
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid ?? 'anon';
      final id = const Uuid().v4();
      final path = 'event_images/$uid/$id.jpg';
      final ref = FirebaseStorage.instance.ref(path);

      if (kIsWeb) {
        final bytes = await fileToUpload.readAsBytes();
        final task = await ref.putData(
          bytes,
          SettableMetadata(contentType: 'image/jpeg'),
        );
        imageUrl = await task.ref.getDownloadURL(); // URL válida para web
      } else {
        final file = File(fileToUpload.path);
        final task = await ref.putFile(
          file,
          SettableMetadata(contentType: 'image/jpeg'),
        );
        imageUrl = await task.ref.getDownloadURL();
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Imagen subida correctamente')),
        );
      }
    } catch (e) {
      imageUrl = null;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error subiendo imagen: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => isUploadingImage = false);
    }
  }

  Future<void> _loadEvent(String eventId) async {
    if (!mounted) return;
    setState(() => isLoading = true);
    try {
      final docSnap = await FirebaseFirestore.instance
          .collection('eventos')
          .doc(eventId)
          .get();
      if (!docSnap.exists) return;
      final data = docSnap.data();
      if (data == null) return;

      companyController.text = (data['company'] ?? '') as String;
      venueController.text = (data['venueName'] ?? '') as String;
      titleController.text = (data['title'] ?? '') as String;
      minAgeController.text = ((data['minAge'] ?? 18) as int).toString();
      cifController.text = (data['cif'] ?? '') as String;
      imageUrl = (data['imageUrl'] ?? '') as String?;

      // Cargar dirección: puede venir como string o como objeto
      final addressObj = data['address'];
      if (addressObj is Map) {
        viaTypeController.text = (addressObj['viaType'] ?? '') as String;
        viaNameController.text = (addressObj['viaName'] ?? '') as String;
        viaNumberController.text = (addressObj['number']?.toString() ?? '') as String;
        floorController.text = (addressObj['floor'] ?? '') as String;
        doorController.text = (addressObj['door'] ?? '') as String;
        addressNotesController.text = (addressObj['notes'] ?? '') as String;
      } else {
        // fallback a string completo
        final addrStr = (data['addressFull'] ?? data['address'] ?? '') as String;
        addressNotesController.text = addrStr;
      }

      final startTs = data['start'];
      if (startTs is Timestamp) {
        final s = startTs.toDate();
        startDate = DateTime(s.year, s.month, s.day);
        startTime = TimeOfDay(hour: s.hour, minute: s.minute);
      }
      final endTs = data['end'];
      if (endTs is Timestamp) {
        final e = endTs.toDate();
        endDate = DateTime(e.year, e.month, e.day);
        endTime = TimeOfDay(hour: e.hour, minute: e.minute);
      }

      // Normalización robusta JSArray/List<dynamic> → List<Map<String, dynamic>>
      final barsData = data['bars'];
      bars.clear();
      if (barsData is List) {
        for (final b in barsData) {
          if (b is Map) {
            final map = Map<String, dynamic>.from(b);
            final tickets = map['tickets'];
            if (tickets is List) {
              final normalizedTickets = <Map<String, dynamic>>[];
              for (final t in tickets) {
                if (t is Map) {
                  normalizedTickets.add(Map<String, dynamic>.from(t));
                }
              }
              map['tickets'] = normalizedTickets;
            } else {
              map['tickets'] = <Map<String, dynamic>>[];
            }
            bars.add(map);
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error cargando evento: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> saveEvent({required bool publish}) async {
    if (!_formKey.currentState!.validate()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Completa todos los campos obligatorios')),
        );
      }
      return;
    }

    final start = combineDateTime(startDate, startTime);
    final end = combineDateTime(endDate, endTime);

    if (start == null || end == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Selecciona fecha y hora de inicio y fin')),
        );
      }
      return;
    }
    if (end.isBefore(start)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('La fecha de fin debe ser posterior al inicio')),
        );
      }
      return;
    }

    if (bars.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Añade al menos una barra')),
        );
      }
      return;
    }
    final hasTickets = bars.any((b) {
      final list = b['tickets'];
      if (list is List) {
        return list.isNotEmpty;
      }
      return false;
    });
    if (!hasTickets) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Añade al menos un ticket a alguna barra')),
        );
      }
      return;
    }

    if (!mounted) return;
    setState(() => isLoading = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('Usuario no autenticado');
      }

      // Subir imagen si existe y no hay URL
      if (pickedImageFile != null && (imageUrl == null || imageUrl!.isEmpty)) {
        await uploadImage();
      }

      final eventId = widget.eventId ?? const Uuid().v4();

      // Construir addressFull y address object
      final addressParts = <String>[];
      if (viaTypeController.text.trim().isNotEmpty) {
        addressParts.add(viaTypeController.text.trim());
      }
      if (viaNameController.text.trim().isNotEmpty) {
        addressParts.add(viaNameController.text.trim());
      }
      if (viaNumberController.text.trim().isNotEmpty) {
        addressParts.add(viaNumberController.text.trim());
      }
      final addressFull = addressParts.join(' ').trim();
      final addressObj = {
        'viaType': viaTypeController.text.trim(),
        'viaName': viaNameController.text.trim(),
        'number': viaNumberController.text.trim(),
        'floor': floorController.text.trim(),
        'door': doorController.text.trim(),
        'notes': addressNotesController.text.trim(),
      };

      final doc = <String, dynamic>{
        'company': companyController.text.trim(),
        'organizerId': user.uid,
        'venueName': venueController.text.trim(),
        'addressFull': addressFull,
        'address': addressObj,
        'title': titleController.text.trim(),
        'imageUrl': imageUrl ?? '',
        'start': Timestamp.fromDate(start),
        'end': Timestamp.fromDate(end),
        'minAge': int.tryParse(minAgeController.text.trim()) ?? 0,
        'cif': cifController.text.trim(),
        'bars': bars,
        'createdAt': FieldValue.serverTimestamp(),
        'published': publish,
      };

      await FirebaseFirestore.instance
          .collection('eventos')
          .doc(eventId)
          .set(doc, SetOptions(merge: true));

      if (!mounted) return;
      setState(() => isLoading = false);

      // Navegación: si publicaste, volvemos al llamador; si guardaste como borrador, vamos al Panel Organizador.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        try {
          if (publish) {
            Navigator.of(context).pop(true);
          } else {
            Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(builder: (_) => const EventScreen()),
              (route) => false,
            );
          }
        } catch (_) {
          // Fallback seguro
          try {
            Navigator.of(context).pop(true);
          } catch (_) {
            Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(builder: (_) => const EventScreen()),
              (route) => false,
            );
          }
        }
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(publish ? 'Evento publicado correctamente' : 'Evento guardado'),
        ),
      );
    } catch (e, st) {
      if (mounted) setState(() => isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error guardando evento: $e')),
        );
      }
      // ignore: avoid_print
      print('saveEvent error: $e\n$st');
    }
  }

  Future<void> _pickDate({required bool isStart}) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365 * 3)),
    );
    if (picked == null) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
      builder: (context, child) {
        // Forzar 24h
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        );
      },
    );
    if (time == null) return;
    if (!mounted) return;
    setState(() {
      if (isStart) {
        startDate = picked;
        startTime = time;
      } else {
        endDate = picked;
        endTime = time;
      }
    });
  }

  void _addBar() {
    final name = barNameController.text.trim();
    if (name.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nombre de barra válido')),
        );
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      bars.add({
        'name': name,
        'tickets': <Map<String, dynamic>>[],
      });
      barNameController.clear();
    });
  }

  // Helper: color por defecto según clave
  Color _defaultColorFor(String key) {
    return defaultColors[key] ?? defaultColors['otro']!;
  }

  // Abrir diálogo para añadir ticket (stateful dentro del dialog)
  void _openAddTicketDialog(int barIndex) {
    showDialog(
      context: context,
      builder: (ctx) {
        String selected = ticketOptions.first;
        final customNameController = TextEditingController();
        final priceController = TextEditingController(text: '0.00');
        Color selectedColor = _defaultColorFor(selected);

        return StatefulBuilder(builder: (context, setStateDialog) {
          void updateSelected(String v) {
            setStateDialog(() {
              selected = v;
              selectedColor = _defaultColorFor(v);
            });
          }

          return AlertDialog(
            backgroundColor: const Color(0xFF1E1E1E),
            title: Text('Crear ticket • ${bars[barIndex]['name']}', style: const TextStyle(color: Colors.white)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Dropdown de nombres
                  DropdownButtonFormField<String>(
                    value: selected,
                    items: ticketOptions
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    decoration: const InputDecoration(
                      labelText: 'Tipo de ticket',
                      labelStyle: TextStyle(color: Colors.white70),
                      filled: true,
                      fillColor: Color(0xFF2A2A2A),
                    ),
                    onChanged: (v) {
                      if (v == null) return;
                      updateSelected(v);
                    },
                    dropdownColor: const Color(0xFF1E1E1E),
                    style: const TextStyle(color: Colors.white),
                  ),
                  const SizedBox(height: 8),
                  if (selected == 'otro')
                    TextField(
                      controller: customNameController,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Nombre (otro)',
                        labelStyle: TextStyle(color: Colors.white70),
                        filled: true,
                        fillColor: Color(0xFF2A2A2A),
                      ),
                    ),
                  const SizedBox(height: 8),
                  // Precio
                  TextField(
                    controller: priceController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Precio (€)',
                      labelStyle: TextStyle(color: Colors.white70),
                      filled: true,
                      fillColor: Color(0xFF2A2A2A),
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Paleta simple de colores (6 opciones)
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      _colorChoice(Colors.white, selectedColor, () => setStateDialog(() => selectedColor = Colors.white)),
                      const SizedBox(width: 8),
                      _colorChoice(const Color(0xFF87CEEB), selectedColor, () => setStateDialog(() => selectedColor = const Color(0xFF87CEEB))),
                      const SizedBox(width: 8),
                      _colorChoice(const Color(0xFFFFD700), selectedColor, () => setStateDialog(() => selectedColor = const Color(0xFFFFD700))),
                      const SizedBox(width: 8),
                      _colorChoice(const Color(0xFF4CAF50), selectedColor, () => setStateDialog(() => selectedColor = const Color(0xFF4CAF50))),
                      const SizedBox(width: 8),
                      _colorChoice(const Color(0xFFFF5252), selectedColor, () => setStateDialog(() => selectedColor = const Color(0xFFFF5252))),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
              ElevatedButton(
                onPressed: () {
                  final rawPrice = priceController.text.trim().replaceAll(',', '.');
                  final price = double.tryParse(rawPrice) ?? 0.0;
                  final name = (selected == 'otro') ? customNameController.text.trim() : selected;
                  if (name.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nombre de ticket obligatorio')));
                    return;
                  }
                  // Guardar ticket
                  final ticket = {
                    'name': name,
                    'price': double.parse(price.toStringAsFixed(2)),
                    'color': selectedColor.value,
                    'qrId': const Uuid().v4(),
                  };
                  if (!mounted) return;
                  setState(() {
                    final list = (bars[barIndex]['tickets'] as List);
                    list.add(ticket);
                  });
                  Navigator.pop(ctx);
                },
                child: const Text('Añadir'),
              ),
            ],
          );
        });
      },
    );
  }

  // Abrir diálogo para editar ticket
  void _openEditTicketDialog(int barIndex, int ticketIndex) {
    final ticket = (bars[barIndex]['tickets'] as List)[ticketIndex] as Map<String, dynamic>;
    showDialog(
      context: context,
      builder: (ctx) {
        String selected = ticketOptions.contains(ticket['name']) ? ticket['name'] as String : 'otro';
        final customNameController = TextEditingController(text: ticketOptions.contains(ticket['name']) ? '' : (ticket['name'] ?? ''));
        final priceController = TextEditingController(text: (ticket['price'] is num) ? (ticket['price'] as num).toStringAsFixed(2) : '0.00');
        Color selectedColor = Color((ticket['color'] is int) ? ticket['color'] as int : defaultColors['otro']!.value);

        return StatefulBuilder(builder: (context, setStateDialog) {
          void updateSelected(String v) {
            setStateDialog(() {
              selected = v;
              if (ticketOptions.contains(v)) {
                selectedColor = _defaultColorFor(v);
              }
            });
          }

          return AlertDialog(
            backgroundColor: const Color(0xFF1E1E1E),
            title: Text('Editar ticket • ${bars[barIndex]['name']}', style: const TextStyle(color: Colors.white)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    value: selected,
                    items: ticketOptions
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    decoration: const InputDecoration(
                      labelText: 'Tipo de ticket',
                      labelStyle: TextStyle(color: Colors.white70),
                      filled: true,
                      fillColor: Color(0xFF2A2A2A),
                    ),
                    onChanged: (v) {
                      if (v == null) return;
                      updateSelected(v);
                    },
                    dropdownColor: const Color(0xFF1E1E1E),
                    style: const TextStyle(color: Colors.white),
                  ),
                  const SizedBox(height: 8),
                  if (selected == 'otro')
                    TextField(
                      controller: customNameController,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Nombre (otro)',
                        labelStyle: TextStyle(color: Colors.white70),
                        filled: true,
                        fillColor: Color(0xFF2A2A2A),
                      ),
                    ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: priceController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Precio (€)',
                      labelStyle: TextStyle(color: Colors.white70),
                      filled: true,
                      fillColor: Color(0xFF2A2A2A),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      _colorChoice(Colors.white, selectedColor, () => setStateDialog(() => selectedColor = Colors.white)),
                      const SizedBox(width: 8),
                      _colorChoice(const Color(0xFF87CEEB), selectedColor, () => setStateDialog(() => selectedColor = const Color(0xFF87CEEB))),
                      const SizedBox(width: 8),
                      _colorChoice(const Color(0xFFFFD700), selectedColor, () => setStateDialog(() => selectedColor = const Color(0xFFFFD700))),
                      const SizedBox(width: 8),
                      _colorChoice(const Color(0xFF4CAF50), selectedColor, () => setStateDialog(() => selectedColor = const Color(0xFF4CAF50))),
                      const SizedBox(width: 8),
                      _colorChoice(const Color(0xFFFF5252), selectedColor, () => setStateDialog(() => selectedColor = const Color(0xFFFF5252))),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
              ElevatedButton(
                onPressed: () {
                  final rawPrice = priceController.text.trim().replaceAll(',', '.');
                  final price = double.tryParse(rawPrice) ?? 0.0;
                  final name = (selected == 'otro') ? customNameController.text.trim() : selected;
                  if (name.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nombre de ticket obligatorio')));
                    return;
                  }
                  // Actualizar ticket
                  if (!mounted) return;
                  setState(() {
                    final list = (bars[barIndex]['tickets'] as List);
                    list[ticketIndex] = {
                      'name': name,
                      'price': double.parse(price.toStringAsFixed(2)),
                      'color': selectedColor.value,
                      'qrId': ticket['qrId'] ?? const Uuid().v4(),
                    };
                  });
                  Navigator.pop(ctx);
                },
                child: const Text('Guardar'),
              ),
            ],
          );
        });
      },
    );
  }

  // Widget helper para mostrar color selectable
  Widget _colorChoice(Color color, Color selectedColor, VoidCallback onTap) {
    final bool isSelected = color.value == selectedColor.value;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: isSelected ? 36 : 30,
        height: isSelected ? 36 : 30,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: isSelected ? Border.all(color: Colors.white, width: 2) : null,
        ),
      ),
    );
  }

  // Eliminar ticket
  void _removeTicket(int barIndex, int ticketIndex) {
    if (!mounted) return;
    setState(() {
      final list = (bars[barIndex]['tickets'] as List);
      list.removeAt(ticketIndex);
    });
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.eventId != null;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Text(isEdit ? 'Editar evento' : 'Crear evento'),
        actions: [
          TextButton(
            onPressed: () => saveEvent(publish: false),
            child: const Text('Guardar', style: TextStyle(color: Colors.white)),
          ),
          TextButton(
            onPressed: () => saveEvent(publish: true),
            child: const Text('Publicar',
                style: TextStyle(color: Colors.greenAccent)),
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    // Evita overflow en pantallas estrechas
                    LayoutBuilder(
                      builder: (ctx, constraints) {
                        final isNarrow = constraints.maxWidth < 500;
                        final imageBlock = ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: _buildImagePreview(),
                        );
                        final buttonsBlock = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ElevatedButton(
                                onPressed: isUploadingImage ? null : _pickImage,
                                child: const Text('Seleccionar logo')),
                            const SizedBox(height: 8),
                            ElevatedButton(
                                onPressed: isUploadingImage ||
                                        pickedImageFile == null
                                    ? null
                                    : uploadImage,
                                child: const Text('Subir imagen')),
                          ],
                        );
                        if (isNarrow) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              imageBlock,
                              const SizedBox(height: 12),
                              buttonsBlock,
                            ],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            imageBlock,
                            const SizedBox(width: 12),
                            Expanded(child: buttonsBlock),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    _textField(
                        controller: companyController,
                        label: 'Compañía / Razón social',
                        requiredField: true),
                    const SizedBox(height: 10),
                    _textField(
                        controller: venueController,
                        label: 'Lugar / Local',
                        requiredField: true),
                    const SizedBox(height: 10),
                    _textField(
                        controller: titleController,
                        label: 'Nombre del evento',
                        requiredField: true),
                    const SizedBox(height: 10),
                    _textField(
                        controller: cifController,
                        label: 'CIF (opcional)',
                        requiredField: false),
                    const SizedBox(height: 12),

                    // Dirección desglosada
                    Row(
                      children: [
                        Expanded(
                          child: _textField(
                              controller: viaTypeController,
                              label: 'Tipo de vía (C/, Avda.)',
                              requiredField: false),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _textField(
                              controller: viaNameController,
                              label: 'Nombre de vía',
                              requiredField: true),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        SizedBox(
                          width: 120,
                          child: _textField(
                              controller: viaNumberController,
                              label: 'Número',
                              keyboardType: TextInputType.text,
                              requiredField: false),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _textField(
                              controller: floorController,
                              label: 'Planta',
                              requiredField: false),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 120,
                          child: _textField(
                              controller: doorController,
                              label: 'Puerta',
                              requiredField: false),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _textField(
                        controller: addressNotesController,
                        label: 'Observaciones / Dirección completa (opcional)',
                        requiredField: false,
                        maxLines: 2),
                    const SizedBox(height: 16),

                    // Fecha y hora (24h)
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _pickDate(isStart: true),
                            child: Text((startDate != null && startTime != null)
                                ? 'Inicio: ${startDate!.toLocal().toString().split(' ').first} ${_formatTime24(startTime!)}'
                                : 'Seleccionar inicio'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _pickDate(isStart: false),
                            child: Text((endDate != null && endTime != null)
                                ? 'Fin: ${endDate!.toLocal().toString().split(' ').first} ${_formatTime24(endTime!)}'
                                : 'Seleccionar fin'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Barras: nombre + crear ticket
                    Row(
                      children: [
                        Expanded(
                          child: _textField(
                              controller: barNameController,
                              label: 'Nombre de barra',
                              requiredField: false),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                            onPressed: _addBar,
                            child: const Text('Añadir barra')),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Listado de barras y tickets
                    Column(
                      children: bars.asMap().entries.map((e) {
                        final bar = e.value;
                        final tickets = (bar['tickets'] is List)
                            ? (bar['tickets'] as List)
                                .map((t) => Map<String, dynamic>.from(t))
                                .toList()
                            : <Map<String, dynamic>>[];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E1E1E),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Expanded(
                                  child: Text(
                                    '${bar['name']}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                ElevatedButton(
                                  onPressed: () => _openAddTicketDialog(e.key),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color.fromARGB(255, 27, 121, 44),
                                  ),
                                  child: const Text('Crear ticket'),
                                ),
                                const SizedBox(width: 8),
                                IconButton(
                                  icon: const Icon(Icons.delete,
                                      color: Colors.redAccent),
                                  onPressed: () {
                                    if (!mounted) return;
                                    setState(() => bars.removeAt(e.key));
                                  },
                                ),
                              ]),
                              const SizedBox(height: 8),
                              // Tickets list
                              ...tickets.asMap().entries.map((t) {
                                final ticket = t.value;
                                final price = (ticket['price'] is num)
                                    ? (ticket['price'] as num).toDouble()
                                    : 0.0;
                                final colorVal = (ticket['color'] is int) ? ticket['color'] as int : defaultColors['otro']!.value;
                                final color = Color(colorVal);
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: color.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: color.withOpacity(0.6)),
                                  ),
                                  child: Row(children: [
                                    Expanded(
                                      child: Text(
                                        '${ticket['name']} • €${price.toStringAsFixed(2)}',
                                        style: TextStyle(color: Colors.white70),
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.edit, color: Colors.white70),
                                      onPressed: () => _openEditTicketDialog(e.key, t.key),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete, color: Colors.redAccent),
                                      onPressed: () => _removeTicket(e.key, t.key),
                                    ),
                                  ]),
                                );
                              }),
                            ],
                          ),
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: 20),
                    Row(children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => saveEvent(publish: false),
                          style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white10),
                          child: const Text('Guardar',
                              style: TextStyle(color: Colors.white)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => saveEvent(publish: true),
                          style: ElevatedButton.styleFrom(
                              backgroundColor: const Color.fromARGB(255, 26, 124, 39)),
                          child: const Text('Publicar'),
                        ),
                      ),
                    ]),
                  ],
                ),
              ),
            ),
    );
  }

  String _formatTime24(TimeOfDay t) {
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  Widget _buildImagePreview() {
    if (imageUrl != null && imageUrl!.isNotEmpty) {
      // Vista previa con manejo de error para statusCode: 0 / CORS
      return Image.network(
        imageUrl!,
        width: 140,
        height: 100,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stack) => Container(
          width: 140,
          height: 100,
          color: Colors.white10,
          alignment: Alignment.center,
          child: const Icon(Icons.broken_image, color: Colors.white54, size: 32),
        ),
      );
    }
    if (previewBytes != null) {
      return Image.memory(
        previewBytes!,
        width: 140,
        height: 100,
        fit: BoxFit.cover,
      );
    }
    return Container(
      width: 140,
      height: 100,
      color: Colors.white10,
      child: const Icon(Icons.image, color: Colors.white54, size: 32),
    );
  }

  Widget _textField({
    required TextEditingController controller,
    required String label,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
    bool requiredField = true,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white70),
        filled: true,
        fillColor: const Color(0xFF1E1E1E),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
      ),
      validator: (v) {
        if (!requiredField) return null;
        if (v == null || v.trim().isEmpty) return 'Campo obligatorio';
        return null;
      },
    );
  }
}
