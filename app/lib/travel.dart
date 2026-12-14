// Keep these patterns aligned with TripDetector.kt for Android widgets.
final _ignore = RegExp(
  r'\b(cancelad[oa]s?|cancelamento|n[aã]o vou viajar|sem viagem|check[ -]?in (?:semanal|di[aá]rio|mensal|da equipe|do time)|simulador de voo|aula de voo|reembolso|cota[çc][aã]o|comprar passagens?|planejar viagem|planejamento de viagem|seguro viagem|ag[eê]ncia de viagem|or[çc]amento de viagem|(?:reuni[aã]o|conversa) sobre (?:a )?viagem|buscar .{0,40}(aeroporto|rodovi[aá]ria))\b',
  caseSensitive: false,
);
final _route = RegExp(
  r'\b(?:[A-Z]{3}\s*(?:→|✈️?|->)\s*[A-Z]{3}|(?:GRU|CGH|VCP|GIG|SDU|BSB|SSA|REC|FOR|CNF|POA|CWB|FLN|NAT|BEL|MAO|MCZ|GYN|VIX|CGB|LIS|MIA|JFK|CDG|LHR|EZE|SCL|MAD|FCO|IGU|AJU|SLZ|JPA|CGR|BPS|PMW|THE|PVH|RBR|BVB|MCP)\s*[-–—/]\s*[A-Z]{3}|[A-Z]{3}\s*[-–—/]\s*(?:GRU|CGH|VCP|GIG|SDU|BSB|SSA|REC|FOR|CNF|POA|CWB|FLN|NAT|BEL|MAO|MCZ|GYN|VIX|CGB|LIS|MIA|JFK|CDG|LHR|EZE|SCL|MAD|FCO|IGU|AJU|SLZ|JPA|CGR|BPS|PMW|THE|PVH|RBR|BVB|MCP))\b',
  caseSensitive: true,
);
final _ticket = RegExp(
  r'\b(?:LA|G3|AD|JJ|TP|AA|AF|UA|IB|KL|CM|BA|EK|DL)\s?-?\d{3,4}\b',
  caseSensitive: true,
);
final _booking = RegExp(
  r'\b(?:cart[aã]o de embarque|boarding pass|passagem (?:a[ée]rea|de (?:[oô]nibus|trem))|reserva (?:confirmada )?(?:(?:de|no|na|em) )?(?:hotel|pousada|hospedagem|airbnb)|(?:hotel|pousada|hospedagem|airbnb).{0,35}(?:check[ -]?(?:in|out)|reserva confirmada)|(?:voo|flight)\s+(?:n[º°.]? *)?\d{2,5})\b',
  caseSensitive: false,
);
final _direct = RegExp(
  r'^(?:✈️?\s*)?(?:viage(?:m|ns)|viajar|vou viajar|trip|road trip|v[oô]os?|flight|embarque|desembarque|hospedagem|pernoite|airbnb|pousada|hotel|aeroporto|[oô]nibus para|trem para|ferry para)\b|\b(?:voo|flight|viagem|embarque) (?:para|pra|de|to)\b',
  caseSensitive: false,
);
final _work = RegExp(
  r'\b(?:auditoria|visita t[ée]cnica)\b',
  caseSensitive: false,
);
final _remote = RegExp(
  r'\b(?:remot[ao]|virtual|on[ -]?line|interna|por v[ií]deo)\b',
  caseSensitive: false,
);
final _place = RegExp(
  r'\b(?:hotel|pousada|aeroporto|airport|rodovi[aá]ria|terminal rodovi[aá]rio|airbnb|hostel)\b',
  caseSensitive: false,
);
final _movement = RegExp(
  r'\b(?:check[ -]?(?:in|out)|partida|chegada|conex[aã]o|sa[ií]da|retorno|ida|volta|reserva confirmada)\b',
  caseSensitive: false,
);

bool isTravel(String title, String description, String location) {
  final name = title.trim();
  if (_ignore.hasMatch(name)) return false;
  if (_route.hasMatch(name) ||
      _ticket.hasMatch(name) ||
      _booking.hasMatch(name) ||
      _direct.hasMatch(name)) {
    return true;
  }
  if (_work.hasMatch(name)) return !_remote.hasMatch(name);
  final detail = description.length > 300
      ? description.substring(0, 300)
      : description;
  if (_ignore.hasMatch(detail)) return false;
  if (_movement.hasMatch(name) && _place.hasMatch('$name $location $detail')) {
    return true;
  }
  return _booking.hasMatch(detail) ||
      _route.hasMatch(detail) ||
      _ticket.hasMatch(detail);
}
