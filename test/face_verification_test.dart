import 'package:flutter_test/flutter_test.dart';
import 'package:intellilog_2/services/face_detector_helper.dart';

void main() {
  group('FaceDetectorHelper Tests', () {
    test('calculateDistance should return 0.0 for identical embeddings', () {
      final List<double> emb1 = [0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8];
      final List<double> emb2 = [0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8];
      
      final distance = FaceDetectorHelper.calculateDistance(emb1, emb2);
      expect(distance, closeTo(0.0, 0.0001));
    });

    test('calculateDistance should return correct Euclidean distance for different embeddings', () {
      final List<double> emb1 = [0.0, 0.0, 0.0];
      final List<double> emb2 = [3.0, 4.0, 0.0]; // distance is sqrt(3^2 + 4^2 + 0^2) = sqrt(25) = 5.0
      
      final distance = FaceDetectorHelper.calculateDistance(emb1, emb2);
      expect(distance, closeTo(5.0, 0.0001));
    });

    test('calculateDistance should return 999.0 for invalid size embeddings', () {
      final List<double> emb1 = [0.1, 0.2];
      final List<double> emb2 = [0.1, 0.2, 0.3];
      
      final distance = FaceDetectorHelper.calculateDistance(emb1, emb2);
      expect(distance, equals(999.0));
    });

    test('calculateSimilarity should return 100.0 for 0.0 distance', () {
      final similarity = FaceDetectorHelper.calculateSimilarity(0.0);
      expect(similarity, equals(100.0));
    });

    test('calculateSimilarity should return 0.0 for distances >= 0.25 (threshold)', () {
      final sim1 = FaceDetectorHelper.calculateSimilarity(0.25);
      final sim2 = FaceDetectorHelper.calculateSimilarity(0.5);
      
      expect(sim1, equals(0.0));
      expect(sim2, equals(0.0));
    });

    test('calculateSimilarity should return 60.0 similarity for 0.10 distance', () {
      // 1.0 - (0.10 / 0.25) = 1.0 - 0.4 = 0.6 => 60.0%
      final similarity = FaceDetectorHelper.calculateSimilarity(0.10);
      expect(similarity, closeTo(60.0, 0.0001));
    });
  });
}
