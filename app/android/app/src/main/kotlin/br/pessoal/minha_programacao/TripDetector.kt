package br.pessoal.minha_programacao

internal object TripDetector {
    private val ignore = Regex("""\b(cancelad[oa]s?|cancelamento|n[aã]o vou viajar|sem viagem|check[ -]?in (?:semanal|di[aá]rio|mensal|da equipe|do time)|simulador de voo|aula de voo|reembolso|cota[çc][aã]o|comprar passagens?|planejar viagem|planejamento de viagem|seguro viagem|ag[eê]ncia de viagem|or[çc]amento de viagem|(?:reuni[aã]o|conversa) sobre (?:a )?viagem|buscar .{0,40}(aeroporto|rodovi[aá]ria))\b""", RegexOption.IGNORE_CASE)
    private val route = Regex("""\b(?:[A-Z]{3}\s*(?:→|✈️?|->)\s*[A-Z]{3}|(?:GRU|CGH|VCP|GIG|SDU|BSB|SSA|REC|FOR|CNF|POA|CWB|FLN|NAT|BEL|MAO|MCZ|GYN|VIX|CGB|LIS|MIA|JFK|CDG|LHR|EZE|SCL|MAD|FCO|IGU|AJU|SLZ|JPA|CGR|BPS|PMW|THE|PVH|RBR|BVB|MCP)\s*[-–—/]\s*[A-Z]{3}|[A-Z]{3}\s*[-–—/]\s*(?:GRU|CGH|VCP|GIG|SDU|BSB|SSA|REC|FOR|CNF|POA|CWB|FLN|NAT|BEL|MAO|MCZ|GYN|VIX|CGB|LIS|MIA|JFK|CDG|LHR|EZE|SCL|MAD|FCO|IGU|AJU|SLZ|JPA|CGR|BPS|PMW|THE|PVH|RBR|BVB|MCP))\b""")
    private val ticket = Regex("""\b(?:LA|G3|AD|JJ|TP|AA|AF|UA|IB|KL|CM|BA|EK|DL)\s?-?\d{3,4}\b""")
    private val booking = Regex("""\b(?:cart[aã]o de embarque|boarding pass|passagem (?:a[ée]rea|de (?:[oô]nibus|trem))|reserva (?:confirmada )?(?:(?:de|no|na|em) )?(?:hotel|pousada|hospedagem|airbnb)|(?:hotel|pousada|hospedagem|airbnb).{0,35}(?:check[ -]?(?:in|out)|reserva confirmada)|(?:voo|flight)\s+(?:n[º°.]? *)?\d{2,5})\b""", RegexOption.IGNORE_CASE)
    private val direct = Regex("""^(?:✈️?\s*)?(?:viage(?:m|ns)|viajar|vou viajar|trip|road trip|v[oô]os?|flight|embarque|desembarque|hospedagem|pernoite|airbnb|pousada|hotel|aeroporto|[oô]nibus para|trem para|ferry para)\b|\b(?:voo|flight|viagem|embarque) (?:para|pra|de|to)\b""", RegexOption.IGNORE_CASE)
    private val work = Regex("""\b(?:auditoria|visita t[ée]cnica)\b""", RegexOption.IGNORE_CASE)
    private val remote = Regex("""\b(?:remot[ao]|virtual|on[ -]?line|interna|por v[ií]deo)\b""", RegexOption.IGNORE_CASE)
    private val place = Regex("""\b(?:hotel|pousada|aeroporto|airport|rodovi[aá]ria|terminal rodovi[aá]rio|airbnb|hostel)\b""", RegexOption.IGNORE_CASE)
    private val movement = Regex("""\b(?:check[ -]?(?:in|out)|partida|chegada|conex[aã]o|sa[ií]da|retorno|ida|volta|reserva confirmada)\b""", RegexOption.IGNORE_CASE)

    fun matches(title: String, description: String, location: String): Boolean {
        val name = title.trim()
        if (ignore.containsMatchIn(name)) return false
        if (route.containsMatchIn(name) || ticket.containsMatchIn(name) ||
            booking.containsMatchIn(name) || direct.containsMatchIn(name)) return true
        if (work.containsMatchIn(name)) return !remote.containsMatchIn(name)
        val detail = description.take(300)
        if (ignore.containsMatchIn(detail)) return false
        if (movement.containsMatchIn(name) && place.containsMatchIn("$name $location $detail")) return true
        return booking.containsMatchIn(detail) || route.containsMatchIn(detail) || ticket.containsMatchIn(detail)
    }
}
