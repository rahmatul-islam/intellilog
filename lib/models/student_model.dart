import 'dart:convert';

class StudentModel {
  final String id;
  final String name;
  final String status; // 'inside' or 'outside'
  final List<double> faceEmbedding;
  final String? imageUrl;

  StudentModel({
    required this.id,
    required this.name,
    required this.status,
    required this.faceEmbedding,
    this.imageUrl,
  });

  factory StudentModel.fromMap(Map<String, dynamic> map) {
    var embedding = map['face_embedding'];
    List<double> faceEmbedding = [];
    if (embedding is String && embedding.isNotEmpty) {
      try {
        faceEmbedding = List<double>.from(jsonDecode(embedding));
      } catch (e) {
        faceEmbedding = [];
      }
    } else if (embedding is List) {
      faceEmbedding = List<double>.from(embedding);
    }

    return StudentModel(
      id: map['\$id'] ?? map['student_id'] ?? '',
      name: map['name'] ?? 'Unknown',
      status: map['status'] ?? 'outside',
      faceEmbedding: faceEmbedding,
      imageUrl: map['image_url'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'status': status,
      'face_embedding': jsonEncode(faceEmbedding),
      'image_url': imageUrl,
    };
  }
}
