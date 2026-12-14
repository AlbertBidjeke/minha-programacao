# Revisão das 47 ideias · 1.8.0

Na versão 1.7.0, uma marca de conclusão podia significar apenas que havia um botão disponível. Esta revisão usa o fluxo descrito no [guia](GUIA.md) como critério. A avaliação é de código e telas renderizadas pelo Flutter. A integração em aparelho físico ainda precisa de validação.

## O que mudou

| Área | Problema da 1.7.0 | Correção na 1.8.0 |
|---|---|---|
| Planejamento | A comparação entre vizinhos omitia eventos dentro de um mesmo compromisso longo. A sugestão de mudança podia cair em outro conflito. | O algoritmo acompanha o maior horário de término e procura a primeira posição após a sequência de conflitos. |
| Gravação | A agenda a dois podia iniciar o formulário com uma terceira conta. Alternar dia inteiro apagava o horário. | Só as agendas escolhidas e editáveis aparecem. O horário é recuperado ao desfazer a alternância sem trocar as datas. |
| Compartilhamento | A imagem privada mantinha título, subtítulo e frases. O PDF tinha uma única imagem. | O modo privado remove textos pessoais e fotos. A lista A4 usa os eventos selecionados, tem revisão e pode ocupar várias páginas. |
| Uso diário | Ações ficavam fora da tela. O planejamento só mostrava um horário por dia. As fontes dependiam da primeira conexão. | Atalhos visíveis, modos diretos na Agenda, dias expansíveis, barras de ocupação e fontes incluídas no APK. |
| Integrações | A previsão abria uma busca com o local do compromisso. Categorias manuais não chegavam aos lembretes. | Consulta de cidade sob demanda e lembretes por categoria do cartão. Os widgets respeitam apelidos e locais ocultos. |
| Manutenção | Uma tela concentrava histórico, edição, viagens, alertas e planejamento. Os testes filtravam erros de fontes. | Arquivos separados por fluxo, testes sem supressão de erros de fonte e exportação em segundo plano. |

## Cobertura por número

Cada número aparece uma vez nesta tabela. “Parcial” indica o limite que ainda importa para o usuário. “Integrado” indica dependência de um serviço ou recurso do Android.

| Ideias | Avaliação e limites |
|---|---|
| 01, 02, 03, 04, 05, 06 | Funcionais. A personalização e os perfis ficam no aparelho. Os gestos são opções de ativar ou desativar. |
| 07, 08, 09, 10, 11 | Parciais. O editor e o lote atuam em eventos simples. O lote aceita até 40 itens e deslocamentos de 1 ou 7 dias. A cópia e os modelos preservam campos básicos. Séries e convidados exigem o editor externo. |
| 12, 13, 14 | Funcionais no aparelho. Tarefas e anexos pertencem à série. O anexo aponta para o arquivo original. |
| 15 | Parcial. Ativação opcional, até 30 versões. Recupera uma cópia básica. Não restaura a identidade do evento, convites, anexos ou alarmes. |
| 16 | Parcial. Reconhece formatos específicos em português. Não interpreta texto livre arbitrário. |
| 17, 18 | Funcionais sobre o conjunto visível carregado. Uma agenda oculta não bloqueia sugestões. |
| 19, 20, 21 | Parciais. As regras sugerem horários para revisão. Não há reorganização autônoma da semana, cálculo de rota ou trânsito em tempo real. |
| 22, 23 | Funcionais. Prioridade alta dá destaque. Compromissos simultâneos não duplicam a carga. |
| 24, 26, 27, 29 | Funcionais com limites. A proximidade de datas pode juntar viagens diferentes. As despesas ficam em reais por série. |
| 25, 28 | Integrados. O mapa abre outro aplicativo. A previsão depende da rede e cobre até 16 dias. |
| 30, 31, 32, 33, 34, 35, 36, 37 | Integrados. A grade depende do espaço e a contagem é aproximada. Confirmar redimensionamento e atualização no launcher do aparelho. |
| 38, 39, 40, 41, 42 | Parciais. O Android controla a periodicidade. Mudanças são comparadas na próxima ocorrência conhecida em 30 dias. Exclusões não geram alerta. Ações abrem o app ou o calendário. |
| 43 | Parcial. Cruza duas agendas visíveis e já sincronizadas. Não cria permissões de compartilhamento nem envia convites. |
| 44, 45, 46, 47 | Seleção, edição, privacidade e dois formatos de PDF disponíveis. Conferir o PDF em leitor Android, especialmente para listas longas. |

## Pontos que ainda merecem teste

1. Em uma agenda de teste, cancelar e confirmar uma remarcação em lote. Repetir com série, convidados e evento alterado em outro dispositivo.
2. Configurar dois widgets com filtros e privacidade diferentes, redimensionar e observar a virada do dia.
3. Conferir os avisos com economia de bateria e horário silencioso. Comparar o que aparece na tela bloqueada com o que foi configurado.
4. Exportar uma lista longa nos dois formatos e conferir os dados visíveis antes de enviar. Testar o seletor de anexos após reiniciar o aparelho.

Os dados extras permanecem em preferências locais. Uma evolução importante é migrá-los para armazenamento estruturado com versionamento e recuperação testada. A gravação em calendários de terceiros e as notificações precisam de testes instrumentados no Android.
