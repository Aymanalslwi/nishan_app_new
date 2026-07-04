import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flame/components.dart';
import 'package:flame_forge2d/flame_forge2d.dart';

/// نوع من الدوال المسترجعة عند تسجيل هدف
typedef GoalCallback = void Function(bool isLeftGoal);

/// المكون الفيزيائي الأساسي للمرمى (GoalComponent)
/// يحتوي على الأجسام الصلبة والحدود الفيزيائية للمرمى (العارضة، القائم الأمامي، الجدار الخلفي، والسقف)
class GoalComponent extends Component with HasGameRef<Forge2DGame> {
  final Vector2 position; // الزاوية الخلفية السفلية للمرمى (بالمتر)
  final double width;     // عمق المرمى (بالمتر)
  final double height;    // ارتفاع المرمى (بالمتر)
  final bool isLeft;      // هل هو المرمى الأيسر أم الأيمن
  final GoalCallback onGoalScored;

  late final GoalBackgroundComponent background;
  late final GoalForegroundComponent foreground;
  late final GoalSensorComponent sensor;
  late final GoalSolidStructure solidStructure;

  GoalComponent({
    required this.position,
    required this.width,
    required this.height,
    required this.isLeft,
    required this.onGoalScored,
  });

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    // 1. إضافة المكون البصري للخلفية (Priority منخفض)
    background = GoalBackgroundComponent(
      position: position,
      width: width,
      height: height,
      isLeft: isLeft,
    );
    gameRef.add(background);

    // 2. إضافة الأجسام الفيزيائية الصلبة للمرمى
    solidStructure = GoalSolidStructure(
      position: position,
      width: width,
      height: height,
      isLeft: isLeft,
    );
    gameRef.add(solidStructure);

    // 3. إضافة مستشعر الأهداف خلف خط المرمى
    final sensorWidth = 0.15;
    final sensorHeight = height - 0.3;
    final postRadius = 0.18;
    final sensorX = isLeft
        ? position.x + width - (sensorWidth / 2) - postRadius
        : position.x - width + (sensorWidth / 2) + postRadius;
    final sensorY = position.y - (height / 2);

    sensor = GoalSensorComponent(
      center: Vector2(sensorX, sensorY),
      width: sensorWidth,
      height: sensorHeight,
      onGoal: () => onGoalScored(isLeft),
    );
    gameRef.add(sensor);

    // 4. إضافة المكون البصري الأمامي (Priority مرتفع)
    foreground = GoalForegroundComponent(
      position: position,
      width: width,
      height: height,
      isLeft: isLeft,
    );
    gameRef.add(foreground);
  }

  @override
  void onRemove() {
    background.removeFromParent();
    solidStructure.removeFromParent();
    sensor.removeFromParent();
    foreground.removeFromParent();
    super.onRemove();
  }
}

/// هيكل الأجسام الصلبة للمرمى (العارضة والقائم الأمامي والجدران)
class GoalSolidStructure extends BodyComponent {
  final Vector2 position;
  final double width;
  final double height;
  final bool isLeft;

  GoalSolidStructure({
    required this.position,
    required this.width,
    required this.height,
    required this.isLeft,
  }) : super(renderBody: false); // لا نرسم الجسد الفيزيائي هنا، بل نعتمد على المكونات البصرية

  @override
  Body createBody() {
    final bodyDef = BodyDef(
      position: Vector2.zero(),
      type: BodyType.static,
    );
    final body = world.createBody(bodyDef);

    // أ. العارضة العلوية (Top Crossbar) - ارتداد عالٍ
    final crossbarRadius = 0.15; // 15 سم نصف القطر
    final crossbarPos = isLeft
        ? Vector2(position.x + width - crossbarRadius, position.y - height + crossbarRadius)
        : Vector2(position.x - width + crossbarRadius, position.y - height + crossbarRadius);

    final crossbarShape = CircleShape()..radius = crossbarRadius;
    crossbarShape.position.setFrom(crossbarPos);

    final crossbarFixtureDef = FixtureDef(crossbarShape)
      ..restitution = 0.6 // ارتداد عالٍ كما هو مطلوب
      ..friction = 0.2;
    body.createFixture(crossbarFixtureDef);

    // ب. القائم الأمامي الأرضي (Front Post Base) - ارتداد منخفض
    final postRadius = 0.18; // 18 سم
    final postPos = isLeft
        ? Vector2(position.x + width - postRadius, position.y - postRadius)
        : Vector2(position.x - width + postRadius, position.y - postRadius);

    final postShape = CircleShape()..radius = postRadius;
    postShape.position.setFrom(postPos);

    final postFixtureDef = FixtureDef(postShape)
      ..restitution = 0.1 // ارتداد منخفض للاستقرار
      ..friction = 0.4;
    body.createFixture(postFixtureDef);

    // ج. الجدار الخلفي (Back Wall) لمنع خروج الكرة
    final backWallShape = EdgeShape();
    backWallShape.set(
      position,
      Vector2(position.x, position.y - height),
    );
    body.createFixture(FixtureDef(backWallShape)..restitution = 0.2);

    // د. سقف المرمى الصلب (Goal Roof)
    final roofShape = EdgeShape();
    roofShape.set(
      Vector2(position.x, position.y - height),
      isLeft
          ? Vector2(position.x + width - crossbarRadius * 2, position.y - height)
          : Vector2(position.x - width + crossbarRadius * 2, position.y - height),
    );
    body.createFixture(FixtureDef(roofShape)..restitution = 0.2);

    return body;
  }
}

/// مستشعر الأهداف الفيزيائي (Goal Sensor Component)
class GoalSensorComponent extends BodyComponent with ContactCallbacks {
  final Vector2 center;
  final double width;
  final double height;
  final VoidCallback onGoal;

  GoalSensorComponent({
    required this.center,
    required this.width,
    required this.height,
    required this.onGoal,
  }) : super(renderBody: false);

  @override
  Body createBody() {
    final bodyDef = BodyDef(
      position: center,
      type: BodyType.static,
    );
    final body = world.createBody(bodyDef);

    final shape = PolygonShape()
      ..setAsBox(width / 2, height / 2, Vector2.zero(), 0);

    final fixtureDef = FixtureDef(shape)
      ..isSensor = true; // تعيينه كمستشعر لا يمنع الحركة ولكنه يكتشف التلامس

    body.createFixture(fixtureDef);
    return body;
  }

  @override
  void beginContact(Object other, Contact contact) {
    super.beginContact(other, contact);
    
    // التحقق من أن الجسم المتصادم هو الكرة (BallComponent)
    final otherName = other.runtimeType.toString().toLowerCase();
    if (otherName.contains('ball') || otherName.contains('soccerball')) {
      onGoal();
    }
  }
}

/// المكون البصري لخلفية المرمى والشبكة (Priority منخفض)
class GoalBackgroundComponent extends PositionComponent {
  final Vector2 position;
  final double width;
  final double height;
  final bool isLeft;

  GoalBackgroundComponent({
    required this.position,
    required this.width,
    required this.height,
    required this.isLeft,
  }) : super(priority: 1); // خلف اللاعب والكرة

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    final openL = isLeft ? position.x : position.x - width;
    final openR = isLeft ? position.x + width : position.x;
    final topY = position.y - height;
    final botY = position.y;

    // 1. رسم تجويف المرمى المظلم (الغرفة الداخلية للمرمى)
    canvas.drawRect(
      Rect.fromLTRB(openL, topY, openR, botY),
      Paint()..color = const Color(0xFF070B12),
    );

    // 2. تظليل العمق ثلاثي الأبعاد (Depth Shadow)
    final startOffset = Offset(isLeft ? openL : openR, topY);
    final endOffset = Offset(isLeft ? openR : openL, topY);
    canvas.drawRect(
      Rect.fromLTRB(openL, topY, openR, botY),
      Paint()
        ..shader = ui.Gradient.linear(
          startOffset,
          endOffset,
          [Colors.black.withValues(alpha: 0.65), Colors.transparent],
        ),
    );

    // 3. رسم الشبكة المنظورية المائلة (Perspective Net) بـ Path
    // شفافية 0.40 لعمق بصري رائع
    final netPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.40)
      ..strokeWidth = 0.02 // سمك خط الشبكة بالمتر
      ..style = PaintingStyle.stroke
      ..isAntiAlias = true;

    const cellCountX = 8;
    const cellCountY = 6;
    final cw = width / cellCountX;
    final ch = height / cellCountY;

    // أ. رسم الخطوط الأفقية للشبكة
    for (int i = 0; i <= cellCountY; i++) {
      final y = topY + i * ch;
      canvas.drawLine(
        Offset(position.x, y),
        Offset(isLeft ? position.x + width : position.x - width, y),
        netPaint,
      );
    }

    // ب. رسم الخطوط الرأسية للشبكة
    for (int i = 0; i <= cellCountX; i++) {
      final x = isLeft ? position.x + i * cw : position.x - i * cw;
      canvas.drawLine(
        Offset(x, topY),
        Offset(x, botY),
        netPaint,
      );
    }

    // 4. القائم الخلفي الداخلي الداكن
    final postWidth = 0.15;
    canvas.drawRect(
      Rect.fromLTRB(
        isLeft ? position.x : position.x - postWidth,
        topY - postWidth,
        isLeft ? position.x + postWidth : position.x,
        botY,
      ),
      Paint()..color = const Color(0xFF1E2836)..isAntiAlias = true,
    );
  }
}

/// المكون البصري لقوائم المرمى الأمامية والعارضة (Priority مرتفع)
class GoalForegroundComponent extends PositionComponent {
  final Vector2 position;
  final double width;
  final double height;
  final bool isLeft;

  GoalForegroundComponent({
    required this.position,
    required this.width,
    required this.height,
    required this.isLeft,
  }) : super(priority: 10); // أعلى من اللاعب والكرة (Priority مرتفع)

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    final frontX = isLeft ? position.x + width : position.x - width;
    final backX = position.x;
    final topY = position.y - height;
    final botY = position.y;

    final postWidth = 0.15; // سمك الأعمدة بالمتر
    final depthOffset = 0.22; // إزاحة العمق للرسم ثلاثي الأبعاد (2.5D)

    // 1. الوجه العلوي ثلاثي الأبعاد للعارضة (Perspective Trapezoid)
    final crossbarTopPath = Path();
    if (isLeft) {
      crossbarTopPath
        ..moveTo(backX, topY - postWidth)
        ..lineTo(frontX + postWidth, topY - postWidth)
        ..lineTo(frontX + postWidth + depthOffset, topY - postWidth - depthOffset * 0.55)
        ..lineTo(backX + depthOffset, topY - postWidth - depthOffset * 0.55)
        ..close();
    } else {
      crossbarTopPath
        ..moveTo(backX, topY - postWidth)
        ..lineTo(frontX - postWidth, topY - postWidth)
        ..lineTo(frontX - postWidth - depthOffset, topY - postWidth - depthOffset * 0.55)
        ..lineTo(backX - depthOffset, topY - postWidth - depthOffset * 0.55)
        ..close();
    }

    final topFacePaint = Paint()
      ..color = const Color(0xFFDCDCDC).withValues(alpha: 0.85)
      ..isAntiAlias = true;
    canvas.drawPath(crossbarTopPath, topFacePaint);

    final borderPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.015
      ..isAntiAlias = true;
    canvas.drawPath(crossbarTopPath, borderPaint);

    // 2. الجانب الجانبي ثلاثي الأبعاد للقائم الأمامي
    final sideFacePath = Path();
    if (isLeft) {
      sideFacePath
        ..moveTo(frontX + postWidth, topY - postWidth)
        ..lineTo(frontX + postWidth + depthOffset, topY - postWidth - depthOffset * 0.55)
        ..lineTo(frontX + postWidth + depthOffset, botY)
        ..lineTo(frontX + postWidth, botY)
        ..close();
    } else {
      sideFacePath
        ..moveTo(frontX - postWidth, topY - postWidth)
        ..lineTo(frontX - postWidth - depthOffset, topY - postWidth - depthOffset * 0.55)
        ..lineTo(frontX - postWidth - depthOffset, botY)
        ..lineTo(frontX - postWidth, botY)
        ..close();
    }

    final sideFacePaint = Paint()
      ..color = const Color(0xFFD0D0D0).withValues(alpha: 0.75)
      ..isAntiAlias = true;
    canvas.drawPath(sideFacePath, sideFacePaint);

    // 3. القوائم البيضاء الأمامية والعارضة (رسم صلب)
    final whitePaint = Paint()
      ..color = Colors.white
      ..isAntiAlias = true;

    // العارضة الأفقية
    canvas.drawRect(
      Rect.fromLTRB(
        isLeft ? backX : frontX - postWidth,
        topY - postWidth,
        isLeft ? frontX + postWidth : backX,
        topY,
      ),
      whitePaint,
    );

    // القائم الأمامي الرأسي
    canvas.drawRect(
      Rect.fromLTRB(
        isLeft ? frontX : frontX - postWidth,
        topY - postWidth,
        isLeft ? frontX + postWidth : frontX,
        botY,
      ),
      whitePaint,
    );

    // 4. رسم الخطوط التحذيرية المائلة الصفراء (مثل تصميم Head Ball 2)
    _drawWarningStripes(
      canvas,
      isLeft ? frontX : frontX - postWidth,
      topY - postWidth,
      postWidth,
      botY - topY + postWidth,
    );

    // 5. ظل العارضة السفلي لزيادة الواقعية البصرية
    canvas.drawRect(
      Rect.fromLTRB(
        isLeft ? backX : frontX - postWidth,
        topY,
        isLeft ? frontX + postWidth : backX,
        topY + 0.08,
      ),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.35)
        ..isAntiAlias = true,
    );
  }

  // رسم خطوط صفراء مائلة على القائم الأمامي
  void _drawWarningStripes(Canvas canvas, double x, double y, double w, double h) {
    final stripeHeight = 0.20; // 20 سم للمخطط الواحد
    final count = (h / stripeHeight).ceil();

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(x, y, w, h));

    final stripePaint = Paint()
      ..color = const Color(0xFFFFD54F).withValues(alpha: 0.72) // أصفر فاقع نصف شفاف
      ..isAntiAlias = true;

    for (int i = 0; i < count; i++) {
      if (i.isOdd) {
        canvas.drawRect(
          Rect.fromLTWH(x, y + i * stripeHeight, w, stripeHeight),
          stripePaint,
        );
      }
    }
    canvas.restore();
  }
}
