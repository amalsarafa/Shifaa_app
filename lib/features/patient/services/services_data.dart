import 'service_models.dart';

// ───────────────────────── الخدمات ─────────────────────────

const nursingServices = [
  ServiceItem(
    title: 'الحقن',
    description: 'حقن آمنة ومعقمة.',
    duration: '15-30 د',
    price: '₪25',
    image: 'assets/images/patient/injections.png',
    availability: 'يومياً',
    longDescription:
        'حقن آمنة ومعقمة تُعطى في المنزل من قبل ممرضين مرخصين: '
        'حقن عضلية ووريدية وإنسولين ولقاحات، مع تعليمات واضحة بعد الزيارة.',
  ),
  ServiceItem(
    title: 'العناية بالجروح',
    description: 'تغيير الضمادات وعلاج الحروق.',
    duration: '30-45 د',
    price: '₪40',
    image: 'assets/images/patient/wound_care.png',
    availability: 'يومياً',
    longDescription:
        'تنظيف الجروح وتغيير الضمادات ومتابعة التئام الحروق '
        'والجروح الجراحية في المنزل، مع إرشادات للعناية بعد الزيارة.',
  ),
  ServiceItem(
    title: 'رعاية كبار السن',
    description: 'رعاية يومية ومرافقة.',
    duration: '30-45 د',
    price: '₪40',
    image: 'assets/images/patient/elderly_care.png',
    availability: 'يومياً',
    longDescription:
        'رعاية يومية ومرافقة لكبار السن تشمل المساعدة في الأدوية '
        'والنظافة الشخصية ومتابعة المؤشرات الحيوية.',
  ),
];

// باقي الأقسام فاضية لحد ما تضيفي خدماتها
const physioServices = <ServiceItem>[];
const labServices = <ServiceItem>[];
const doctorServices = <ServiceItem>[];
