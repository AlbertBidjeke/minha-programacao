# Minha Programação: app para Android

Um app que mostra a agenda do Google de um jeito bonito.

**Não precisa de login, servidor nem configuração.** O celular Android já sincroniza o Google Agenda sozinho, e o app só lê essa agenda, com a permissão do próprio celular.

---

## Para você: gerar e enviar o app

```powershell
cd AgendaBela\app; flutter build apk --release --split-per-abi
```

Use o arquivo `AgendaBela\app\build\app\outputs\flutter-apk\app-arm64-v8a-release.apk`. Ele serve para celulares com Android 8 ou mais novo (praticamente todos desde 2018) e é bem menor.

Renomeie para `Programacao.apk` e mande para ela pelo WhatsApp, ou pelo Google Drive.

> Se o celular dela for muito antigo e não instalar, gere a versão universal com `flutter build apk --release` (sem `--split-per-abi`) e mande o `app-release.apk`.
>
> **Gere as atualizações sempre neste mesmo computador.** O APK é assinado com uma chave guardada nele, e o Android só aceita instalar uma atualização por cima se a chave for a mesma.

> Se um dia quiser que ela instale pela **Play Store** (sem o passo de "fontes desconhecidas"), é preciso uma conta de desenvolvedor Google: taxa única de US$ 25.

---

## Para ela: mensagem pronta para mandar

> Oi! Fiz um app pra você ver sua agenda do Google de um jeito bonito 💛
>
> **Para instalar (só uma vez):**
> 1. Toque no arquivo **Programacao.apk** que te mandei.
> 2. Se o celular avisar que não pode instalar, toque em **Configurações** e ligue **"Permitir desta fonte"**. Depois volte e toque em **Instalar**.
> 3. Se aparecer um aviso do **Play Protect**, toque em **Mais detalhes → Instalar mesmo assim**. (Aparece porque o app não veio da Play Store. É seguro, fui eu que fiz.)
>
> **Para usar:**
> 4. Abra o app **Programação** 📅
> 5. Toque em **"Permitir acesso à agenda"** e depois em **Permitir**.
>
> Pronto! Ele mostra sua agenda do Google sozinho e se atualiza sempre que você abrir. Toque num compromisso para abrir no Google Agenda.

---

## Como ela usa no dia a dia

- Ela continua criando os eventos **no Google Agenda**, como sempre.
- O app atualiza sozinho ao ser aberto. Para forçar, basta puxar a tela para baixo.
- **Deslize** os calendários para os lados (ou use as setas) para trocar de mês.
- Toque num **dia colorido** para ver o compromisso.
- Toque no **cartão** para abrir no Google Agenda ou **escolher uma foto** da galeria. A foto vale para todos os eventos com o mesmo nome.
- Botão de **compartilhar** (no topo, ao lado do ⋯): gera uma imagem da programação e manda pelo WhatsApp ou onde ela quiser. Na própria tela dá para escolher **1 ou 2 meses** e a imagem **deitada** (igual à arte original) ou **em pé** (tamanho do Status do WhatsApp e dos Stories).
- **⋯ → Personalizar o visual**: 5 temas de cores (Pôr do sol, Claro, Rosa, Oceano, Verde), mostrar 1 ou 2 meses, trocar o título, o subtítulo e as frases, e escolher o que aparece (próximo compromisso, legenda, resumo, frases). Tudo muda na hora e fica salvo.
- No botão **⋯**: escolher quais agendas aparecem, ligar o resumo da semana, colocar o widget, mudar as frases e ver dicas.

### Muse e compromissos novos
- No topo há dois botões: **Abrir o Muse** (abre o app do Muse; se não estiver instalado, abre a Play Store) e **Novo evento** (abre a tela de criar evento do Google Agenda).
- Quando aparece um compromisso que não estava lá da última vez (por exemplo, colocado pelo Muse), o app mostra o cartão **"compromissos novos na agenda"** e o cartão ganha a etiqueta **NOVO** até ela tocar em **Entendi**.
- **Aviso de compromisso novo** (⋯ ou a dica que aparece no app): uma notificação no celular quando a agenda ganha um compromisso novo, poucos minutos depois de sincronizar.
- Cartão com endereço: tocar nele e escolher **Ver o caminho no mapa** abre o Google Maps com a rota.

### Widget na tela inicial
Na primeira vez, o app oferece **"Colocar na tela inicial"**: ela toca, confirma, e o quadro com os próximos 4 compromissos aparece na tela do celular. Ele se atualiza sozinho e abre o app quando ela toca nele.

Se o celular não mostrar a confirmação, o app explica o caminho manual: tocar e segurar num espaço vazio da tela inicial → **Widgets** → **Programação**.

### Resumo da semana
Logo depois, o app pergunta se ela quer o **resumo da semana**. Se ela aceitar e permitir as notificações, toda **segunda às 8h** chega um aviso com os compromissos da semana. Dá para ligar e desligar no **⋯**, onde também há o botão "Ver como fica o aviso agora".

**Para os eventos ficarem iguais à arte:**

| No Google Agenda | No app |
|---|---|
| Nome com "Viagem" ou "Auditoria" | ✈️ ícone de avião e ilustração de praia |
| "Folga", "Férias", "Feriado" | 🛏️ folga (o resumo conta os dias) |
| "Formatura", "Casamento", "Aniversário" | 🎓 💍 🎂 |
| **Cor** escolhida no evento | cor do dia e do cartão |
| **Local** do evento | aparece em destaque |
| Título `Auditoria – Pague Menos` | "Auditoria – **Pague Menos**" |

## Se a agenda não aparecer

O app mostra um aviso com o botão **"Abrir sincronização"**. Ela toca na conta Google e deixa **Agenda** ligada. Isso acontece só se a conta Google não estiver sincronizando a agenda no celular.

## Atualizações pelo próprio app

O app procura sozinho por versões novas publicadas no GitHub (no máximo a cada 6 horas, e sempre que ela pedir em **⋯ → Procurar atualização**).

Quando existe uma versão nova, aparece um cartão **"Nova versão disponível"** com o que mudou. Ela toca em **Atualizar agora**, e o Android pergunta **Instalar?**: é só confirmar. Fotos e configurações continuam salvas.

- Na **primeira** atualização, o Android pede para permitir que o "Programação" instale atualizações. O app explica: ligar **"Permitir desta fonte"** e voltar.
- O Android sempre pede o toque em **Instalar**. Não existe atualização silenciosa fora da Play Store.
- Segurança: o Android só instala por cima se a versão nova tiver a **mesma assinatura** (deste computador). Um arquivo adulterado é recusado.

### Para você: publicar uma versão nova
Depois de cada melhoria feita aqui com o Claude:

```powershell
cd AgendaBela; .\publicar.ps1 "O que mudou, em uma frase para ela ler"
```

O script sobe o número da versão, gera os APKs, guarda o código no GitHub e publica a versão. Na próxima vez que ela abrir o app, o botão **Atualizar agora** aparece.

Configuração (uma vez só): instalar o GitHub CLI (`winget install --id GitHub.cli`), entrar com `gh auth login` e colocar o repositório em `app/lib/update.dart`.
