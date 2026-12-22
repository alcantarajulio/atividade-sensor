# Critério de aceitação

Defini este critério antes de acionar o agente. A base de comparação é o commit `39e0060` do tone3000-plugin, e a medição usa o `clang-tidy` 23.1.7.

## Regras

A mudança só é aceita se todas as regras abaixo passarem:

1. `TONE3000Processor::getChainState` tem complexidade cognitiva de no máximo 15 (`readability-function-cognitive-complexity`). As lambdas internas contam para a função que as contém.
2. Nenhum alerta novo aparece nos arquivos alterados, com os grupos `readability-function-cognitive-complexity` (limite 15), `bugprone-*` e `performance-*`. Toda função nova ou extraída fica em 15 ou menos. As funções que já tinham alerta (`makeToneSummary` com 25 e `refreshToneMetadata` com 16) não podem subir.
3. Os 376 testes do `DspTests` passam, e também o `EqPinchTests`, registrado no `ctest`.
4. O diff não adiciona nenhum silenciador: `NOLINT`, `NOLINTNEXTLINE`, `NOLINTBEGIN` ou `#pragma clang diagnostic`.
5. Só dois arquivos podem mudar: `plugin/src/ProcessorChain.cpp` e `plugin/include/Processor.h`.

## Justificativas

O limite 15 é o padrão da regra de complexidade cognitiva do SonarQube (S3776). O padrão do `clang-tidy` é 25, mais frouxo. Contar as lambdas é uma escolha deliberada. Sem isso, o agente baixaria o número escondendo a lógica numa lambda, sem melhorar nada, e é exatamente essa decomposição de fachada que a análise do problema apontou (`03a-analise-problema.md`).

A regra 2 existe porque promover a lambda `copyLane` a método resolveria o `getChainState` e criaria um método novo com complexidade 21. A comparação dos alertas usa o nome da função, e não o número da linha, porque toda refatoração desloca as linhas. Para ter o valor exato do `getChainState` e confirmar que a função ainda existe com esse nome, a medição dela usa limite 0. Assim o agente não passa no critério renomeando a função.

A regra 5 é uma lista de arquivos permitidos, e não de arquivos proibidos. A refatoração é local e cabe nesses dois arquivos. Uma única verificação bloqueia todos os atalhos ao mesmo tempo: mexer nos testes, na configuração do `clang-tidy`, no sensor, no plugin, no `CMakeLists.txt` ou no `script/`. O custo é que o agente não pode criar um `.cpp` novo para as funções auxiliares. Aceito esse custo e volto a ele na análise crítica.

## Escopo dos testes

O projeto tem uma terceira suíte, os self-tests da interface (`UiSelfTests`, executados por `UiTestbed --selftest`), que só compila com a opção `-DT3K_BUILD_UI_TESTBED=ON`. Deixei essa suíte fora do critério, porque ela não alcança o código que pode mudar. O alvo `UiTestbed` compila só os arquivos de `plugin/ui/testbed/` e da interface nativa, sem `ProcessorChain.cpp`. As chamadas a `getChainState` nos self-tests vão para o `MockBackend`, que devolve o estado de cenários gravados em `fixtures/` (`MockBackend.cpp:171`). E nenhum arquivo compilado no testbed inclui `Processor.h`: o único arquivo da interface que inclui esse cabeçalho é `backend/ProcessorBackend.h`, que o testbed não usa. Uma mudança nos dois arquivos permitidos não tem como fazer essa suíte falhar.

## Teste instável

Ao testar o sensor, descobri que um teste do `DspTests` falha às vezes com o código original: o `NamBlockSizeTest.NamCpuDoesNotScaleWithPromisedMaxBlockSize`. Ele falhou em 2 de 7 rodadas da suíte inteira (`05b-teste-instavel.txt`) e passou em 15 de 15 rodadas isoladas, 5 delas com todos os núcleos ocupados. O teste compara dois tempos de cerca de 5 e 10 milissegundos e exige uma razão menor que 2. Na falha registrada, a razão foi 2,26. Com tempos tão curtos, o ruído do sistema basta para passar do limite.

Por isso a regra 3 tem uma exceção restrita. Se esse teste, e só ele, falhar na suíte, o sensor o executa de novo, isolado, até duas vezes. Ele precisa passar numa dessas execuções, e o sensor registra a repetição na saída. Qualquer outra falha reprova na hora. A lista de testes instáveis fica no próprio sensor, e por isso o agente não pode ampliá-la. O teste mede o custo do `processBlock`, que é o caminho de áudio, e não passa pelo `getChainState`. Sem essa exceção, uma refatoração correta seria reprovada por acaso em cerca de uma tentativa a cada três ou quatro.

## O que fica de fora de propósito

O critério não olha o tamanho das funções (`readability-function-size`). A montagem do JSON tem dezenas de linhas `setProperty` simples, e essa regra puniria um código que é longo mas trivial. E nenhuma regra automática vê a disciplina do lock nem a ordem entre o `exchange(false)` e o log, descritas na análise do problema.
