import 'package:flutter/material.dart';

class DormoraWordmark extends StatelessWidget {
  const DormoraWordmark({super.key});
  @override
  Widget build(BuildContext context) => const Row(
    children: [
      DormoraMark(),
      SizedBox(width: 5),
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'Dormora',
            style: TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w800,
              letterSpacing: -1,
            ),
          ),
        ),
      ),
    ],
  );
}

class DormoraMark extends StatelessWidget {
  const DormoraMark({super.key, this.size = 32});
  final double size;
  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _HousePainter(
      Theme.of(context).brightness == Brightness.dark
          ? const Color(0xff58dbb8)
          : const Color(0xff087260),
    ),
  );
}

// Adapted from lucide-react's House paths in the web header.
// ISC License
//
// Copyright (c) 2026 Lucide Icons and Contributors
//
// Permission to use, copy, modify, and/or distribute this software for any
// purpose with or without fee is hereby granted, provided that the above
// copyright notice and this permission notice appear in all copies.
//
// THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
// WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
// MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
// ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
// WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
// ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
// OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
class _HousePainter extends CustomPainter {
  const _HousePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    const corner = Radius.circular(2);
    const door = Radius.circular(1);
    final house = Path()
      ..moveTo(15, 21)
      ..lineTo(15, 13)
      ..arcToPoint(const Offset(14, 12), radius: door, clockwise: false)
      ..lineTo(10, 12)
      ..arcToPoint(const Offset(9, 13), radius: door, clockwise: false)
      ..lineTo(9, 21)
      ..moveTo(3, 10)
      ..arcToPoint(const Offset(3.709, 8.472), radius: corner)
      ..lineTo(10.709, 2.472)
      ..arcToPoint(const Offset(13.291, 2.472), radius: corner)
      ..lineTo(20.291, 8.472)
      ..arcToPoint(const Offset(21, 10), radius: corner)
      ..lineTo(21, 19)
      ..arcToPoint(const Offset(19, 21), radius: corner)
      ..lineTo(5, 21)
      ..arcToPoint(const Offset(3, 19), radius: corner)
      ..close();
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    canvas.drawPath(house, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HousePainter oldDelegate) => oldDelegate.color != color;
}
