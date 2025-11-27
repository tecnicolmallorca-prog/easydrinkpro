// REEMPLAZA el archivo completo por este contenido
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'login_screen.dart';
import 'create_event_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  Future<void> logout(BuildContext context) async {
    try {
      await FirebaseAuth.instance.signOut();
      if (context.mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Error al cerrar sesión')),
      );
    }
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> _activeEventsStream(String uid) {
    return FirebaseFirestore.instance
        .collection('eventos')
        .where('organizerId', isEqualTo: uid)
        .where('published', isEqualTo: true)
        .orderBy('start', descending: false)
        .snapshots();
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
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => logout(context),
          ),
        ],
      ),
      body: user == null
          ? const Center(
              child: Text('No hay usuario autenticado', style: TextStyle(color: Colors.white)),
            )
          : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _activeEventsStream(user.uid),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'Error: ${snapshot.error}',
                      style: const TextStyle(color: Colors.white),
                    ),
                  );
                }

                final docs = snapshot.data?.docs ?? [];
                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Bienvenido Organizador 👋',
                        style: TextStyle(fontSize: 24, color: Colors.pinkAccent),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Tus eventos activos',
                        style: TextStyle(fontSize: 18, color: Colors.white),
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: docs.isEmpty
                            ? const Center(
                                child: Text('No tienes eventos publicados todavía',
                                    style: TextStyle(color: Colors.white70)),
                              )
                            : ListView.separated(
                                itemCount: docs.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  final data = docs[index].data();
                                  final eventId = docs[index].id;
                                  final title = (data['title'] ?? '') as String;
                                  final venue = (data['venueName'] ?? '') as String;
                                  final startTs = data['start'];
                                  final dateStr = startTs is Timestamp
                                      ? DateTime.fromMillisecondsSinceEpoch(startTs.millisecondsSinceEpoch)
                                          .toLocal()
                                          .toString()
                                      : '';
                                  final imageUrl = (data['imageUrl'] ?? '') as String?;

                                  return InkWell(
                                    onTap: () async {
                                      final result = await Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => CreateEventScreen(eventId: eventId),
                                        ),
                                      );
                                      if (result == true) {
                                        // StreamBuilder se actualiza solo; si tuvieras que forzar un rebuild, hazlo aquí
                                      }
                                    },
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF1E1E1E),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: Colors.white12),
                                      ),
                                      padding: const EdgeInsets.all(12),
                                      child: Row(
                                        children: [
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(8),
                                            child: (imageUrl != null && imageUrl.isNotEmpty)
                                                ? Image.network(
                                                    imageUrl,
                                                    width: 64,
                                                    height: 64,
                                                    fit: BoxFit.cover,
                                                    errorBuilder: (context, error, stackTrace) {
                                                      return Container(
                                                        width: 64,
                                                        height: 64,
                                                        color: Colors.white10,
                                                        alignment: Alignment.center,
                                                        child: const Icon(Icons.broken_image, color: Colors.white54),
                                                      );
                                                    },
                                                  )
                                                : Container(
                                                    width: 64,
                                                    height: 64,
                                                    color: Colors.white10,
                                                    child: const Icon(Icons.event, color: Colors.white54),
                                                  ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  title.isEmpty ? 'Evento sin título' : title,
                                                  style: const TextStyle(
                                                      color: Colors.white, fontWeight: FontWeight.bold),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  venue.isEmpty ? 'Sin local' : venue,
                                                  style: const TextStyle(color: Colors.white70),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  dateStr,
                                                  style: const TextStyle(color: Colors.white38, fontSize: 12),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ],
                                            ),
                                          ),
                                          const Icon(Icons.chevron_right, color: Colors.white54),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: () async {
                          final result = await Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const CreateEventScreen()),
                          );
                          if (result == true) {
                            // StreamBuilder se actualiza solo; si necesitas forzar, implementa setState en un Stateful wrapper
                          }
                        },
                        icon: const Icon(Icons.add),
                        label: const Text('Crear nuevo evento'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.pinkAccent,
                          minimumSize: const Size(double.infinity, 48),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
