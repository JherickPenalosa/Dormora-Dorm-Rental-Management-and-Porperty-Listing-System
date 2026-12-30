import 'package:flutter/material.dart';

import '../../core/dormora_mark.dart';

class AuthThemeControl extends InheritedWidget {
  const AuthThemeControl({
    super.key,
    required super.child,
    required this.onTheme,
  });
  final ValueChanged<bool> onTheme;
  @override
  bool updateShouldNotify(AuthThemeControl oldWidget) =>
      oldWidget.onTheme != onTheme;
}

class AuthHeader extends StatelessWidget implements PreferredSizeWidget {
  const AuthHeader({super.key, this.back = false, this.showTheme = true});
  final bool back;
  final bool showTheme;
  @override
  Size get preferredSize => const Size.fromHeight(64);
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final night = colors.brightness == Brightness.dark;
    final control = context
        .dependOnInheritedWidgetOfExactType<AuthThemeControl>();
    return AppBar(
      automaticallyImplyLeading: back,
      centerTitle: false,
      toolbarHeight: 64,
      titleSpacing: back ? 0 : 20,
      title: const DormoraWordmark(),
      actions: [
        if (showTheme && control != null)
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton.outlined(
              tooltip: night ? 'Use light theme' : 'Use dark theme',
              onPressed: () => control.onTheme(!night),
              icon: Icon(
                night ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              ),
            ),
          ),
      ],
    );
  }
}

class AuthArtwork extends StatelessWidget {
  const AuthArtwork({
    super.key,
    required this.image,
    required this.height,
    this.room = false,
  });
  final String image;
  final double height;
  final bool room;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final night = colors.brightness == Brightness.dark;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (room) ...[
              Image.asset(
                'assets/images/dormora-hero-background-${night ? 'dark' : 'light'}.jpg',
                fit: BoxFit.cover,
                excludeFromSemantics: true,
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      colors.surface.withValues(alpha: .04),
                      colors.surface.withValues(alpha: .68),
                    ],
                  ),
                ),
              ),
            ],
            Padding(
              padding: EdgeInsets.all(room ? 10 : 0),
              child: Image.asset(
                'assets/images/$image',
                fit: BoxFit.contain,
                excludeFromSemantics: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AuthNoticeCard extends StatelessWidget {
  const AuthNoticeCard({super.key, required this.title, required this.message});
  final String title, message;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final amber = colors.brightness == Brightness.dark
        ? const Color(0xffffcc80)
        : const Color(0xff864900);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: amber.withValues(alpha: .08),
        border: Border.all(color: amber.withValues(alpha: .25)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: amber),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(fontWeight: FontWeight.w800, color: amber),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(message, style: const TextStyle(height: 1.5)),
        ],
      ),
    );
  }
}

/// Local styling keeps dashboard and account fields independent of the auth forms.
class AuthBackground extends StatelessWidget {
  const AuthBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? const Color(0x0f60cdb1) : const Color(0x17087260);
    final clear = ink.withAlpha(0);
    return Stack(
      fit: StackFit.expand,
      children: [
        if (!MediaQuery.highContrastOf(context))
          IgnorePointer(
            child: RepaintBoundary(
              child: ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: (bounds) => LinearGradient(
                  colors: [ink, clear, clear, ink],
                  stops: const [0, .48, .52, 1],
                ).createShader(bounds),
                child: Image.asset(
                  'assets/images/auth-contours.png',
                  scale: 3,
                  fit: BoxFit.none,
                  alignment: Alignment.topCenter,
                  repeat: ImageRepeat.repeat,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
        SafeArea(child: child),
      ],
    );
  }
}

class AuthFormSurface extends StatelessWidget {
  const AuthFormSurface({
    super.key,
    required this.child,
    this.patterned = false,
  });
  final bool patterned;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    OutlineInputBorder outline(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color, width: width),
        );
    final content = Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540),
        child: child,
      ),
    );
    return Theme(
      data: theme.copyWith(
        inputDecorationTheme: theme.inputDecorationTheme.copyWith(
          filled: true,
          fillColor: colors.brightness == Brightness.dark
              ? colors.surfaceContainerLow
              : Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 17,
          ),
          border: outline(colors.outlineVariant),
          enabledBorder: outline(colors.outlineVariant),
          focusedBorder: outline(colors.primary, 2),
          errorBorder: outline(colors.error),
          focusedErrorBorder: outline(colors.error, 2),
          floatingLabelStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      child: patterned
          ? AuthBackground(child: content)
          : SafeArea(child: content),
    );
  }
}

class AuthActionLabel extends StatelessWidget {
  const AuthActionLabel(this.text, {super.key, required this.busy});
  final String text;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    if (!busy) return Text(text);
    return const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        SizedBox(width: 10),
        Flexible(child: Text('Please wait…')),
      ],
    );
  }
}

class AuthBanner extends StatelessWidget {
  const AuthBanner({
    super.key,
    required this.title,
    this.subtitle,
    this.image = 'login-room.png',
  });
  final String title;
  final String? subtitle;
  final String image;
  @override
  Widget build(BuildContext context) {
    final compact =
        MediaQuery.sizeOf(context).height < 665 ||
        MediaQuery.viewInsetsOf(context).bottom > 0;
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/images/$image',
              fit: BoxFit.cover,
              alignment: const Alignment(0, -.14),
              excludeFromSemantics: true,
            ),
          ),
          Container(
            width: double.infinity,
            alignment: Alignment.bottomLeft,
            constraints: BoxConstraints(minHeight: compact ? 92 : 144),
            padding: EdgeInsets.fromLTRB(18, compact ? 18 : 38, 18, 16),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x49071f1a),
                  Color(0xd5071f1a),
                  Color(0xf0071f1a),
                ],
                stops: [0, .56, 1],
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize:
                          compact || MediaQuery.sizeOf(context).width < 365
                          ? 24
                          : 28,
                      height: 1.15,
                      letterSpacing: -.8,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    subtitle!,
                    style: const TextStyle(color: Colors.white, height: 1.4),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AuthStepIndicator extends StatelessWidget {
  const AuthStepIndicator({super.key, required this.step, required this.total});
  final int step, total;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Text(
          'Step $step of $total',
          style: TextStyle(color: colors.primary, fontWeight: FontWeight.w700),
        ),
        const SizedBox(width: 14),
        for (var i = 0; i < total; i++)
          Expanded(
            child: Container(
              height: 5,
              margin: const EdgeInsets.only(left: 4),
              decoration: BoxDecoration(
                color: i < step
                    ? colors.primary
                    : colors.primary.withValues(alpha: .16),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
      ],
    );
  }
}

class AuthHint extends StatelessWidget {
  const AuthHint(
    this.message, {
    super.key,
    this.error = false,
    this.icon = Icons.shield_outlined,
  });
  final String message;
  final bool error;
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tint = error ? colors.error : colors.primary;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(error ? Icons.error_outline : icon, size: 19, color: tint),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: error ? tint : colors.onSurfaceVariant,
                fontSize: 13,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AuthStatusHeader extends StatelessWidget {
  const AuthStatusHeader(this.title, {super.key, required this.icon});
  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      header: true,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: colors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w800,
                letterSpacing: -.6,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
