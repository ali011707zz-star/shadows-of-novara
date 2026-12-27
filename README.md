# ظلال نوفارا — Shadows of Novara (v0.8.1)

مستودع مستقل تمامًا للعبة **ظلال نوفارا** مبني بـ **Godot 4.7.2-stable** لمنصة Android (`Jolt Physics` + `Mobile Vulkan` مع fallback لـ `OpenGL ES 3`).

## أبرز ما يحتويه الإصدار `v0.8.1`
- **حركة بشرية طبيعية ومحاذاة تشريحية للكفوف والأصابع (`PoseHumanizer` + `UalRetargeter`):**
  - استخراج اتجاه الكف الحقيقي من هيكل Rocketbox لضبط المعصم واتجاه راحة اليد للداخل في كل الحركات (`Walk`، `Jog`، `Sprint`، `Jump`، `Driving`).
  - انثناء إجرائي طبيعي للأصابع (`Finger0..4`) لكل حركة (استرخاء في المشي، شبه قبضة رياضية في الركض والقفز، قبضة مقود في القيادة) دون أيدٍ مسطحة.
  - قفز وهبوط غير متماثلين وطبيعيين مع امتصاص الركبتين حتى أثناء الحركة للأمام، وإيقاع مشي/ركض متزن بلا انزلاق.
- **قيادة واقعية متوازنة بالميلان والدوران (`RaycastVehicle` + `VehicleDrivetrain`):**
  - توجيه **Ackermann** (زاوية العجلة الداخلية أكبر من الخارجية) ومنحنى تماسك تدريجي ناعم (`tanh`) دون انزلاق مفاجئ.
  - تعليق معاير يمنح ميلان جسم واقعي وواضح (`3°–6°`) في المنعطفات مع ثبات تام ضد الانقلاب، وناقل حركة أوتوماتيكي 5 سرعات (`D1`–`D5` + `R`) بتسارع متوازن حتى `132 كم/س`، وكاميرا قيادة بزاوية استباقية ناعمة.
- **ركوب ونزول سلس من السيارة (`PlayerController`):**
  - التفاف ذكي حول الرفرف عند الاقتراب من الأمام أو الخلف، فتح باب مفصلي متزامن مع انحناء الرأس تحت السقف، انزلاق ناعم من مقعد الراكب للسائق عند الدخول يميناً، وتثبيت فوري للقدمين على ارتفاع الأرض الحقيقي مع تحرير الحركة فور ملامسة الأرض.
- **واجهة أزرار لمس احترافية (`HudIconButton` + `RpmGauge`):**
  - أزرار زجاجية داكنة شفافة بأيقونات متجهية مرسومة بدقة عالية مع استجابة نابضية وتوزيع مريح للإبهامين، ودواسات بنزين وفرامل واقعية، و**عداد RPM دائري** بالسرعة والغيار النشط، وعداد `FPS` مصغّر في الزاوية العليا.

## التحميل المباشر لملف الـ APK
- https://github.com/ali011707zz-star/shadows-of-novara/releases/download/latest/ShadowsOfNovara-debug.apk

## Recent Improvements (v0.11.0)
- **Eye-Friendly Anti-Moiré Roads & Calm Ground Design**: Replaced noisy repeating asphalt with a custom Godot 4 anti-moiré smooth charcoal-slate asphalt shader (`eye_friendly_asphalt.gdshader`), non-overlapping zero-z-fighting intersections, muted dashed lane markings, warm stone curbs, glare-free matte sidewalks with anisotropic filtering, and calm Mediterranean base ground.
- **Massive 720m × 720m City Expansion (7 Districts, 18 Drivable Vehicles)**: Nearly 3× larger world adding the Far South Mediterranean Seafront Marina & Corniche, North-West Grand Sports Stadium, Uptown Skyline, East Parkland Campus, and West Suburban Villas with a 2.24 km Outer Ring Highway.
- **Mathematically Exact GPS Minimap + Interactive Tap-to-Pin Full Map & Fast Travel**: Fixed radar projection using exact 2D dot-product basis math (screen-forward = radar UP, true player/vehicle heading arrow), made the minimap tappable to open a full-screen interactive city map where tapping anywhere (or picking any district landmark) drops a 3D Cyan GPS Waypoint with 1-tap Fast Travel (`انتقال سريع`) cleanly snapped to safe ground.

## Recent Improvements (v0.10.0)
- **Live Rotating GPS Minimap Radar**: Hardware-accelerated circular GTA-style radar displaying Novara's 440m road network, Central Park, Salim's Garage, all live vehicles (with flashing red/blue Police Pursuit blips), pedestrians, and pulsing golden mission waypoints.
- **Walking Citizens & Dynamic Day/Night Cycle**: 8 animated Microsoft Rocketbox citizens patrolling Novara's sidewalks with varied outfits & panic-flee AI, paired with a full 24-hour Mediterranean Day/Night lighting cycle (plus 1-tap Sun/Moon clock toggle) that automatically lights building windows and vehicle headlights at night.
- **1–5 Star Police Wanted System & Active Pursuit AI**: Hijacking Police or traffic cars or hitting pedestrians raises Wanted Stars, dispatching patrolling Police Cruisers in active high-speed pursuit with flashing beacons, heat decay escape rewards (`+$150`), and Busted bail logic.
- **Vehicle Damage, Hood Smoke & Salim's Garage Repair Bay**: High-speed collisions damage vehicle HP, trigger rising hood smoke/engine sparks, stall destroyed engines, and auto-repair for free upon entering Salim's Garage forecourt.
- **Arabic Story Missions, Salim Dialogue & Save/Economy System**: 3 progressive Arabic story missions + repeatable free-roam courier jobs with glowing 3D golden checkpoint beacons, cash rewards, and JSON save persistence (`user://novara_save.json`).

## Recent Improvements (v0.9.0)
- **Expanded 440m × 440m Multi-District City of Novara**: Expanded the realistic Poly Haven 1K PBR city across 5 distinct districts — Old Town & Salim's Garage (Center), North Downtown Financial Skyline (22m–48m towers), West Mediterranean Residential Quarter, East Grand Central Park & Promenade, and South Industrial Freight Yard with twin stunt ramps — encircled by a continuous 1.36 km Outer Ring Highway.
- **14 Drivable Vehicles Across All 5 Archetypes**: Zero static prop cars! Every car in Novara — Hatchback (`novara_hatch.glb`), Executive Sedan (`sedan.glb` with 4 spinning/steering wheels & steering wheel), Police Cruiser (flashing red/blue roof beacons & pursuit tune), Classic V8 Muscle (high-torque drift tune), and City Taxi — is a full `RaycastVehicle` with distinct handling, colors, and Arabic interaction prompts.
- **Live City Traffic AI & Instant Boarding**: 7 live AI-driven `RaycastVehicle` traffic cars patrol the Inner Boulevard, Old Town Main Street, and Outer Ring Highway with pure-pursuit lane following and automatic player/obstacle braking. Approach ANY parked or moving car and tap Enter Car to halt AI and take the wheel seamlessly.

## Recent Improvements (v0.8.1)
- **Grounded GEVP-Inspired Vehicle Physics**: Eliminated 2-wheelie cornering tipping via integrated per-axle anti-roll inside spring forces, controlled roll-center lateral grip, outward sprung-mass body lean (~5.6° max while all 4 tires stay 100% planted), and realistic progressive hatchback acceleration (0–33 km/h in 3s, 5-speed automatic).
- **Roof-Clearance Car Entry & Exit**: Aligned door/seat waypoints to measured `novara_hatch.glb` door opening (`z=+0.04`) and steering wheel (`dist=0.02m`), with multi-bone spine/head bow and Bezier doorway duck keeping the skull strictly below the `1.63m` roofline.
- **Natural Sprint, Jump & Brisk Walk**: Un-hunched UAL1 Sprint spine across all upper-body bones, recentered symmetric runner arm swing, compact natural Jump hands/arms beside waist, and brisk `2.28 m/s` walk speed.
