// lib/features/patient/services/medical_record_repository.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class Medication {
  final String name; // ميتفورمين
  final String dose; // 500 ملغ
  final String frequency; // مرتين يومياً
  final String? timing; // بعد الأكل (اختياري)

  const Medication({
    required this.name,
    required this.dose,
    required this.frequency,
    this.timing,
  });

  /// "ميتفورمين 500 ملغ"
  String get title => dose.trim().isEmpty ? name : '$name $dose';

  /// "مرتين يومياً بعد الأكل"
  String get schedule =>
      (timing == null || timing!.isEmpty) ? frequency : '$frequency $timing';

  Map<String, dynamic> toMap() => {
        'name': name,
        'dose': dose,
        'frequency': frequency,
        'timing': timing,
      };

  factory Medication.fromMap(Map<String, dynamic> map) => Medication(
        name: map['name'] ?? '',
        dose: map['dose'] ?? '',
        frequency: map['frequency'] ?? '',
        timing: map['timing'],
      );
}

class EmergencyContact {
  final String name;
  final String relation;
  final String phone;

  const EmergencyContact({
    required this.name,
    required this.relation,
    required this.phone,
  });

  Map<String, dynamic> toMap() => {
        'name': name,
        'relation': relation,
        'phone': phone,
      };

  factory EmergencyContact.fromMap(Map<String, dynamic> map) =>
      EmergencyContact(
        name: map['name'] ?? '',
        relation: map['relation'] ?? '',
        phone: map['phone'] ?? '',
      );
}

class MedicalRecord {
  final String? bloodType;
  final int? heightCm;
  final int? weightKg;
  final List<String> chronicDiseases;
  final List<String> allergies;
  final List<Medication> medications;
  final EmergencyContact? emergencyContact;

  const MedicalRecord({
    this.bloodType,
    this.heightCm,
    this.weightKg,
    this.chronicDiseases = const [],
    this.allergies = const [],
    this.medications = const [],
    this.emergencyContact,
  });

  /// لا توجد أي معلومة مسجلة
  bool get isEmpty =>
      (bloodType == null || bloodType!.trim().isEmpty) &&
      heightCm == null &&
      weightKg == null &&
      chronicDiseases.isEmpty &&
      allergies.isEmpty &&
      medications.isEmpty &&
      emergencyContact == null;

  Map<String, dynamic> toMap() => {
        'bloodType': bloodType,
        'heightCm': heightCm,
        'weightKg': weightKg,
        'chronicDiseases': chronicDiseases,
        'allergies': allergies,
        'medications': medications.map((m) => m.toMap()).toList(),
        'emergencyContact': emergencyContact?.toMap(),
      };

  factory MedicalRecord.fromMap(Map<String, dynamic> map) => MedicalRecord(
        bloodType: map['bloodType'],
        heightCm: map['heightCm'],
        weightKg: map['weightKg'],
        chronicDiseases: List<String>.from(map['chronicDiseases'] ?? []),
        allergies: List<String>.from(map['allergies'] ?? []),
        medications: (map['medications'] as List? ?? [])
            .map((m) => Medication.fromMap(Map<String, dynamic>.from(m)))
            .toList(),
        emergencyContact: map['emergencyContact'] == null
            ? null
            : EmergencyContact.fromMap(
                Map<String, dynamic>.from(map['emergencyContact']),
              ),
      );
}

/// السجل الطبي للمريض الحالي، من users/{uid}/medicalRecord/main
class MedicalRecordRepository {
  MedicalRecordRepository._();

  static final ValueNotifier<MedicalRecord> current =
      ValueNotifier<MedicalRecord>(const MedicalRecord());

  /// هل قُرئ السجل من Firestore في هذه الجلسة؟ (الحجز يتأكد منه قبل الإرسال)
  static bool loaded = false;

  static DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('medicalRecord')
          .doc('main');

  /// يقرأ السجل (يُرمى الخطأ عند انقطاع الاتصال). لا يوجد مستند ← سجل فارغ
  static Future<void> load() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final snap = await _doc(uid).get();
    final data = snap.data();
    current.value =
        data == null ? const MedicalRecord() : MedicalRecord.fromMap(data);
    loaded = true;
  }

  /// Firestore أولًا، والمحلي بعد النجاح فقط. الخطأ يصل للمستدعي
  static Future<void> save(MedicalRecord record) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw StateError('no signed-in user');
    await _doc(uid).set({
      ...record.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    current.value = record;
  }

  /// عند تسجيل الخروج أو حذف الحساب
  static void reset() {
    current.value = const MedicalRecord();
    loaded = false;
  }
}