// REEMPLAZA el archivo completo por este contenido
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart';

import 'create_event_screen.dart';
import 'login_screen.dart'; // Import para navegar a la pantalla de login

class EventScreen extends StatefulWidget {
  const EventScreen({super.key});

  @override
  State<EventScreen> createState() => _EventScreenState();
}

class _EventScreenState extends State<EventScreen> {
  final _eventsRef = FirebaseFirestore.instance.collection('eventos');

  Future<void> _openCreateOrEdit({String? eventId}) async {
    final result = await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CreateEventScreen(eventId: eventId)),
    );
    if (result == true) {
      setState(() {});
    }
  }

  Future<void> _signOutAndGoToLogin() async {
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {
      // Ignorar errores de signOut, igual navegamos al login
    }
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  Future<void> _deleteEvent(String eventId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.black,
        title: const Text('Eliminar evento', style: TextStyle(color: Colors.white)),
        content: const Text('¿Seguro que quieres eliminar este evento? Esta acción no se puede deshacer.', style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar', style: TextStyle(color: Colors.pinkAccent))),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Eliminar')),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await _eventsRef.doc(eventId).delete();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Evento eliminado')));
      setState(() {});
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error eliminando evento: $e')));
    }
  }

  Future<void> _duplicateEvent(String eventId) async {
    try {
      final doc = await _eventsRef.doc(eventId).get();
      if (!doc.exists) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Evento no encontrado')));
        return;
      }
      final data = doc.data() as Map<String, dynamic>? ?? {};
      final newId = const Uuid().v4();

      final newDoc = Map<String, dynamic>.from(data);
      newDoc['createdAt'] = FieldValue.serverTimestamp();
      newDoc['published'] = false;
      newDoc['organizerId'] = FirebaseAuth.instance.currentUser?.uid ?? newDoc['organizerId'];
      newDoc['title'] = '${newDoc['title'] ?? 'Evento'} (copia)';

      await _eventsRef.doc(newId).set(newDoc);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Evento duplicado (guardado como borrador)')));
      setState(() {});
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error duplicando evento: $e')));
    }
  }

  // Bloquear publicación si la fecha de fin ya pasó
  Future<void> _publishEvent(String eventId) async {
    try {
      final doc = await _eventsRef.doc(eventId).get();
      if (!doc.exists) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Evento no encontrado')));
        return;
      }
      final data = doc.data() as Map<String, dynamic>? ?? {};
      final endTs = data['end'];
      DateTime? end;
      if (endTs is Timestamp) {
        end = endTs.toDate();
      } else if (endTs is String) {
        end = DateTime.tryParse(endTs);
      }
      final now = DateTime.now();
      if (end != null && end.isBefore(now)) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No se puede publicar: la fecha de fin ya ha pasado')));
        return;
      }

      await _eventsRef.doc(eventId).update({'published': true});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Evento publicado')));
      setState(() {});
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error publicando evento: $e')));
    }
  }

  // Mini tickets (chips)
  Widget _buildMiniTicket(Map<String, dynamic> ticket) {
    final name = (ticket['name'] ?? '').toString();
    final price = (ticket['price'] is num)
        ? (ticket['price'] as num).toDouble()
        : double.tryParse((ticket['price'] ?? '0').toString()) ?? 0.0;
    final colorVal = (ticket['color'] is int) ? ticket['color'] as int : null;
    final color = colorVal != null ? Color(colorVal) : Colors.grey;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      margin: const EdgeInsets.only(right: 8, bottom: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        border: Border.all(color: color.withOpacity(0.6)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Text(name, style: const TextStyle(color: Colors.white70)),
          const SizedBox(width: 8),
          Text('€${price.toStringAsFixed(2)}', style: const TextStyle(color: Colors.white54, fontSize: 12)),
        ],
      ),
    );
  }

  // Extraer tickets de bars -> tickets
  List<Map<String, dynamic>> _extractTicketsFromEvent(Map<String, dynamic> data) {
    final List<Map<String, dynamic>> out = [];
    final barsField = data['bars'];
    if (barsField is List) {
      for (final b in barsField) {
        if (b is Map) {
          final tickets = b['tickets'];
          if (tickets is List) {
            for (final t in tickets) {
              if (t is Map) {
                out.add(Map<String, dynamic>.from(t));
              }
            }
          }
        }
      }
    }
    return out;
  }

  // Estado del evento según fechas
  String _eventTimeStatus(Map<String, dynamic> data) {
    DateTime? start;
    DateTime? end;

    final startTs = data['start'];
    if (startTs is Timestamp) {
      start = startTs.toDate();
    } else if (startTs is String) {
      start = DateTime.tryParse(startTs);
    }

    final endTs = data['end'];
    if (endTs is Timestamp) {
      end = endTs.toDate();
    } else if (endTs is String) {
      end = DateTime.tryParse(endTs);
    }

    final now = DateTime.now();
    if (start == null || end == null) return ''; // sin estado si faltan fechas
    if (now.isBefore(start)) return '• Próximo';
    if (now.isAfter(end)) return '• Finalizado';
    return '• En curso';
  }

  // Color auxiliar para el estado temporal
  Color _statusColor(String statusSuffix, bool published) {
    if (statusSuffix.contains('En curso')) {
      return Colors.lightBlueAccent;
    }
    if (statusSuffix.contains('Finalizado')) {
      return Colors.amberAccent;
    }
    if (statusSuffix.contains('Próximo')) {
      return Colors.cyanAccent;
    }
    return published ? Colors.greenAccent : Colors.orangeAccent;
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text('Panel Organizador'),
        actions: [
          TextButton(
            onPressed: _signOutAndGoToLogin,
            child: const Text('Cerrar sesión', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Colors.pinkAccent,
        icon: const Icon(Icons.add),
        label: const Text('Crear nuevo evento'),
        onPressed: () => _openCreateOrEdit(),
      ),
      body: user == null
          ? const Center(
              child: Text(
                'Inicia sesión para ver tus eventos',
                style: TextStyle(color: Colors.white70),
              ),
            )
          : StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('eventos')
                  .where('organizerId', isEqualTo: user.uid)
                  .orderBy('createdAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return const Center(
                    child: Text('Error cargando eventos', style: TextStyle(color: Colors.white70)),
                  );
                }
                final docs = snapshot.data?.docs ?? [];
                if (docs.isEmpty) {
                  return const Center(
                    child: Text(
                      'No tienes eventos aún.\nPulsa “Crear nuevo evento”.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: docs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final doc = docs[index];
                    final data = doc.data() as Map<String, dynamic>? ?? {};

                    // Lecturas robustas
                    final title = (data['title'] ?? '').toString();
                    final venue = (data['venueName'] ?? '').toString();
                    final imageUrl = (data['imageUrl'] ?? '').toString();
                    final published = (data['published'] ?? false) == true;

                    // Dirección
                    String address = '';
                    final addrField = data['address'];
                    if (addrField is Map) {
                      final viaType = (addrField['viaType'] ?? '').toString();
                      final viaName = (addrField['viaName'] ?? '').toString();
                      final number = (addrField['number'] ?? '').toString();
                      final floor = (addrField['floor'] ?? '').toString();
                      final door = (addrField['door'] ?? '').toString();
                      final notes = (addrField['notes'] ?? '').toString();

                      final parts = <String>[];
                      if (viaType.isNotEmpty) parts.add(viaType);
                      if (viaName.isNotEmpty) parts.add(viaName);
                      if (number.isNotEmpty) parts.add(number);
                      if (floor.isNotEmpty) parts.add('Planta $floor');
                      if (door.isNotEmpty) parts.add('Puerta $door');
                      if (notes.isNotEmpty) parts.add(notes);

                      address = parts.join(', ');
                    } else {
                      address = (data['addressFull'] ?? data['address'] ?? '').toString();
                    }

                    // Estado temporal del evento
                    final timeStatus = _eventTimeStatus(data);
                    final statusColor = _statusColor(timeStatus, published);

                    // Tickets
                    final tickets = _extractTicketsFromEvent(data);

                    return Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E1E1E),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: published ? Colors.greenAccent.withOpacity(0.4) : Colors.white24,
                        ),
                      ),
                      child: Column(
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ClipRRect(
                                borderRadius: const BorderRadius.only(
                                  topLeft: Radius.circular(12),
                                  bottomLeft: Radius.circular(12),
                                ),
                                child: imageUrl.isNotEmpty
                                    ? Image.network(
                                        imageUrl,
                                        width: 140,
                                        height: 100,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => Container(
                                          width: 140,
                                          height: 100,
                                          color: Colors.white10,
                                          alignment: Alignment.center,
                                          child: const Icon(Icons.broken_image, color: Colors.white54, size: 32),
                                        ),
                                      )
                                    : Container(
                                        width: 140,
                                        height: 100,
                                        color: Colors.white10,
                                        alignment: Alignment.center,
                                        child: const Icon(Icons.image, color: Colors.white54, size: 32),
                                      ),
                              ),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              title.isEmpty ? 'Evento sin título' : title,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 16,
                                                fontWeight: FontWeight.w600,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: published ? Colors.greenAccent.withOpacity(0.2) : Colors.orangeAccent.withOpacity(0.2),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: Row(
                                              children: [
                                                Text(
                                                  published ? 'Publicado' : 'Borrador',
                                                  style: TextStyle(
                                                    color: published ? Colors.greenAccent : Colors.orangeAccent,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                if (timeStatus.isNotEmpty) ...[
                                                  const SizedBox(width: 6),
                                                  Text(
                                                    timeStatus.replaceFirst('• ', ''), // muestra "En curso/Finalizado/Próximo"
                                                    style: TextStyle(
                                                      color: statusColor,
                                                      fontWeight: FontWeight.w600,
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(venue.isEmpty ? 'Sin lugar' : venue, style: const TextStyle(color: Colors.white70)),
                                      const SizedBox(height: 4),
                                      Text(address.isEmpty ? 'Sin dirección' : address, style: const TextStyle(color: Colors.white54)),
                                      const SizedBox(height: 8),
                                      if (tickets.isNotEmpty) ...[
                                        Wrap(
                                          children: tickets.map((t) => _buildMiniTicket(t)).toList(),
                                        ),
                                        const SizedBox(height: 8),
                                      ],
                                      Row(
                                        children: [
                                          TextButton.icon(
                                            onPressed: () {
                                              final id = doc.id;
                                              _openCreateOrEdit(eventId: id);
                                            },
                                            icon: const Icon(Icons.edit, color: Colors.white70, size: 18),
                                            label: const Text('Editar', style: TextStyle(color: Colors.white70)),
                                          ),
                                          const SizedBox(width: 8),
                                          TextButton.icon(
                                            onPressed: () => _deleteEvent(doc.id),
                                            icon: const Icon(Icons.delete, color: Colors.redAccent, size: 18),
                                            label: const Text('Eliminar', style: TextStyle(color: Colors.redAccent)),
                                          ),
                                          const SizedBox(width: 8),
                                          TextButton.icon(
                                            onPressed: () => _duplicateEvent(doc.id),
                                            icon: const Icon(Icons.copy, color: Colors.white70, size: 18),
                                            label: const Text('Duplicar', style: TextStyle(color: Colors.white70)),
                                          ),
                                          const SizedBox(width: 8),
                                          if (!published)
                                            ElevatedButton.icon(
                                              onPressed: () => _publishEvent(doc.id),
                                              icon: const Icon(Icons.publish, color: Colors.white),
                                              label: const Text('Publicar'),
                                              style: ElevatedButton.styleFrom(backgroundColor: const Color.fromARGB(255, 31, 140, 48)),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}
