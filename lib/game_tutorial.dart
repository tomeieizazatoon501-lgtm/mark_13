import 'package:material_ui/material_ui.dart';

class GameTutorialPage extends StatelessWidget {
  const GameTutorialPage({super.key, required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF11191B),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildHeader(),
                        const SizedBox(height: 18),
                        _buildSection(
                          icon: Icons.schedule_rounded,
                          title: 'วงจรการเล่น',
                          child: const Column(
                            children: [
                              _GuideLine(
                                icon: Icons.wb_sunny_rounded,
                                color: Color(0xFFFFC857),
                                title: 'กลางวัน',
                                description:
                                    'มีเวลาจำกัด เก็บทรัพยากรและทำภารกิจเตรียมบ้าน '
                                    'ก่อนภัยพิบัติจะเริ่ม',
                              ),
                              SizedBox(height: 14),
                              _GuideLine(
                                icon: Icons.nightlight_round,
                                color: Color(0xFF8DAAFF),
                                title: 'กลางคืน',
                                description:
                                    'เอาตัวรอดจากภัยพิบัติจนเวลาหมด หาก HP เหลือ 0 '
                                    'จะเริ่มวันปัจจุบันใหม่ได้',
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        _buildSection(
                          icon: Icons.construction_rounded,
                          title: 'เก็บของและซ่อมบ้าน',
                          child: const Column(
                            children: [
                              _GuideLine(
                                icon: Icons.park_rounded,
                                color: Color(0xFF67D6C0),
                                title: 'เก็บไม้',
                                description:
                                    'เข้าใกล้ต้นไม้แล้วแตะค้าง 2 วินาที '
                                    'จะได้ไม้ 1 ชิ้น',
                              ),
                              SizedBox(height: 14),
                              _GuideLine(
                                icon: Icons.landscape_rounded,
                                color: Color(0xFFB7C7D9),
                                title: 'เก็บหิน',
                                description:
                                    'เข้าใกล้ก้อนหินแล้วแตะค้าง 2 วินาที '
                                    'จะได้หิน 1 ก้อน',
                              ),
                              SizedBox(height: 14),
                              _GuideLine(
                                icon: Icons.home_repair_service_rounded,
                                color: Color(0xFFFF8C69),
                                title: 'ซ่อมและเสริมบ้าน',
                                description:
                                    'แตะค้างที่โต๊ะอาหารเพื่อใช้ไม้ 3 ชิ้นเสริมโต๊ะ '
                                    'หรือใช้ไม้ 3 ชิ้นซ่อมจุดที่บ้านเสียหาย',
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        _buildSection(
                          icon: Icons.gamepad_rounded,
                          title: 'การควบคุม',
                          child: const Column(
                            children: [
                              _GuideLine(
                                icon: Icons.control_camera_rounded,
                                color: Color(0xFF67D6C0),
                                title: 'เดิน',
                                description:
                                    'ลากจอยสติ๊กมุมซ้ายล่างได้ 360 องศา '
                                    'หรือใช้ WASD/ปุ่มลูกศรบนคีย์บอร์ด',
                              ),
                              SizedBox(height: 14),
                              _GuideLine(
                                icon: Icons.touch_app_rounded,
                                color: Color(0xFFFF8C69),
                                title: 'แตะค้าง',
                                description:
                                    'แตะวัตถุเป้าหมายโดยตรงประมาณ 2 วินาที '
                                    'ดูแถบโหลดให้เต็มก่อนปล่อยมือ',
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: FilledButton.icon(
                    key: const Key('tutorial-start-button'),
                    onPressed: onStart,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('เข้าใจแล้ว เริ่มวันที่ 1'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFE53935),
                      foregroundColor: Colors.white,
                      textStyle: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Color(0xFF263B38), Color(0xFF202629)],
        ),
        border: Border.all(color: const Color(0xFF415752)),
      ),
      child: const Row(
        children: [
          Icon(
            Icons.health_and_safety_rounded,
            color: Color(0xFF72E0B8),
            size: 38,
          ),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'คู่มือเอาชีวิตรอด',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'เรียนรู้การควบคุม เก็บทรัพยากร และซ่อมแซมบ้าน',
                  style: TextStyle(
                    color: Color(0xFFC3D1CC),
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSection({
    required IconData icon,
    required String title,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF20292B),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF354346)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: const Color(0xFF83DDBB), size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _GuideLine extends StatelessWidget {
  const _GuideLine({
    required this.icon,
    required this.color,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                description,
                style: const TextStyle(
                  color: Color(0xFFB8C2C2),
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
