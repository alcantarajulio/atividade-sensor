# Análise do problema: complexidade de `getChainState`

## Projeto e ponto de partida

O projeto é o [tone3000-plugin](https://github.com/tone-3000/tone3000-plugin), um plugin de áudio em C++ com JUCE e licença MIT, que roda modelos do Neural Amp Modeler. Parti do commit `39e0060` da branch `main`. Nesse commit, o build do alvo `DspTests` passa e os 376 testes do GoogleTest também passam (`01-baseline-testes.txt`).

A ferramenta de análise estática é o `clang-tidy` 23.1.7 (LLVM do Homebrew), com a verificação `readability-function-cognitive-complexity`. A complexidade cognitiva soma um ponto para cada desvio do fluxo linear (`if`, laço, `catch`, operador lógico encadeado) e soma pontos extras para cada nível de aninhamento. A ideia é medir o esforço de quem lê o código, e não o número de caminhos possíveis.

## Medição

Com limite 15, o `clang-tidy` aponta quatro funções em `plugin/src/ProcessorChain.cpp` (`02-baseline-complexidade.txt`):

| Função | Linha | Complexidade cognitiva |
|---|---|---|
| `TONE3000Processor::getChainState` | 1163 | 75 |
| lambda dentro de `getChainState` (`copyLane`) | 1232 | 21 |
| `makeToneSummary` | 170 | 25 |
| `refreshToneMetadata` | 675 | 16 |

O alvo é o `getChainState`, com 293 linhas (1163 a 1455) e cinco vezes o limite. As duas outras funções ficam como alertas da base.

Deixei de lado as funções mais complexas do plugin, `processLane` e `processBlock` em `Processor.cpp`. As duas rodam no thread de áudio, onde uma refatoração pode introduzir alocação de memória ou custo de chamada, e esse risco não aparece nos testes. O `getChainState` roda no thread da interface, que consulta o estado da cadeia de efeitos para desenhar a tela.

## Por que a complexidade prejudica esse trecho

A função acumula quatro responsabilidades. Primeiro, ela declara dentro do próprio corpo a struct `BlockRow`, com 22 campos. Segundo, com o `chainMutex` travado, ela lê a revisão do estado, sai cedo quando nada mudou e copia as quatro listas de blocos (`head`, `left`, `right` e `tail`), além de uns 15 indicadores guardados em variáveis locais soltas. Terceiro, ela decide bloco a bloco o que copiar: um bloco INSERT sai cedo, um bloco IR calcula se roda em estéreo ou mono, e um bloco NAM lê os níveis de calibração e descarta valores não finitos. Quarto, depois de soltar o lock, ela monta o objeto JSON que vai para a interface, com mais de 40 propriedades, metade delas condicionais.

Quem precisa mudar qualquer uma dessas partes tem de ler as quatro. Os 15 indicadores soltos funcionam como uma struct que não existe. E nenhuma parte pode ser testada isoladamente: os testes só alcançam a função inteira, pela interface pública do processador.

## O número 75 é um falso positivo?

Em parte, o número exagera. O `clang-tidy` soma a complexidade das lambdas internas na função que as contém, com um ponto extra de aninhamento para cada uma. Conferi esse comportamento num arquivo mínimo:

```cpp
int f(int a, int b) {
  auto g = [&](int x) {
    if (x > 0) { if (x > 1) { if (x > 2) return 1; } }
    return 0;
  };
  return g(a) + g(b);
}
```

A lambda sozinha tem complexidade 6, e a função `f`, que não tem nenhum desvio próprio, recebe 9. O `getChainState` tem três lambdas (`irImageOf`, `copyLane` e `serializeChain`), então o 75 conta duas vezes um código que o autor já tentou dividir em partes.

Mesmo assim, o problema é real. Duas das três lambdas dividem o código só na aparência. A `irImageOf` e a `copyLane` capturam o escopo inteiro por referência (`[&]`), e a `copyLane` escreve em `stereoIr`, uma variável da função externa. Elas compartilham estado em vez de isolar responsabilidades. A `copyLane` também tem 21 pontos por conta própria, porque mistura num único laço a regra de cada tipo de bloco. Se o `clang-tidy` deixasse de somar as lambdas, a parte própria da função ficaria no limite ou logo acima dele. Pela minha conta à mão, ela fica perto de 16. E a função continuaria com as mesmas quatro responsabilidades. Por isso não trato o alerta como falso positivo.

## O que a refatoração precisa preservar

O comentário no início da função explica uma decisão de concorrência. A cópia dos dados acontece com o `chainMutex` travado, mas a montagem dos objetos `juce::DynamicObject`, que faz muitas alocações pequenas, só acontece depois de soltar o lock. Assim, a interface nunca segura o thread de áudio esperando o lock enquanto aloca memória.

Há também uma ordem sutil no tratamento de falhas. A função zera o indicador `rtProcessingFailed` com `exchange(false)` enquanto o lock está travado, e escreve o log da falha só depois de soltar o lock. A saída antecipada, quando a revisão não mudou, acontece antes dessa troca. Então, se nada mudou, a falha fica guardada para a próxima chamada.

Uma refatoração pode quebrar qualquer um desses dois comportamentos sem que nenhum teste falhe. Esse é um limite do critério automático, e volto a ele na análise crítica.
