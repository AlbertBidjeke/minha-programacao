import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/* ---------------------------------------------------------------------------
   Temas de cores
   --------------------------------------------------------------------------- */
class AppTheme {
  final String id, name;
  final bool dark;
  final List<Color> bg; // fundo (de cima para baixo)
  final Color glow; // brilho no canto superior
  final Color panel; // fundo dos quadros
  final Color accent; // cor de destaque (dourado no tema original)
  final Color onAccent; // texto sobre a cor de destaque
  final Color fg, fgSoft; // textos
  const AppTheme({required this.id, required this.name, required this.dark, required this.bg, required this.glow,
      required this.panel, required this.accent, required this.onAccent, required this.fg, required this.fgSoft});

  Color get accentSoft => accent.withValues(alpha: dark ? .45 : .55);
  Color get fgFaint => fg.withValues(alpha: .28);
  Color get panelSolid => panel.withValues(alpha: 1);
  Color get sheet => dark ? Color.lerp(bg[1], Colors.white, .04)! : const Color(0xFFFFFBF5);
}

const themes = <AppTheme>[
 AppTheme(id:'ink',name:'Alto contraste',dark:true,bg:[Colors.black,Colors.black,Colors.black],glow:Colors.transparent,panel:Color(0xff101010),accent:Color(0xff7fffea),onAccent:Colors.black,fg:Colors.white,fgSoft:Color(0xffeeeeee)),
 AppTheme(id:'lavanda',name:'Lavanda',dark:false,bg:[Color(0xfffffcf9),Color(0xfffffcf9),Color(0xfffffcf9)],glow:Color(0x00e49fdb),panel:Color(0xfffffcf9),accent:Color(0xff792b78),onAccent:Colors.white,fg:Color(0xff3d203d),fgSoft:Color(0xff735f70)),
  AppTheme(id: 'sunset', name: 'Pôr do sol', dark: true,
      bg: [Color(0xFF1A1D2A), Color(0xFF0B1220), Color(0xFF0A0F1A)], glow: Color(0x66FF8C3C),
      panel: Color(0xE60D1420), accent: Color(0xFFD8B25C), onAccent: Color(0xFF1A1405),
      fg: Colors.white, fgSoft: Color(0xFFD5DAE3)),
  AppTheme(id: 'claro', name: 'Claro', dark: false,
      bg: [Color(0xFFFBF6EE), Color(0xFFF5EDE0), Color(0xFFEFE4D3)], glow: Color(0x66F6B36B),
      panel: Color(0xF2FFFFFF), accent: Color(0xFF815611), onAccent: Colors.white,
      fg: Color(0xFF2B2420), fgSoft: Color(0xFF6E645B)),
  AppTheme(id: 'rosa', name: 'Rosa', dark: true,
      bg: [Color(0xFF3A1D2D), Color(0xFF24121D), Color(0xFF170B13)], glow: Color(0x66FF7FA8),
      panel: Color(0xE61F0F18), accent: Color(0xFFF2A7C3), onAccent: Color(0xFF3A1022),
      fg: Colors.white, fgSoft: Color(0xFFEBD5DE)),
  AppTheme(id: 'oceano', name: 'Oceano', dark: true,
      bg: [Color(0xFF0F2438), Color(0xFF0A192A), Color(0xFF07111D)], glow: Color(0x5539B5E0),
      panel: Color(0xE60A1828), accent: Color(0xFF6FC7E8), onAccent: Color(0xFF06202E),
      fg: Colors.white, fgSoft: Color(0xFFD2E2EC)),
  AppTheme(id: 'verde', name: 'Verde', dark: true,
      bg: [Color(0xFF1B2B22), Color(0xFF102019), Color(0xFF0A1611)], glow: Color(0x5590D17A),
      panel: Color(0xE60D1B14), accent: Color(0xFFA9D18E), onAccent: Color(0xFF15260C),
      fg: Colors.white, fgSoft: Color(0xFFD6E4D8)),
];

/* ---------------------------------------------------------------------------
   Preferências de visual (salvas no celular)
   --------------------------------------------------------------------------- */
const defTitle = 'Minha Programação';
const defSubtitle = 'Trabalho, Viagens e Compromissos';
const defTagline = 'Juntos\nem todos\nos planos ♡';
const defQuote = 'Bora viver\ntudo isso\njuntos! ♡';

class Look {
  String themeId = 'lavanda';
  int months = 2; // 1 ou 2 meses na tela
  String title = defTitle, subtitle = defSubtitle, tagline = defTagline, quote = defQuote;
  bool showHero = true, showLegend = true, showSummary = true, showPhrases = true;
  bool vertical = false; // formato da imagem: paisagem ou vertical (Status / Stories)

  AppTheme get theme => themes.firstWhere((t) => t.id == themeId, orElse: () => themes.firstWhere((t)=>t.id=="sunset"));

  void load(SharedPreferences p) {
    final saved=p.getString('theme');
    themeId = saved==null || (saved=='sunset' && p.getBool('keepTheme21')!=true) ? 'lavanda' : saved;
    months = p.getInt('months') ?? months;
    title = p.getString('title') ?? title;
    subtitle = p.getString('subtitle') ?? subtitle;
    tagline = p.getString('tagline') ?? tagline;
    quote = p.getString('quote') ?? quote;
    showHero = p.getBool('showHero') ?? showHero;
    showLegend = p.getBool('showLegend') ?? showLegend;
    showSummary = p.getBool('showSummary') ?? showSummary;
    showPhrases = p.getBool('showPhrases') ?? showPhrases;
    vertical = p.getBool('vertical') ?? vertical;
  }

  void save(SharedPreferences? p) {
    if (p == null) return;
    p.setBool('keepTheme21',true);
    p.setString('theme', themeId);
    p.setInt('months', months);
    p.setString('title', title);
    p.setString('subtitle', subtitle);
    p.setString('tagline', tagline);
    p.setString('quote', quote);
    p.setBool('showHero', showHero);
    p.setBool('showLegend', showLegend);
    p.setBool('showSummary', showSummary);
    p.setBool('showPhrases', showPhrases);
    p.setBool('vertical', vertical);
  }
}

/// Visual atual do app inteiro.
final look = Look();
AppTheme get th => look.theme;

/// Avisa o app para redesenhar quando o visual muda.
final lookChanged = ValueNotifier(0);
void lookUpdated(SharedPreferences? p) {
  look.save(p);
  lookChanged.value++;
}
