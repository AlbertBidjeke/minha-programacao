import 'package:material_ui/material_ui.dart';

import 'day_sky.dart';
import 'look.dart';

abstract final class AppSpacing {
  static const page = 18.0, gap = 8.0, tap = 48.0;
  static double margin(BuildContext c) =>
      MediaQuery.sizeOf(c).width < 350 ? 12 : page;
}

abstract final class AppRadius {
  static const control = 16.0, panel = 20.0;
  static RoundedRectangleBorder get shape =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(control));
}

abstract final class AppTypography {
  static TextStyle get heading => TextStyle(
    fontFamily: 'DMSerifDisplay',
    color: th.fg,
    fontSize: 31,
    height: 1.18,
    letterSpacing: -.55,
  );
  static TextStyle get section => TextStyle(
    color: th.fg,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    height: 1.35,
    letterSpacing: -.35,
  );
  static TextStyle get title => TextStyle(
    color: th.fg,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.4,
  );
  static TextStyle get detail =>
      TextStyle(color: th.fgSoft, fontSize: 13, height: 1.45);
}

abstract final class AppColors {
  static Color get soft => Color.alphaBlend(
    th.accent.withValues(alpha: th.dark ? .16 : .08),
    th.panelSolid,
  );
  static Color get divider => th.fg.withValues(alpha: .13);
  static Color get done => Color(th.dark ? 0xff92dbb3 : 0xff276947);
  static Color get warning => Color(th.dark ? 0xffffb799 : 0xffa63622);
  static Color marker(Color c) {
    if (th.id == 'ink') return th.accent;
    if (th.dark && c.computeLuminance() < .32) {
      return Color.lerp(c, Colors.white, .48)!;
    }
    return c;
  }
}

Duration motionTime(BuildContext c, [int ms = 220]) =>
    MediaQuery.disableAnimationsOf(c)
    ? Duration.zero
    : Duration(milliseconds: ms);

class AgendaHeader extends StatelessWidget {
  final DateTime now;
  final String title, date;
  final VoidCallback settings;
  final VoidCallback? search, refresh, pick;
  const AgendaHeader({
    super.key,
    required this.now,
    required this.title,
    required this.date,
    required this.settings,
    this.search,
    this.refresh,
    this.pick,
  });
  @override
  Widget build(BuildContext context) {
    final margin = AppSpacing.margin(context);
    final big = MediaQuery.textScalerOf(context).scale(16) > 19;
    final width = MediaQuery.sizeOf(context).width;
    final tools = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (search != null) _tool('Buscar compromissos', Icons.search, search!),
        if (refresh != null)
          _tool('Atualizar agenda', Icons.refresh_rounded, refresh!),
        _tool('Ajustes', Icons.settings_outlined, settings),
      ],
    );
    final text = Text(date, style: AppTypography.detail.copyWith(color: th.fg));
    final label = pick == null
        ? text
        : Tooltip(
            message: 'Ir para uma data',
            child: InkWell(
              onTap: pick,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: text),
                  Icon(Icons.expand_more, size: 17, color: th.fg),
                ],
              ),
            ),
          );
    final heading = Text(title, style: AppTypography.heading);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Stack(
        children: [
          Positioned(
            right: 0,
            bottom: 0,
            width: (width * .65).clamp(168, 300),
            height: big ? 80 : 98,
            child: ShaderMask(
              shaderCallback: (r) => LinearGradient(
                colors: const [Colors.transparent, Colors.white],
                stops: [big ? .32 : .15, .56],
              ).createShader(r),
              blendMode: BlendMode.dstIn,
              child: DaySky(now: now),
            ),
          ),
          if (big)
            Padding(
              padding: EdgeInsets.fromLTRB(margin, 10, margin, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  heading,
                  Row(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  th.bg.first,
                                  th.bg.first.withValues(alpha: 0),
                                ],
                                stops: const [.88, 1],
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.only(right: 16),
                              child: label,
                            ),
                          ),
                        ),
                      ),
                      tools,
                    ],
                  ),
                ],
              ),
            )
          else ...[
            Padding(
              padding: EdgeInsets.fromLTRB(margin, 20, 98, 19),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  heading,
                  const SizedBox(height: 3),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [th.bg.first, th.bg.first.withValues(alpha: 0)],
                        stops: const [.91, 1],
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.only(right: 16),
                      child: label,
                    ),
                  ),
                ],
              ),
            ),
            Positioned(top: 0, right: 0, child: tools),
          ],
        ],
      ),
    );
  }

  Widget _tool(String name, IconData icon, VoidCallback action) => IconButton(
    padding: EdgeInsets.zero,
    tooltip: name,
    onPressed: action,
    icon: CircleAvatar(
      radius: 14,
      backgroundColor: th.panelSolid.withValues(alpha: .91),
      child: Icon(icon, size: 18, color: th.fg),
    ),
  );
}

/// One time column and one axis for events, preparations and the day editor.
class AgendaRow extends StatelessWidget {
  final String time, title;
  final Color color;
  final String? end, place, badge, detail;
  final bool current, conflict;
  final Widget? trailing;
  final VoidCallback? open;
  /// Etiqueta opcional acima do título (ex.: Meu / Dela / A dois).
  final Widget? tag;
  const AgendaRow({
    this.tag,
    super.key,
    required this.time,
    required this.title,
    required this.color,
    this.end,
    this.place,
    this.badge,
    this.detail,
    this.current = false,
    this.conflict = false,
    this.trailing,
    this.open,
  });
  static double clockWidth(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(54).clamp(54, 110);
  static double axis(BuildContext context) => clockWidth(context) + 14;
  @override
  Widget build(BuildContext context) {
    final large = MediaQuery.textScalerOf(context).scale(16) > 20;
    final tone = current ? AppColors.done : th.accent;
    final extra = current ? 'Agora' : badge;
    final message = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (tag != null) Padding(padding: const EdgeInsets.only(bottom: 4), child: tag!),
        Text(title, style: AppTypography.title),
        if (place?.isNotEmpty == true)
          Text(
            place!,
            style: AppTypography.detail,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        if (detail != null) Text(detail!, style: AppTypography.detail),
        if (extra != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: tone.withValues(alpha: .09),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                extra,
                style: AppTypography.detail.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: tone,
                ),
              ),
            ),
          ),
        if (conflict)
          Text(
            'Horários sobrepostos',
            style: AppTypography.detail.copyWith(
              color: AppColors.warning,
              fontWeight: FontWeight.w600,
            ),
          ),
        if (large && trailing != null) trailing!,
      ],
    );
    return Material(
      color: current
          ? Color.alphaBlend(
              AppColors.done.withValues(alpha: .06),
              th.panelSolid,
            )
          : Colors.transparent,
      borderRadius: BorderRadius.circular(AppRadius.control),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.control),
        onTap: open,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: clockWidth(context),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      time,
                      style: AppTypography.title.copyWith(
                        fontSize: 15,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (end != null) Text(end!, style: AppTypography.detail),
                  ],
                ),
              ),
              SizedBox(
                width: 28,
                child: Padding(
                  padding: EdgeInsets.only(
                    top: MediaQuery.textScalerOf(context).scale(6),
                  ),
                  child: Center(
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.marker(color),
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(child: message),
              if (!large && trailing != null) trailing!,
            ],
          ),
        ),
      ),
    );
  }
}
