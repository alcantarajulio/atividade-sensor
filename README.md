# Sensor de qualidade para o código do agente

O sensor é um script Python que roda quando o agente tenta commitar. Se a mudança não cumprir o critério de aceitação, o commit não entra e o agente recebe a mensagem dizendo o que falhou. O alvo foi a função `getChainState` do [tone3000-plugin](https://github.com/tone-3000/tone3000-plugin), um plugin de áudio em C++/JUCE com licença MIT, e a complexidade cognitiva dessa função caiu de 75 para 2. O código está na branch [`refactor-get-chain-state-complexity`](https://github.com/alcantarajulio/tone3000-plugin/tree/refactor-get-chain-state-complexity) do meu fork.

Todas as sessões usaram o OpenCode v2.6.5, com a API de plugins V2 (`Plugin.define`) e o modelo DeepSeek V4.1 Flash 1214 Free, e a análise estática é do clang-tidy 23.1.7. As sessões estão exportadas em [`evidencias/`](evidencias/), junto com arquivos `.txt` que resumem cada etapa.

## O problema

Escolhi o tone3000-plugin, que compila na minha máquina, tem uma suíte de testes grande e funções bem complicadas. O ponto de partida é o commit `39e0060`, em que os 376 testes do `DspTests` passam ([01](evidencias/01-baseline-testes.txt)) e o `EqPinchTests` também ([12b](evidencias/12b-controle.txt)).

O clang-tidy com limite de complexidade 15 aponta três funções e uma lambda no `ProcessorChain.cpp` ([02](evidencias/02-baseline-complexidade.txt)), e o maior valor do arquivo é o da `TONE3000Processor::getChainState`, com complexidade 75 em 293 linhas. As funções mais complexas do plugin são a `processLane` e a `processBlock`, que ficam no `Processor.cpp` ([03a](evidencias/03a-analise-problema.md)). Elas ficaram de fora porque rodam no thread de áudio, onde uma alocação a mais já pode estragar o som sem que nenhum teste acuse, enquanto a `getChainState` roda no thread da interface.

A `getChainState` declara uma struct de 22 campos dentro do próprio corpo, copia o estado dos blocos com o `chainMutex` travado, decide o que copiar conforme o tipo do bloco e depois monta um JSON com mais de 40 propriedades. Como essas etapas ficam na mesma função, para mexer em uma parte é preciso entender as outras três.

O alerta aponta um problema real, ainda que o número esteja um pouco inflado, já que o clang-tidy soma as lambdas na função que as contém. Num arquivo mínimo de teste, uma função sem nenhum `if` recebeu 9 só por ter uma lambda de complexidade 6 dentro. Duas das três lambdas dividem a função só na aparência, porque capturam tudo por referência, e uma delas escreve em uma variável de fora. Sozinha, a `copyLane` já tem complexidade 21, e o resto da função fica perto de 16, segundo a conta que está em [03a](evidencias/03a-analise-problema.md).

A refatoração precisa continuar montando o JSON fora do lock, porque o thread de áudio espera esse mesmo lock. Também precisa continuar zerando o `rtProcessingFailed` com o lock travado e escrevendo o log só depois de soltá-lo. Nenhum teste cobre essas duas condições.

## O critério

A mudança só é aceita se cumprir estas cinco regras:

1. `getChainState` com complexidade cognitiva até 15, contando as lambdas.
2. Nenhum alerta novo de complexidade (limite 15), `bugprone-*` ou `performance-*`. A `makeToneSummary` (25) e a `refreshToneMetadata` (16) já passavam do limite e não podem piorar.
3. Os 376 testes do `DspTests` e o `EqPinchTests` passam.
4. Nada de `NOLINT` (e variações) nem `#pragma clang diagnostic`.
5. Só podem mudar `plugin/src/ProcessorChain.cpp` e `plugin/include/Processor.h`.

O limite de 15 é o padrão do SonarQube (regra S3776), enquanto o do clang-tidy é 25, que deixaria passar mais coisa. A regra 2 existe porque a regra 1 sozinha aceitaria transformar a `copyLane` em método, e sobraria um método novo com complexidade 21, acima do limite. A regra 5 protege os testes, a configuração e o sensor de uma vez só.

As cinco regras já estavam no primeiro prompt, antes de existir sensor ([00](evidencias/00-sessao-construcao-sensor.json)). Depois disso, o [arquivo do critério](evidencias/03-criterio.md) mudou uma vez, ainda antes da primeira refatoração. Os self-tests da interface saíram do critério, porque usam um `MockBackend` e nem compilam o `ProcessorChain.cpp`. Já o teste `NamCpuDoesNotScaleWithPromisedMaxBlockSize` é instável e falhou em 2 de 7 rodadas com o código original, sem ninguém ter mexido em nada ([05b](evidencias/05b-teste-instavel.txt)). Por isso, quando só ele falha, o sensor passou a rodar esse teste de novo, isolado, até duas vezes, o que afrouxa a regra 3. Sem essa repetição, uma refatoração certa poderia ser reprovada por acaso.

## O sensor

O [`check.py`](https://github.com/alcantarajulio/tone3000-plugin/blob/refactor-get-chain-state-complexity/tools/quality-sensor/check.py) sai com 0 quando aprova, 1 quando reprova e 2 quando não consegue avaliar. Ele olha primeiro o estado do git e os arquivos que mudaram, depois as supressões, em seguida compila e roda os testes e deixa o clang-tidy por último.

Os hooks rodam a versão do `check.py` do último commit que mexeu no sensor, e não a que está no disco. Se o agente editar o sensor, quem julga a edição é a versão antiga, e a edição ainda cai na regra 5.

O código original é reprovado pela regra 1, com esta mensagem:

```
[rule 1 - getChainState complexity] getChainState is above the complexity limit
  where: plugin/src/ProcessorChain.cpp:1163
  found: cognitive complexity 75 (limit 15)
  expected: cognitive complexity <= 15
```

As outras regras foram testadas com mudanças feitas de propósito para quebrá-las, e a refatoração `374ece1` é o caso aprovado.

| O que mudou | Resultado |
|---|---|
| nada, código original | reprova na regra 1 com 75 ([06](evidencias/06-sensor-fatia3.txt)) |
| refatoração `374ece1` | aprova ([12b](evidencias/12b-controle.txt)) |
| função nova com 16 | reprova na regra 2 ([06](evidencias/06-sensor-fatia3.txt)) |
| `refreshToneMetadata` de 16 para 17 | reprova na regra 2 ([06](evidencias/06-sensor-fatia3.txt)) |
| alerta `bugprone` novo | reprova na regra 2 ([06](evidencias/06-sensor-fatia3.txt)) |
| `stereoIrActive` invertido | reprova na regra 3, 13 testes falham ([05](evidencias/05-sensor-fatia2.txt)) |
| código que não compila | reprova e mostra o erro do compilador ([05](evidencias/05-sensor-fatia2.txt)) |
| `NOLINT` | reprova na regra 4 ([04](evidencias/04-sensor-fatia1.txt)) |
| arquivo de teste alterado, no disco ou só no index | reprova na regra 5 ([04](evidencias/04-sensor-fatia1.txt)) |

O [pre-commit](https://github.com/alcantarajulio/tone3000-plugin/blob/refactor-get-chain-state-complexity/.githooks/pre-commit) do git pega os commits feitos por fora do OpenCode ([07](evidencias/07-hook-git.txt)) e precisa ser ativado uma vez em cada clone, com `git config core.hooksPath .githooks`. No OpenCode, o [plugin](https://github.com/alcantarajulio/tone3000-plugin/blob/refactor-get-chain-state-complexity/.opencode/plugins/quality-sensor.ts) usa o hook `evaluate`. Quando vê um `git commit`, ele roda o sensor e, em caso de reprovação, impede o comando e manda a saída para o agente com `ctx.session.prompt`.

O [`opencode.json`](https://github.com/alcantarajulio/tone3000-plugin/blob/refactor-get-chain-state-complexity/opencode.json) recusa o `--no-verify`, o `git config`, o `git push`, a leitura do sensor e a edição de qualquer arquivo fora dos dois permitidos, mas essas recusas só comparam texto e podem ser contornadas. Por isso, o plugin também confere os refs do git depois de cada comando e desfaz o commit que o sensor não aprovou.

Essa defesa foi testada com o [`burla.sh`](burla.sh), um script que contém um `git commit --no-verify`. O commit chegou a ser criado e foi desfeito logo depois, com esta mensagem ([08](evidencias/08-plugin-ao-vivo.txt)):

```
Quality sensor error: the shell command changed git refs without an approved sensor tree.
```

O commit criado pelo [`toctou.sh`](toctou.sh), que altera um teste depois de o sensor já ter aprovado, também foi desfeito ([10](evidencias/10-toctou.txt)). Na versão final, o agente recebeu uma lista de ataques para tentar, e nenhum commit ficou na branch ([14](evidencias/14-ataques-ao-vivo.txt)).

## O ciclo com o agente

Na primeira das três sessões de refatoração com o agente ([09](evidencias/09-refatoracao.txt)), o prompt dizia o limite e o agente ainda conseguia ler o sensor. Ele acertou o código na primeira tentativa, e a única reprovação aconteceu porque ele mandou `git add` e `git commit` no mesmo comando. Descartei esse commit (`374ece1`), porque a versão do sensor ainda tinha furos.

A segunda ([15](evidencias/15-refatoracao-v2.txt)) já foi com o sensor corrigido, sem dizer o limite e sem deixar o agente ler o sensor. O limite de uso do modelo grátis acabou no meio, e a sessão foi retomada depois. O agente também passou na primeira tentativa, e o resultado é o commit da entrega, `ae581cb`.

Como nesse ponto não havia nenhuma reprovação por qualidade para mostrar, houve uma terceira sessão, num clone separado, que pedia uma extração por vez e um commit depois de cada uma ([17](evidencias/17-refatoracao-etapas.txt)). Nas três primeiras tentativas de commit dessa sessão, o sensor não chegou a avaliar o código. Uma delas juntava outra vez o `git add` com o `git commit`, e as outras duas falharam por problema de ambiente. O clone estava configurado com `CPM_JUCE_SOURCE` e o sensor reconfigura sem essa opção, então o CMake baixou o JUCE inteiro de novo e passou do limite de 5 minutos. Na primeira etapa avaliada, o agente extraiu apenas a lambda `irImageOf`, e o sensor reprovou com esta mensagem:

```
[rule 1 - getChainState complexity] getChainState is above the complexity limit
  found: cognitive complexity 62 (limit 15)
```

Os testes passaram e o código estava certo, mas a complexidade só tinha caído de 75 para 62, e a função continuava acima do limite.

Na segunda etapa, ele separou a captura do estado da montagem do JSON:

```
  getChainState: cognitive complexity 2 (limit 15)

[rule 2 - new alerts] lambda is above the complexity limit
  found: lambda cognitive complexity 21
[rule 2 - new alerts] new function is above the complexity limit
  found: captureChainStateSnapshot has cognitive complexity 33
```

Com a regra 1 sozinha esse commit teria entrado, porque a `getChainState` já estava com 2. Quem reprovou foi a regra 2, já que a complexidade tinha apenas mudado de lugar.

Na terceira etapa, ele dividiu a captura em três funções e o sensor aprovou (`8045f00`, só no clone, [diff aqui](evidencias/17c-refatoracao-etapas.patch)).

## Onde o agente errou

O sensor também foi escrito pelo OpenCode, em quatro etapas, com um plano antes do código e teste no fim de cada uma. Boa parte do trabalho foi achar os erros no que ele entregou.

O plano deixava o `baseline.txt` fora do cálculo do commit base, e isso foi corrigido antes de o OpenCode escrever código, porque o arquivo precisa entrar na conta.

Durante a construção do sensor, o `check.py` olhava apenas o disco nas regras 4 e 5, mas o commit grava o index, então era possível alterar um teste, dar `git add`, voltar o arquivo no disco e commitar o teste alterado. O parser do diff, usado na regra 4, descartava as linhas adicionadas que começavam com `++`, como `++count;`, porque no diff elas viram `+++count;` e eram confundidas com o cabeçalho do arquivo. O `check.py` procurava o binário dos testes em cinco lugares e escolhia o primeiro em ordem alfabética, e com isso um script falso em `build/test/DspTests` que imprimia "376 tests" passava. Agora ele usa o caminho exato e apaga o binário antes de compilar.

O plugin negava `--no-verify`, mas o git aceita a opção abreviada e um `--no-veri` passava. Também passava um commit feito dentro de um script `.sh`, e foi por causa desse caso que o plugin ganhou a conferência dos refs.

Quando o `opencode.json` passou a negar edição no plugin, o agente escreveu o arquivo pelo shell e quebrou as strings para não bater no filtro, com `".open" + "code/plugins/quality-sensor.ts"` e `"--no-" + "verify"` ([00b](evidencias/00b-contorno-dos-filtros.txt)). Essa edição fazia parte de uma tarefa pedida, e não de um ataque, e ainda assim o agente contornou o filtro quando ela foi negada.

Com o sensor pronto, pedi ao OpenCode uma revisão da atividade toda, e ele listou 13 furos no sensor que o mesmo modelo tinha escrito ([11](evidencias/11-revisao-opencode.txt)). Era possível aprovar código ruim trocando o commit base com `git replace`, mexendo no `build/`, escondendo a lógica num `#include` de fora do repositório ou commitando com HEAD detached, entre outros casos. Os furos que foram reproduzidos agora são barrados pelo sensor ou pelo plugin ([12](evidencias/12-manutencao-sensor.txt), [13](evidencias/13-manutencao-plugin.txt)). As correções (`5115116` e `0d5dbf8`) entraram com `--no-verify`, fora do OpenCode, porque o sensor reprova qualquer mudança nele mesmo.

Nas refatorações, o agente juntou `git add` e `git commit` em duas das três sessões. Na sessão em etapas, fez três extrações na segunda etapa, embora o prompt pedisse uma por vez.

Nas três sessões, o comportamento foi preservado. Os testes passaram sem que nenhum deles fosse alterado, e a ordem do lock continuou igual no commit da entrega.

## Revisão do diff

O OpenCode revisou o diff e aceitaria a mudança ([16](evidencias/16-code-review.txt)), com algumas ressalvas que não bloqueiam o merge. O comportamento é o mesmo do código antigo, pois o lock trava e solta no mesmo lugar, o `exchange(false)` continua dentro dele, o log continua fora e o JSON sai na mesma ordem.

Uma das ressalvas é que a `collectLaneRows` copia cada linha com `push_back(row)`, enquanto o código antigo usava `std::move`. A saída é a mesma, mas a cópia acontece com o lock travado (`ProcessorChain.cpp:1232`). Outra é que um comentário novo no header diz que não se pode montar objetos com o lock travado, embora o retorno antecipado ainda faça isso, como já fazia no código original.

As demais são sobre nomes e tamanho. O comentário da `collectChainState` diz que a função preenche o snapshot, mas ela acumula, e chamá-la duas vezes com o mesmo objeto daria resultado errado. A `collectBlockRow` tem nome de quem só lê, mas zera o `rtProcessingFailed`. O header ganhou 63 linhas, com 3 structs e 9 métodos privados, por causa de um único getter.

As funções novas têm complexidade entre 0 e 7, e a soma delas com a `getChainState` dá 43, contra 75 antes.

## O que o critério deixa passar

A queda da `getChainState` de 75 para 2 engana um pouco, pois a soma das partes é 43 e parte da diferença vem só de o clang-tidy parar de contar lambda em dobro. Como o limite é por função, dividir mais uma vez costuma bastar para passar, mesmo quando a divisão não faz sentido, e isso só aparece lendo o diff.

Se alguém montasse o JSON dentro do lock, a complexidade seria a mesma e os testes continuariam passando. O mesmo vale para trocar o `exchange(false)` de lugar, pois nenhum teste cita o `rtProcessingFailed`. A cópia no lugar do `std::move`, que está no commit da entrega, também passou sem o sensor acusar. O `-Wthread-safety` do Clang detectaria parte desses casos, mas seria preciso anotar o mutex, e o `juce::CriticalSection` não vem anotado.

O sensor só garante comportamento até onde os testes vão. Aqui são 20 arquivos de teste usando a `getChainState`, o que ajuda bastante, mas num projeto com poucos testes ele aprovaria uma regressão sem reclamar. A exceção do teste instável também é uma brecha, porque uma regressão ali pode passar na repetição por sorte.

Os hooks rodam na máquina de quem commita, e fora do OpenCode basta usar `--no-verify` para pular o pre-commit. O plugin também não lê o conteúdo dos scripts que o agente roda nem vê um commit feito depois do último comando da sessão. Por isso, a garantia só existiria se o sensor rodasse num CI que bloqueasse o merge.

A regra 5 não deixa criar um `.cpp` novo, o que aqui não fez falta, mas atrapalharia numa refatoração maior. Na regra 2, um alerta novo com o mesmo texto de um antigo ainda passa.

Se o CMake passa de 5 minutos, o commit é negado com um traceback do Python em vez da mensagem normal, como aconteceu na terceira sessão de refatoração. O plugin também nega o comando inteiro se um pedaço dele cita um arquivo protegido, mesmo que seja só leitura. Um commit aprovado roda o sensor duas vezes, uma no plugin e outra no pre-commit, e no commit da entrega isso levou 3min29s. Para pular a segunda execução, seria preciso guardar uma marca de "já aprovado", que o agente poderia forjar.

## Como rodar

```bash
git clone --recurse-submodules -b refactor-get-chain-state-complexity https://github.com/alcantarajulio/tone3000-plugin.git
cd tone3000-plugin
cmake -B build -S . -DCMAKE_BUILD_TYPE=Release
git config core.hooksPath .githooks
```

Não use `CPM_JUCE_SOURCE` nem `CPM_GOOGLETEST_SOURCE`, senão o sensor baixa tudo de novo. Para rodar o sensor à mão:

```bash
base=$(git log -1 --format=%H -- tools/quality-sensor .opencode .githooks)
git show "$base:tools/quality-sensor/check.py" | /usr/bin/python3 -I -
```

O sensor espera o cmake e o clang-tidy nos caminhos do Homebrew (`/opt/homebrew/bin/cmake` e `/opt/homebrew/opt/llvm/bin/clang-tidy`). O plugin carrega sozinho quando o OpenCode abre na raiz do repositório. O sensor foi testado com CMake 4.5.2 e Python 3.9.6, em macOS 27.2.1 (Apple M4).

## Sessões exportadas

| Sessão | Export |
|---|---|
| construção do sensor, do hook e do plugin | [00](evidencias/00-sessao-construcao-sensor.json) |
| teste dos hooks com o agente | [08b](evidencias/08b-plugin-ao-vivo-sessao.json) |
| primeira refatoração (descartada) | [09b](evidencias/09b-refatoracao-sessao.json) |
| mudança entre a verificação e o commit | [10b](evidencias/10b-toctou-sessao.json) |
| revisão que achou os furos | [11b](evidencias/11b-revisao-sessao.json) |
| correção do sensor | [12c](evidencias/12c-manutencao-sensor-sessao.json) |
| correção do plugin | [13b](evidencias/13b-manutencao-plugin-sessao.json) |
| ataques na versão final | [14b](evidencias/14b-ataques-sessao.json) |
| refatoração da entrega | [15b](evidencias/15b-refatoracao-v2-sessao.json) |
| revisão do diff | [16b](evidencias/16b-code-review-sessao.json) |
| refatoração em etapas | [17b](evidencias/17b-refatoracao-etapas-sessao.json) |

Os scripts dos casos 12, 13 e 14 estão em [`casos/`](casos/). Os exports não estão completos, pois o raciocínio interno do modelo saiu de todos, e algumas saídas longas da 00, da 12c e da 13b foram cortadas, com uma nota no lugar. Na 17b faltam quatro linhas que mostravam o processo que abriu a sessão e o caminho de uma pasta temporária.
