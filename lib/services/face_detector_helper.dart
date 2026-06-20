import 'dart:math';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

class FaceDetectorHelper {
  // Extract a 16-dimensional normalized facial signature from landmarks
  static List<double> extractEmbedding(Face face) {
    final boundingBox = face.boundingBox;
    if (boundingBox.width == 0 || boundingBox.height == 0) {
      return List.generate(16, (_) => 0.5);
    }

    final List<double> embedding = [];
    final List<FaceLandmarkType> landmarkTypes = [
      FaceLandmarkType.leftEye,
      FaceLandmarkType.rightEye,
      FaceLandmarkType.noseBase,
      FaceLandmarkType.bottomMouth,
      FaceLandmarkType.leftMouth,
      FaceLandmarkType.rightMouth,
      FaceLandmarkType.leftCheek,
      FaceLandmarkType.rightCheek,
    ];

    for (final type in landmarkTypes) {
      final landmark = face.landmarks[type];
      if (landmark != null) {
        // Normalize coordinates relative to bounding box (ranges from 0.0 to 1.0)
        double x = (landmark.position.x - boundingBox.left) / boundingBox.width;
        double y = (landmark.position.y - boundingBox.top) / boundingBox.height;
        embedding.add(x);
        embedding.add(y);
      } else {
        // Default to center (0.5, 0.5) if landmark is missing
        embedding.add(0.5);
        embedding.add(0.5);
      }
    }
    return embedding;
  }

  // Calculate Euclidean distance between two face embeddings
  static double calculateDistance(List<double> emb1, List<double> emb2) {
    if (emb1.length != emb2.length || emb1.isEmpty) return 999.0;
    double sum = 0.0;
    for (int i = 0; i < emb1.length; i++) {
      double diff = emb1[i] - emb2[i];
      sum += diff * diff;
    }
    return sqrt(sum);
  }

  // Convert distance to similarity percentage
  static double calculateSimilarity(double distance) {
    // 0.25 is our maximum distance threshold for 0% similarity
    const double maxDistance = 0.25;
    if (distance >= maxDistance) return 0.0;
    double similarity = (1.0 - (distance / maxDistance)) * 100.0;
    return max(0.0, min(100.0, similarity));
  }
}
