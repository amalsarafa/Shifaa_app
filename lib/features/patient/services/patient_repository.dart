// lib/features/patient/services/patient_repository.dart
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:my_first_app/features/patient/services/address_model.dart';

class Patient {
  final String id; // لاحقاً: uid من Firebase Auth
  final String name;
  final String phone;
  final String? email;
  final String? gender; // 'ذكر' أو 'أنثى'
  final DateTime? birthDate;
  final String? photo; // حالياً مسار صورة من الجهاز، ولاحقاً رابط من Supabase
  final List<Address> addresses;
  final int defaultAddressIndex;
  /// ظهرت نافذة السجل الطبي عند أول حجز (users/{uid}.medicalPromptSeen)
  final bool medicalPromptSeen;

  const Patient({
    required this.id,
    required this.name,
    required this.phone,
    this.email,
    this.gender,
    this.birthDate,
    this.photo,
    required this.addresses,
    this.defaultAddressIndex = 0,
    this.medicalPromptSeen = false,
  });

  /// الاسم الأول للترحيب: "عمر خالد" ← "عمر"
  String get firstName {
    final parts = name.trim().split(' ');
    return parts.isEmpty ? '' : parts.first;
  }

  /// العنوان الافتراضي، ويظهر في الرئيسية والحجز
  Address get address => addresses[defaultAddressIndex];

  bool get hasAddress => addresses.isNotEmpty;

  static const _months = <String>[
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];

  /// "12 مارس 1990"
  static String formatDate(DateTime d) =>
      '${d.day} ${_months[d.month - 1]} ${d.year}';

  String? get birthDateText =>
      birthDate == null ? null : formatDate(birthDate!);

  // ───── للتحويل من وإلى قاعدة البيانات ─────
  Map<String, dynamic> toMap() => {
        'name': name,
        'phone': phone,
        'email': email,
        'gender': gender,
        'birthDate': birthDate?.toIso8601String(),
        'photo': photo,
        'defaultAddressIndex': defaultAddressIndex,
      };

  factory Patient.fromMap(
    String id,
    Map<String, dynamic> map, {
    List<Address> addresses = const [],
  }) {
    return Patient(
      id: id,
      name: map['name'] ?? '',
      phone: map['phone'] ?? '',
      email: map['email'],
      gender: map['gender'],
      birthDate: map['birthDate'] == null
          ? null
          : DateTime.tryParse(map['birthDate']),
      photo: map['photo'],
      addresses: addresses,
      defaultAddressIndex: map['defaultAddressIndex'] ?? 0,
      medicalPromptSeen: map['medicalPromptSeen'] == true,
    );
  }
}

/// بيانات المريض الحالي. حالياً وهمية، ولاحقاً تأتي من Firebase بعد تسجيل الدخول.
class PatientRepository {
  PatientRepository._();

  /// أقصى عدد للعناوين المحفوظة
  static const int maxAddresses = 2;

  static const Patient _empty = Patient(
    id: '',
    name: '',
    phone: '',
    addresses: [],
  );

  static final ValueNotifier<Patient> current =
      ValueNotifier<Patient>(_empty);

  /// يقرأ بيانات المريض من Firestore (يُرمى الخطأ عند انقطاع الاتصال)
  static Future<void> load() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final snap = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();
    final data = snap.data() ?? {};
    final p = Patient.fromMap(user.uid, data);

    // إصلاح ذاتي: رقم Auth تغيّر لكن حفظه في Firestore فشل سابقًا
    final authPhone = user.phoneNumber ?? '';
    if (authPhone.isNotEmpty && authPhone != data['phone']) {
      try {
        await _userRef(user.uid).update({'phone': authPhone});
      } catch (e) {
        debugPrint('load phone sync error: $e');
      }
    }

    // العناوين من users/{uid}/addresses بترتيب الإضافة
    final addrSnap = await _addressesRef(user.uid).orderBy('order').get();
    final addresses = [
      for (final d in addrSnap.docs) Address.fromMap(d.id, d.data()),
    ];
    final defaultId = data['defaultAddressId'] as String?;
    final defIndex = addresses.indexWhere((a) => a.id == defaultId);

    current.value = Patient(
      id: p.id,
      name: p.name,
      phone: _displayPhone(
        authPhone.isNotEmpty ? authPhone : (data['phone'] ?? ''),
      ),
      email: p.email,
      gender: p.gender,
      birthDate: p.birthDate,
      photo: current.value.photo,
      addresses: List.unmodifiable(addresses),
      defaultAddressIndex: defIndex < 0 ? 0 : defIndex,
      medicalPromptSeen: p.medicalPromptSeen,
    );
  }

  /// عند تسجيل الخروج أو حذف الحساب
  static void reset() => current.value = _empty;

  /// "+970591234567" ← "+970 59 123 4567"
  static String _displayPhone(String e164) {
    var d = e164.replaceAll(RegExp(r'\D'), '');
    if (d.startsWith('970') || d.startsWith('972')) d = d.substring(3);
    if (d.startsWith('0')) d = d.substring(1);
    return d.length == 9 ? formatPhone(d) : e164;
  }

  // ───────────────────────── المعلومات الشخصية ─────────────────────────
  static Future<void> updateInfo({
    required String name,
    String? email,
    String? gender,
    DateTime? birthDate,
  }) async {
    final p = current.value;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw StateError('no signed-in user');

    await FirebaseFirestore.instance.collection('users').doc(uid).update({
      'name': name,
      'email': email,
      'gender': gender,
      'birthDate': birthDate?.toIso8601String(),
    });

    current.value = Patient(
      id: p.id,
      name: name,
      phone: p.phone,
      email: email,
      gender: gender,
      birthDate: birthDate,
      photo: p.photo,
      addresses: p.addresses,
      defaultAddressIndex: p.defaultAddressIndex,
      medicalPromptSeen: p.medicalPromptSeen,
    );
  }

  /// تغيير الصورة الشخصية (null = حذف الصورة)
  static Future<void> updatePhoto(String? path) async {
    final p = current.value;
    // 🔥 لاحقاً: رفع الصورة إلى Supabase Storage وحفظ رابطها
    current.value = Patient(
      id: p.id,
      name: p.name,
      phone: p.phone,
      email: p.email,
      gender: p.gender,
      birthDate: p.birthDate,
      photo: path,
      addresses: p.addresses,
      defaultAddressIndex: p.defaultAddressIndex,
      medicalPromptSeen: p.medicalPromptSeen,
    );
  }
    /// تغيير رقم الهاتف، بعد التحقق من الرقم الجديد بالكود
  static Future<void> updatePhone(String phone) async {
    final p = current.value;
    current.value = Patient(
      id: p.id,
      name: p.name,
      phone: phone,
      email: p.email,
      gender: p.gender,
      birthDate: p.birthDate,
      photo: p.photo,
      addresses: p.addresses,
      defaultAddressIndex: p.defaultAddressIndex,
      medicalPromptSeen: p.medicalPromptSeen,
    );
  }

  /// نافذة السجل الطبي ظهرت (Firestore أولًا، والمحلي بعد النجاح)
  static Future<void> markMedicalPromptSeen() async {
    final uid = _uid;
    await _userRef(uid).update({'medicalPromptSeen': true});
    final p = current.value;
    current.value = Patient(
      id: p.id,
      name: p.name,
      phone: p.phone,
      email: p.email,
      gender: p.gender,
      birthDate: p.birthDate,
      photo: p.photo,
      addresses: p.addresses,
      defaultAddressIndex: p.defaultAddressIndex,
      medicalPromptSeen: true,
    );
  }

  /// "591234567" ← "+970 59 123 4567"
  static String formatPhone(String digits) =>
      '+970 ${digits.substring(0, 2)} ${digits.substring(2, 5)} ${digits.substring(5)}';

  // ───────────────────────── العناوين ─────────────────────────
  static String get _uid {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw StateError('no signed-in user');
    return uid;
  }

  static DocumentReference<Map<String, dynamic>> _userRef(String uid) =>
      FirebaseFirestore.instance.collection('users').doc(uid);

  static CollectionReference<Map<String, dynamic>> _addressesRef(
    String uid,
  ) =>
      _userRef(uid).collection('addresses');

  static Future<void> _saveDefaultId(String uid, String addressId) =>
      _userRef(uid).update({'defaultAddressId': addressId});

  static void _setAddresses(List<Address> addresses, int defaultIndex) {
    final p = current.value;
    current.value = Patient(
      id: p.id,
      name: p.name,
      phone: p.phone,
      email: p.email,
      gender: p.gender,
      birthDate: p.birthDate,
      photo: p.photo,
      addresses: List.unmodifiable(addresses),
      defaultAddressIndex: defaultIndex,
      medicalPromptSeen: p.medicalPromptSeen,
    );
  }

  static Future<void> addAddress(
    Address address, {
    bool makeDefault = false,
  }) async {
    final p = current.value;
    if (p.addresses.length >= maxAddresses) return;
    final list = [...p.addresses, address];
    final isFirst = list.length == 1;

    // Firestore أولًا، والمحلي بعد النجاح فقط
    final uid = _uid;
    // كتابة واحدة: إما تنجح الاثنتان أو لا شيء
    final batch = FirebaseFirestore.instance.batch();
    batch.set(_addressesRef(uid).doc(address.id), {
      ...address.toMap(),
      'order': DateTime.now().millisecondsSinceEpoch,
    });
    if (makeDefault || isFirst) {
      batch.update(_userRef(uid), {'defaultAddressId': address.id});
    }
    await batch.commit();

    _setAddresses(
      list,
      (makeDefault || isFirst) ? list.length - 1 : p.defaultAddressIndex,
    );
  }

  static Future<void> updateAddress(
    int index,
    Address address, {
    bool makeDefault = false,
  }) async {
    final p = current.value;
    final uid = _uid;
    // بدون تغيير order
    await _addressesRef(uid).doc(address.id).update(address.toMap());
    if (makeDefault) await _saveDefaultId(uid, address.id);

    final list = [...p.addresses];
    list[index] = address;
    _setAddresses(list, makeDefault ? index : p.defaultAddressIndex);
  }

  static Future<void> deleteAddress(int index) async {
    final p = current.value;
    if (p.addresses.length <= 1) return; // لا نحذف العنوان الوحيد
    final list = [...p.addresses]..removeAt(index);
    var def = p.defaultAddressIndex;
    if (index == def) {
      def = 0;
    } else if (index < def) {
      def--;
    }

    final uid = _uid;
    // كتابة واحدة: إما تنجح الاثنتان أو لا شيء
    final batch = FirebaseFirestore.instance.batch();
    batch.delete(_addressesRef(uid).doc(p.addresses[index].id));
    // المحذوف كان الافتراضي ← أول عنوان متبقٍ يصير الافتراضي
    if (index == p.defaultAddressIndex) {
      batch.update(_userRef(uid), {'defaultAddressId': list.first.id});
    }
    await batch.commit();

    _setAddresses(list, def);
  }

  static Future<void> setDefaultAddress(int index) async {
    final list = [...current.value.addresses];
    await _saveDefaultId(_uid, list[index].id);
    _setAddresses(list, index);
  }
}