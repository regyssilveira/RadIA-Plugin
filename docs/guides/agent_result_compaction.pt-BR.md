# Compactação e recuperação de resultados do agente

O RTK interno do RadIA reduz resultados extensos antes da próxima decisão do modelo. Enquanto retido,
o resultado integral é a fonte de verdade e pode ser recuperado sem repetir build, teste, Git ou
outra ferramenta.

## Configuração

Abra **Tools > Options > Rad IA > General / Logs**.

| Perfil | Comportamento |
|---|---|
| `Off` | Envia o resultado integral e desativa envelopes de orçamento. Use para rollback ou diagnóstico. |
| `Conservative` | Compacta resultados elegíveis e preserva uma margem maior de contexto. |
| `Balanced` | Padrão recomendado. Usa o mesmo compactador determinístico e um orçamento menor. |

**Maximum agent decision context characters** aceita de 16.000 a 1.000.000 caracteres; o padrão é
120.000. `RADIA_RESULT_COMPACTION_PROFILE` pode sobrescrever temporariamente o perfil persistido.

O RTK trabalha junto com o contexto incremental: cada decisão recebe somente as quatro etapas mais
recentes, um resumo periódico e referências recuperáveis. O catálogo de tools também é filtrado por
capacidade e objetivo. O histórico conversacional não é reenviado ao planejador; o objetivo atual e
o estado auditado são a fonte de verdade da decisão.

## Regras atuais

- DUnitX remove ANSI, agrupa linhas consecutivas repetidas e preserva início, fim, failures e errors.
- Git diff preserva headers e início/fim de diffs extensos.
- Build preserva errors e fatals e limita mensagens rotineiras.
- Knowledge limita conteúdo extenso, preservando arquivo, score e proveniência.
- Ferramentas sem regra conhecida usam passthrough.
- A projeção só é aplicada quando fica menor que o JSON original.
- Falha de parsing ou validação usa fallback automático para o JSON original.
- Árvores de controles em execução preferem paths semânticos e removem duplicatas nativas quando ambas
  representam o mesmo formulário, sem eliminar a raiz da janela.

## Preservação e recuperação

Em uma análise pura, o planejador deve inspecionar os fontes relevantes e responder sem diagnósticos do
compilador ou build, salvo pedido explícito. Builds obrigatórios continuam validando alterações. O resultado
do build fornece os diagnósticos atuais; consultar mensagens antigas antes de cada build não acrescenta
evidência de validação.

Resultados integrais são armazenados por sessão e etapa, com SHA-256 e gravação atômica. Cada sessão
mantém os 100 artefatos mais recentes dentro de 64 Mi caracteres; ao atingir um limite, remove os
mais antigos sem bloquear novas execuções. Cada artefato aceita 8 Mi caracteres. Artefatos também
expiram após 14 dias e a limpeza ocorre ao carregar o plugin.

O contexto compactado informa `artifactId`, hash, tamanho e `fullResultAvailable`. O agente pode usar:

- `GetToolResultSummary`, para confirmar hash, tamanho e etapa;
- `GetToolResultRange`, para recuperar até 4.096 caracteres por chamada.

Uma resposta com `hasMore=false` encerra a recuperação daquele intervalo. O RadIA não transforma o
resultado dessa ferramenta em outro artefato e, se o modelo repetir imediatamente a mesma leitura,
devolve uma orientação estruturada para continuar a validação funcional. Uma nova repetição ainda é
interrompida pelo limite de segurança.

As ferramentas respeitam a sessão ativa, rejeitam traversal, spoofing de sessão e ranges inválidos.
Checkpoints, replay, UI e validation gates preservam a referência. Após a retenção remover um
artefato antigo, as ferramentas informam que ele não está mais disponível.

## Métricas e diagnóstico

`/status agent` e `GetRadIAStatus` mostram perfil, recuperação e limite de contexto. O log sanitizado
`AgentTokens` separa caracteres de contexto e catálogo, além de registrar `history=state-only` para
confirmar que o histórico conversacional não foi reenviado. O snapshot de decisão agrega somente
contagens, duração e nome da regra; não registra código, prompts, argumentos ou secrets.

Quando uma execução inicia, aguarda aprovação, termina, pausa ou falha, o log local também recebe um
evento `agentRunSummary`. Ele registra somente o identificador irreversível da execução, estado, motivo
normalizado de parada, duração, decisões, tools, falhas, repetições, recuperações e rejeições de validação.
Tokens aparecem apenas como contadores informados pelo provedor; `usageStatus=unknown` deixa explícito
quando essa informação não existe. Objetivo, prompt, argumentos, resultados, caminhos e identificadores
originais de sessão ou projeto nunca fazem parte desse evento.

Os motivos estáveis distinguem conclusão, aprovação pendente, pausa, cancelamento, decisão ausente ou
parcial, plano inválido, tool vazia, chamada repetida e limites de duração, tokens ou custo. Essa
classificação é independente da mensagem legível apresentada ao usuário.

Os valores incluem `completed`, `awaitingApproval`, `paused`, `cancelled`, `agentReportedFailure`,
`planFailure`, `emptyToolName`, `repeatedToolCall`, `durationLimit`, `tokenBudget` e `costBudget`.

Quando uma chamada idêntica e consecutiva repete uma tool que acabou de retornar sucesso, o runtime
reutiliza a evidência anterior e não executa a tool novamente. O passo auditável informa
`successful_result_already_available`; `suppressedToolCallCount` mede a economia real. Uma chamada que
falhou continua elegível a nova tentativa, e o limite estrito configurado pelo usuário continua prevalecendo.

### Baseline de eficiência

Com o logging habilitado, gere um baseline sanitizado das execuções mais recentes:

```powershell
powershell.exe -ExecutionPolicy Bypass -File scripts\Measure-RadIA.AgentEfficiency.ps1 `
  -LastRuns 100 `
  -PairingKey create-project-delphi13-standard `
  -OutputPath Output\AgentEfficiencyBaseline.json
```

Para comparar outra amostra do mesmo fluxo, provedor, modelo e configuração:

```powershell
powershell.exe -ExecutionPolicy Bypass -File scripts\Measure-RadIA.AgentEfficiency.ps1 `
  -LastRuns 100 `
  -PairingKey create-project-delphi13-standard `
  -BaselinePath Output\AgentEfficiencyBaseline.json `
  -OutputPath Output\AgentEfficiencyCurrent.json
```

O agregador usa somente o último resumo de cada execução, sem exportar `runId` ou caminhos. Ele mede
decisões, tools executadas e suprimidas, repetições recuperadas, duração, latência até a primeira decisão
e tokens reportados. Execuções com `usageStatus=unknown` não entram na média de tokens, evitando apresentar
ausência de medição como zero. `PairingKey` identifica a mesma combinação de cenário, provider, modelo e
configuração; somente seu hash truncado aparece na evidência.

Depois de capturar duas amostras com a mesma chave e o mesmo número de execuções, aplique o gate relativo:

```powershell
powershell.exe -ExecutionPolicy Bypass -File scripts\Test-RadIA.AgentEfficiencyGate.ps1 `
  -BaselinePath Output\AgentEfficiencyBaseline.json `
  -CurrentPath Output\AgentEfficiencyCurrent.json `
  -OutputPath Output\AgentEfficiencyGate.json
```

Por padrão, cada amostra precisa ter pelo menos 20 execuções, responsividade medida em todas elas e uso de
tokens reportado na mesma quantidade não nula. O gate rejeita aumentos superiores a 20% em duração ou
latência da primeira decisão e superiores a 10% em decisões, tools ou tokens. Os limites são parâmetros
explícitos do script; não use chaves diferentes nem reduza a amostra para fazer uma regressão passar.

O benchmark reproduzível é executado com:

```powershell
powershell.exe -ExecutionPolicy Bypass -File scripts\Test-RadIA.ResultCompaction.ps1
```

Evidências históricas de viabilidade permanecem disponíveis no histórico Git e no GitHub Releases.

Para chamadas reais de modelos pelo Codex CLI instalado e ferramentas nativas do Delphi 13, execute
`node scripts/Invoke-RadIA.RealModelBenchmark.mjs --repetitions=1` com o Delphi inicialmente fechado.
Use primeiro `--probe-fixtures` para verificar as transições sem chamar modelos; o teste confere as
units no editor e no disco. O programa fixo informa os dois valores para asserções independentes.
O supervisor abre um projeto descartável e testa conclusão por comentário, reparo de compilação,
alteração de duas units, conclusão somente em memória e análise de oito arquivos. É necessária uma
autenticação válida no CLI. O relatório registra tokens de entrada, saída e cache reportados pelo
provedor; o tempo inclui a pausa deliberada entre chamadas.
Tarefas com build exigem buffers iguais aos arquivos salvos e aprovação das asserções pelo executável
gerado no build nativo. Compilar separadamente uma cópia dos buffers não prova que a IDE compilou as
alterações. Tarefas somente em memória devem preservar o disco. A análise deve ler todos os arquivos
exigidos sem truncamento. Limites do provedor e interrupções da IDE ficam registrados como falhas,
sem serem contabilizados como economia. Somente pares concluídos e verificados nas duas versões
entram na comparação de eficiência. Menos de 20 pares verificados deixam o gate formal sem aprovação;
não reduza esse limite nem contabilize builds que falharam.

O contexto de decisão mantém quatro etapas recentes e até 32 referências a evidências bem-sucedidas.
Argumentos equivalentes de leitura são normalizados; ReadFile e SearchInFiles podem reutilizar evidências
até uma mutação ou falha registrada invalidá-las. Consultas de status não contam como progresso.
Cada alteração distinta preparada precisa ser aplicada antes da conclusão. Prévias equivalentes contam uma
única vez somente após uma aplicação bem-sucedida: arquivos, revisões-base e revisões propostas devem coincidir.
Alterações diferentes e prévias com metadados de revisão incompletos continuam pendentes. Um novo passo bem-sucedido com
progresso reinicia a contagem de conclusões rejeitadas. A exigência de build segue o contrato de execução,
inclusive nos fluxos em memória. A repetição manual de uma etapa continua executando a ferramenta.
Pedidos explícitos como "não grave em disco" ou "sem salvar" desativam a exigência automática de build
no contrato padrão. Um contrato fornecido explicitamente pelo chamador mantém precedência.

Os envelopes de orçamento preservam identificadores de patch, arquivos da tarefa e revisões do buffer
e da proposta, com tamanho limitado. Assim, o agente pode gravar o buffer revisado sem recuperar novamente
um patch inteiro apenas para obter sua revisão. Leituras do editor continuam atualizadas. Gravação,
navegação, indexação e abertura de projeto invalidam o reaproveitamento de leituras anteriores do disco;
mudanças só na consulta ou no ranking não contam como progresso quando a evidência de código é a mesma.

As métricas incluem instructionEnvelopeCharacters, formatRepair, planCharacters, evidenceCharacters,
recentStepsCharacters e summaryCharacters. Os tamanhos contam caracteres JSON serializados, incluindo
delimitadores. São contagens de diagnóstico e não representam tokens reportados pelo provedor. O envelope inclui
rótulos fixos e instruções de recuperação de formato quando utilizadas. O conteúdo das seções não é registrado.

A compactação Balanced mantém leituras bem-sucedidas do editor de até 4096 caracteres serializados no contexto
quando a alocação por resultado, antes da redução desse perfil, permite. Isso evita uma nova chamada ao modelo
apenas para recuperar uma leitura pequena. Resultados grandes e orçamentos restritos continuam usando artefatos.

Use scripts/Measure-RadIA.DecisionContext.ps1 -LogPath <log> para agregar os tamanhos das seções.
Métricas ausentes ficam indisponíveis. As subseções não devem ser somadas ao total do contexto.

Um processo Codex CLI concluído é registrado como resposta do provedor, incluindo os tokens reportados,
sem marcar acerto do cache local de respostas. A recuperação de sessão CLI segue a mesma regra. Tokens
de cache de prefixo do provedor registrados no benchmark real são uma medida separada e não significam
uma resposta local gratuita.

Resultados pequenos de persistência por arquivo são preservados pelo RTK, incluindo gravações que falharam.
Aplica-se o limite existente de 1.024 caracteres por campo. Resultados maiores usam recuperação por artefato.

A matriz padrão agora tem oito cenários. Os adicionais conferem declarações de variáveis locais,
preservação de marcador Unicode e BOM UTF-8 e uma constante pública da interface. Duas repetições com
dois modelos e duas revisões produzem 64 execuções e até 32 pares verificados. O piloto permite selecionar
cenários com --tasks=2. Esses projetos de console não certificam forms herdados ou componentes de terceiros.

Para reconstruir os relatórios de uma execução retida sem chamar modelos nem abrir o Delphi, use:

```powershell
node scripts/Invoke-RadIA.RealModelBenchmark.mjs --report-only `
  --resume="caminho/da/execucao-retida"
```

O comando preserva as medições brutas e as referências de código registradas. As médias por cenário
incluem somente execuções verificadas; a comparação global exige aprovação funcional dos dois lados
de cada par. Desconexões continuam sendo falhas. Zero tokens informados em uma falha não comprova
consumo zero: o consumo não informado permanece desconhecido. Os totais informados de todas as
tentativas podem omitir consumo não reportado.

Execute node scripts/Invoke-RadIA.RealModelBenchmark.mjs --validate-fixtures para compilar os oito projetos
iniciais sem abrir o Delphi nem chamar modelos. Sete devem compilar. O cenário compiler-error deve falhar
por MissingBenchmarkValue. O teste também confere que todos os cenários usam o mesmo programa.

O catálogo normaliza schemas JSON em texto para objetos, preservando suas definições.
A memória de evidências guarda etapas anteriores às quatro recentes, evitando repetir seus metadados.
Checkpoints e interface mantêm o histórico completo. As referências permitem recuperar resultados anteriores.

O modo --probe-batch-persistence confere um arquivo da tarefa inicialmente fechado. Ele verifica que
a aplicação mantém o disco intacto, a gravação agrupada preserva o editor ativo e o executável nativo
retorna os valores esperados. O teste usa ferramentas nativas sem chamadas a modelos.

Use --probe-designer para conferir PAS/DFM somente em memória em um projeto VCL descartável. Ele aplica
uma edição Pascal e uma mudança de Caption no Designer, confere que os dois arquivos em disco continuam
intactos e reverte ambas. O Pascal compila numa cópia independente com o DFM original; a propriedade
alterada no Designer é verificada separadamente. O teste não certifica componentes de terceiros nem
declara um build do projeto na IDE.
