import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'look.dart';
import 'widgets.dart';

/// Tela "Personalizar": tudo muda na hora e fica salvo sozinho.
class CustomizePage extends StatefulWidget {
  final SharedPreferences? prefs;
  const CustomizePage({super.key, required this.prefs});
  @override
  State<CustomizePage> createState() => _CustomizePageState();
}

class _CustomizePageState extends State<CustomizePage> {
  late final title = TextEditingController(text: look.title);
  late final subtitle = TextEditingController(text: look.subtitle);
  late final tagline = TextEditingController(text: look.tagline);
  late final quote = TextEditingController(text: look.quote);

  @override
  void dispose() {
    title.dispose();
    subtitle.dispose();
    tagline.dispose();
    quote.dispose();
    super.dispose();
  }

  void _changed(VoidCallback f) {
    setState(f);
    lookUpdated(widget.prefs);
  }

  void _resetTexts() => _changed(() {
    look.title = title.text = defTitle;
    look.subtitle = subtitle.text = defSubtitle;
    look.tagline = tagline.text = defTagline;
    look.quote = quote.text = defQuote;
  });

  @override
  Widget build(BuildContext context) {
    Widget section(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 26, 4, 10),
      child: Text(
        text,
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: fg),
      ),
    );

    Widget field(
      TextEditingController c,
      String label,
      void Function(String) set, {
      int lines = 1,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        maxLines: lines,
        minLines: 1,
        style: TextStyle(fontSize: 16, color: fg),
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        onChanged: (v) => _changed(() => set(v)),
      ),
    );

    Widget toggle(
      String text,
      String sub,
      bool value,
      void Function(bool) set,
    ) => SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      value: value,
      title: Text(text, style: TextStyle(fontSize: 16, color: fg)),
      subtitle: Text(sub, style: TextStyle(fontSize: 13, color: fgSoft)),
      onChanged: (v) => _changed(() => set(v)),
    );

    return Scaffold(
      appBar: AppBar(
        backgroundColor: th.bg.first,
        foregroundColor: fg,
        title: const Text('Personalizar'),
      ),
      body: Background(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
          children: [
            Text(
              'Tudo muda na hora e fica salvo sozinho.',
              style: TextStyle(fontSize: 15, color: fgSoft),
            ),

            section('Cores'),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final t in themes)
                  _ThemeTile(
                    t: t,
                    selected: t.id == look.themeId,
                    onTap: () => _changed(() => look.themeId = t.id),
                  ),
              ],
            ),

            section('Quantos meses mostrar'),
            _Segments(
              options: const ['1 mês', '2 meses'],
              selected: look.months - 1,
              onSelect: (i) => _changed(() => look.months = i + 1),
            ),

            const SizedBox(height: 16),
            ExpansionTile(
              title: const Text('O que aparece'),
              children: [
                Panel(
                  padding: const EdgeInsets.symmetric(
                    vertical: 6,
                    horizontal: 8,
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: Column(
                      children: [
                        toggle(
                          'Legenda',
                          'As cores de cada compromisso',
                          look.showLegend,
                          (v) => look.showLegend = v,
                        ),
                        toggle(
                          'Resumo',
                          'Quantas viagens, folgas e dias ocupados',
                          look.showSummary,
                          (v) => look.showSummary = v,
                        ),
                        toggle(
                          'Frases escritas à mão',
                          'As frases do topo e do resumo',
                          look.showPhrases,
                          (v) => look.showPhrases = v,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            ExpansionTile(
              title: const Text('Textos'),
              children: [
                field(title, 'Título', (v) => look.title = v),
                field(
                  subtitle,
                  'Subtítulo (pode deixar vazio)',
                  (v) => look.subtitle = v,
                ),
                field(
                  tagline,
                  'Frase do topo',
                  (v) => look.tagline = v,
                  lines: 3,
                ),
                field(
                  quote,
                  'Frase do resumo',
                  (v) => look.quote = v,
                  lines: 3,
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _resetTexts,
                    icon: const Icon(Icons.restart_alt),
                    label: const Text('Voltar aos textos originais'),
                  ),
                ),
              ],
            ),
            ExpansionTile(
              title: const Text('Imagem para compartilhar'),
              children: [
                _Segments(
                  options: const ['Deitada', 'Em pé'],
                  icons: const [Icons.crop_landscape, Icons.crop_portrait],
                  selected: look.vertical ? 1 : 0,
                  onSelect: (i) => _changed(() => look.vertical = i == 1),
                ),
                const SizedBox(height: 8),
                Text(
                  look.vertical
                      ? 'Em pé: no tamanho do Status do WhatsApp e dos Stories do Instagram.'
                      : 'Deitada: igual à arte original, boa para mandar numa conversa.',
                  style: TextStyle(fontSize: 14, color: fgSoft, height: 1.4),
                ),
              ],
            ),
            const SizedBox(height: 30),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: gold,
                foregroundColor: onAccent,
                padding: const EdgeInsets.symmetric(vertical: 16),
                textStyle: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed: () => Navigator.pop(context),
              child: const Text('Pronto'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeTile extends StatelessWidget {
  final AppTheme t;
  final bool selected;
  final VoidCallback onTap;
  const _ThemeTile({
    required this.t,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: 'Tema ${t.name}',
    child: GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 96,
            height: 80,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color.alphaBlend(t.glow, t.bg.first), t.bg.last],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? gold : fgFaint,
                width: selected ? 3 : 1.2,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 7,
                  decoration: BoxDecoration(
                    color: t.fg,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 5),
                Container(
                  width: 28,
                  height: 7,
                  decoration: BoxDecoration(
                    color: t.accent,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const Spacer(),
                Container(
                  height: 24,
                  decoration: BoxDecoration(
                    color: t.panel,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: t.accentSoft),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      for (final c in const [
                        Color(0xFF1565D8),
                        Color(0xFF7BD35A),
                        Color(0xFFFFD54A),
                        Color(0xFFF8A9C8),
                      ])
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: c,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) Icon(Icons.check_circle, size: 16, color: gold),
              if (selected) const SizedBox(width: 4),
              Text(
                t.name,
                style: TextStyle(
                  fontSize: 14,
                  color: fg,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// Botões grandes lado a lado (mais fácil de tocar que um menu).
class _Segments extends StatelessWidget {
  final List<String> options;
  final List<IconData>? icons;
  final int selected;
  final void Function(int) onSelect;
  const _Segments({
    required this.options,
    this.icons,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 0; i < options.length; i++) ...[
        if (i > 0) const SizedBox(width: 10),
        Expanded(
          child: Material(
            color: i == selected ? gold : panelColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: i == selected ? gold : goldSoft,
                width: 1.5,
              ),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => onSelect(i),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icons != null) ...[
                      Icon(
                        icons![i],
                        color: i == selected ? onAccent : fg,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      options[i],
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: i == selected ? onAccent : fg,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ],
  );
}
