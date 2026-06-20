import 'dart:convert';
import 'package:appwrite/appwrite.dart';
import 'package:flutter/foundation.dart';
import '../models/student_model.dart';

class AppwriteService {
  final Client client = Client();
  late final Databases databases;
  late final Storage storage;

  // আইডি গুলো আপনার আগের কনফিগারেশন অনুযায়ী সেট করা হলো
  final String projectId = '6a362dae001a8eb6cfd1';
  final String databaseId = '6a362df50002c2540abe'; // ডাটাবেজ নাম বা আইডি
  final String bucketId = '6a3630cb0010c1d0e228'; // বাকেট নাম বা আইডি
  
  final String studentsCollection = 'students';
  final String logsCollection = 'attendance_logs';

  AppwriteService() {
    client
        .setEndpoint('https://sgp.cloud.appwrite.io/v1')
        .setProject(projectId)
        .setSelfSigned(status: true);

    databases = Databases(client);
    storage = Storage(client);
  }

  // ১. নতুন স্টুডেন্ট রেজিস্ট্রেশন
  Future<bool> registerNewStudent({
    required String studentId,
    required String name,
    required List<double> faceEmbedding,
    required String imagePath,
  }) async {
    String? imageUrl = await uploadStudentImage(studentId, imagePath);
    if (imageUrl == null) {
      throw Exception("Failed to upload face image to Appwrite storage.");
    }

    try {
      // Try to update existing student data (prevents duplicate document ID errors)
      await databases.updateDocument(
        databaseId: databaseId,
        collectionId: studentsCollection,
        documentId: studentId,
        data: {
          'name': name,
          'face_embedding': jsonEncode(faceEmbedding),
          'image_url': imageUrl,
        },
      );
      return true;
    } on AppwriteException catch (e) {
      // If document doesn't exist (404), create a new one
      if (e.code == 404) {
        await databases.createDocument(
          databaseId: databaseId,
          collectionId: studentsCollection,
          documentId: studentId,
          data: {
            'student_id': studentId,
            'name': name,
            'status': 'outside',
            'face_embedding': jsonEncode(faceEmbedding),
            'image_url': imageUrl,
          },
        );
        return true;
      } else {
        rethrow;
      }
    } catch (e) {
      rethrow;
    }
  }

  // ১.৫. নির্দিষ্ট স্টুডেন্টের ডাটা আনা
  Future<StudentModel?> getStudentData(String studentId) async {
    try {
      final doc = await databases.getDocument(
        databaseId: databaseId,
        collectionId: studentsCollection,
        documentId: studentId,
      );
      return StudentModel.fromMap({'\$id': doc.$id, ...doc.data});
    } catch (e) {
      debugPrint("Error fetching student: $e");
      return null;
    }
  }

  // ২. সব স্টুডেন্ট ডাটা আনা (ডিটেকশনের জন্য)
  Future<List<StudentModel>> getAllStudentsForScanning() async {
    try {
      final response = await databases.listDocuments(
        databaseId: databaseId,
        collectionId: studentsCollection,
      );
      debugPrint("Found ${response.documents.length} students in DB");
      return response.documents
          .map((doc) => StudentModel.fromMap({'\$id': doc.$id, ...doc.data}))
          .toList();
    } catch (e) {
      debugPrint("Fetch Students Error: $e");
      return [];
    }
  }

  // ৩. ছবি আপলোড
  Future<String?> uploadStudentImage(String studentId, String filePath) async {
    final inputFile = InputFile.fromPath(
      path: filePath,
      filename: '$studentId.jpg',
    );

    try {
      await storage.deleteFile(bucketId: bucketId, fileId: studentId);
    } catch (_) {}

    final uploadedFile = await storage.createFile(
      bucketId: bucketId,
      fileId: studentId,
      file: inputFile,
    );

    return 'https://sgp.cloud.appwrite.io/v1/storage/buckets/$bucketId/files/${uploadedFile.$id}/view?project=$projectId';
  }

  // ৪. গেট পাস এন্ট্রি
  Future<bool> registerGatePass(StudentModel student, String passType) async {
    try {
      final now = DateTime.now();
      await databases.createDocument(
        databaseId: databaseId,
        collectionId: logsCollection,
        documentId: ID.unique(),
        data: {
          'student_id': student.id,
          'student_name': student.name,
          'timestamp': now.toIso8601String(),
          'type': passType,
          'is_late': (passType == 'ENTRY' && now.hour >= 23),
        },
      );

      await databases.updateDocument(
        databaseId: databaseId,
        collectionId: studentsCollection,
        documentId: student.id,
        data: {'status': passType == 'ENTRY' ? 'inside' : 'outside'},
      );
      return true;
    } catch (e) {
      return false;
    }
  }

  Stream<RealtimeMessage> listenToUpdates(String collectionId) {
    final realtime = Realtime(client);
    return realtime.subscribe([
      'databases.$databaseId.collections.$collectionId.documents'
    ]).stream;
  }
}
