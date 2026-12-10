# ADR 0006: Instrumentação e trip wire de performance do `MarkdownStyler`

Status: aceita

## Contexto

`MarkdownStyler.style(_:)` roda a cada tecla digitada (`textViewDidChange`, nos dois
apps), sempre sobre o documento inteiro, nunca incremental: sete passadas de regex
(heading, lista, citação, negrito, itálico, código, link) reaplicam atributos do zero
em cada chamada. É o único caminho quente do editor onde um passo acidentalmente
quadrático (por exemplo, uma regex que reescaneia um intervalo já casado) apareceria
primeiro como lag ao digitar — e só apareceria num documento grande o bastante, não nos
testes unitários existentes, que usam strings de poucas linhas.

Não havia nenhuma instrumentação nem teste de performance até esta decisão: uma
regressão algorítmica aqui só seria percebida manualmente, digitando num documento
grande.

## Decisão

- **`os_signpost` via `OSSignposter`** (`com.quire.editor` / `MarkdownStyler`), um
  intervalo em volta da chamada inteira (`"style"`) e um por passada (`"heading"`,
  `"listItem"`, `"quote"`, `"bold"`, `"italic"`, `"code"`, `"link"`). Zero custo quando
  ninguém está gravando no Instruments; quando alguém grava (Time Profiler ou o
  template de os_signpost), aparece exatamente qual passada cresceu, não um bloco
  opaco de "estilização".
- **Teste de trip wire, não de benchmark** (`MarkdownStylerPerformanceTests`,
  `QuireEditorTests`): documento sintético de ~88 mil caracteres (as sete regras
  repetidas 400 vezes), aquece a compilação lazy das regex antes de medir (senão o
  custo de compilação — pago uma vez por processo — domina a medida de uma chamada
  só), mede com `ContinuousClock`, falha se passar de 1 segundo.
- **Não usamos `measure(metrics:)`/baseline do XCTest.** Esse mecanismo calibra um
  número por máquina (arquivo de baseline por host) — não atravessa CI de máquinas
  diferentes sem manutenção manual, o oposto de determinístico. Um limite de parede
  generoso, calibrado numa medida real, é mais simples e viaja.

## Prova

- Medido sem a regressão: ~120ms para o documento de ~88 mil caracteres (depois de
  aquecer a compilação das regex) — a margem de 1s é ~8x isso, não um número chutado.
- **Confirmado empiricamente que o trip wire pega uma regressão real**: inserido
  temporariamente um `Thread.sleep(forTimeInterval: 1.5)` dentro de `style(_:)` —
  `test_style_onALargeMixedDocument_staysUnderBudget` falhou
  (`"1.650652833 seconds" is not less than "1.0 seconds"`), exatamente como esperado.
  Revertido imediatamente depois, confirmado sem sobra (`grep` por `Thread.sleep`/`TEMP`
  limpo).
- Suíte inteira do `QuireCore` sob `swift test --parallel --sanitize=thread`:
  176/176 (175 anteriores + o novo teste), exit 0.
- `swiftlint lint --baseline`: nenhuma violação nova.
- Build dos dois schemes (`Quire` macOS, `QuireiOS`): `BUILD SUCCEEDED` — `MarkdownStyler`
  é compartilhado, então a instrumentação precisa compilar nos dois.

## Consequências

- O teste falha se alguém tornar qualquer passada não-linear no tamanho do documento,
  não só se piorar a média — um regressão que só afeta documentos grandes (o caso que
  mais importa, porque é o que trava a digitação de verdade) é coberta.
- O limite de 1s é generoso de propósito; não serve para otimizar, só para travar uma
  regressão grosseira. Perseguir um número menor exigiria calibrar por máquina, o
  problema que este desenho evita.
- `style(_:)` continuar sendo O(documento inteiro) a cada tecla não é tratado aqui —
  é um problema de design (reestilização incremental), não de regressão; fica fora do
  escopo desta ADR.
