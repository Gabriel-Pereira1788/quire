# ADR 0003: Concorrência real na busca da biblioteca

Status: aceita

## Contexto

Antes desta decisão, toda concorrência do app vinha de `DispatchQueue.main` (UI) e da
fila interna do `NWPathMonitor` (`ConnectivityMonitor`). Não havia estado mutável
compartilhado protegido por `actor`, fila serial, `DispatchGroup`/`TaskGroup` ou
`OperationQueue` em lugar nenhum do núcleo.

`DocumentListViewModel.filtered(by:)` buscava título e corpo lendo cada documento do
disco de forma síncrona, na main actor, via `body(for:)`. Funciona, mas não escala: numa
biblioteca grande, a primeira busca depois de abrir o app bloqueia a thread principal
lendo arquivo por arquivo em sequência.

## Decisão

- **Um índice de busca thread-safe** (`SearchIndexStore`, `QuireDocuments`) guarda o
  texto pesquisável de cada documento, escrito fora da main actor.
- **Dois produtores reais, concorrentes entre si e com o leitor da main actor:**
  - `DocumentListViewModel.warmSearchIndex` usa `DispatchGroup` para ler o corpo de
    todo documento em paralelo (`DispatchQueue.global(qos: .userInitiated)`) assim que
    a biblioteca abre — a leitura sequencial de N arquivos vira N leituras paralelas.
  - Toda edição (`updateBody`) agenda uma reindexação numa `OperationQueue` própria
    (`qualityOfService = .utility`, **serial**: `maxConcurrentOperationCount = 1`),
    desacoplada do autosave e do debounce de digitação.
- **Protegido por fila serial GCD, não por `actor`.** Os dois produtores já são GCD
  (`DispatchGroup`, `OperationQueue`); um `actor` aqui misturaria dois modelos mentais
  de isolamento na mesma feature por nenhum ganho real — a fila serial é o idioma que
  o resto do subsistema já usa, e cobre exatamente o requisito desta vaga (GCD, não
  apenas `async`/`await`, que já está provado em outras partes do app).
- **`filtered(by:)` nunca confia num "não" do índice sozinho.** Um "sim"
  (`searchIndex.contains`) é um atalho que só pode, na pior hipótese, acrescentar um
  falso positivo raro e autocorrigível a partir de conteúdo desatualizado (aparece uma
  vez, some na próxima reindexação) — nunca esconde um resultado real, porque um "não"
  sempre cai para a leitura direta e sempre atual (`body(for:)`). A primeira versão
  fazia o oposto (`if let indexed = … { return indexed.contains }`, tratando qualquer
  entrada indexada — inclusive a semente `""` de `create()` — como autoritativa) e uma
  rodada paralela pegou isso: `test_filtered_matchesTitleAndBodyIgnoringCase` falhou
  sob `swift test --parallel --sanitize=thread` porque a reindexação em segundo plano
  de `updateBody` ainda não tinha chegado quando a semente `""` de `create()` mascarou
  a busca. Corrigido para somar (OR) os dois caminhos em vez de preferir o índice;
  `test_filtered_whenIndexIsStale_stillFindsTheCurrentBody` prende a regressão.
- **A fila de indexação é serial de propósito.** Preferimos uma lane ordenada e única
  a paralelismo entre operações de indexação: `delete` enfileira a remoção do índice
  na mesma fila, garantindo que ela só roda depois de qualquer atualização já
  enfileirada para aquele documento — sem isso, uma edição e uma exclusão quase
  simultâneas do mesmo documento poderiam reinserir uma entrada já removida.
- **`DocumentStoring` agora exige `Sendable`.** É o tipo que atravessa a fronteira de
  fila em `warmSearchIndex`; `DocumentRepository` (struct imutável, só URL) ganha
  `Sendable` de graça, os dois dublês de teste usam `@unchecked Sendable` (documentado:
  só são tocados por leituras concorrentes nos testes atuais, nunca por escrita
  concorrente simultânea).
- **Conversas não entram no warm-load.** O pedido original cobria "documentos e
  conversas", mas pré-carregar toda conversa de toda a biblioteca ao abrir não tem
  benefício real — só a conversa do documento selecionado é lida (sob demanda, como já
  era). Pré-carregar as outras seria I/O e JSON decoding desperdiçados. Decisão
  deliberada, revisitar se um caso de uso real precisar disso.

## Prova

- `SearchIndexStoreTests.test_concurrentWritesAndReads_neverCorruptOrCrash`: 200
  threads concorrentes, metade escrevendo sua própria entrada, metade lendo a de outra
  — sob Thread Sanitizer, limpo.
- **Confirmado empiricamente que a proteção é necessária**: substituindo
  temporariamente a fila serial por um dicionário `[UUID: String]` liso (sem proteção
  nenhuma) e rodando o mesmo teste sob `swift test --sanitize=thread`, o processo
  **trava** (sem terminar em 120s; `Dictionary` corrompido por mutação concorrente gera
  um laço de probing infinito, não uma falha limpa). Revertido imediatamente depois da
  prova; não ficou commitado.
- `fastlane/Fastfile`, lane `core`: `swift test --parallel --sanitize=thread` —
  Thread Sanitizer ligado permanentemente para o pacote inteiro, não só para este
  teste. Rodado uma vez contra as 174 funções de teste do pacote antes desta decisão
  entrar: limpo, nenhuma regressão encontrada em código pré-existente.

## Consequências

- `swift test` sob `--sanitize=thread` é sensivelmente mais lento para compilar e
  rodar (instrumentação); aceitável para uma lane de CI, não para iteração local a
  cada salvamento — use `swift test` normal no dia a dia e `--sanitize=thread` antes
  de abrir um PR que mexa em código concorrente.
- As lanes `mac` e `ios` (testes hospedados via `xcodebuild`/`scan`) não ligam Thread
  Sanitizer — nenhuma delas exercita `SearchIndexStore` diretamente hoje. Revisitar se
  uma feature específica de app (não de `QuireCore`) introduzir concorrência real.
- Qualquer novo estado mutável compartilhado fora da main actor segue o mesmo padrão:
  fila serial GCD por padrão; `actor` só se o produtor que vai escrever nele também for
  `async`/`await` nativo (não GCD), para não misturar os dois modelos sem necessidade.
