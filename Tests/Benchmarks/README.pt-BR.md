# Benchmark com modelos reais

Este harness executa o runtime nativo do agente com modelos autenticados do Codex CLI e ferramentas
MCP reais do Delphi 13. Não publica pacotes nem altera configurações dos provedores.

Execute na raiz do repositório, após fechar o Delphi:

```powershell
node scripts/Invoke-RadIA.RealModelBenchmark.mjs --pilot --models=gpt-5.6-luna
node scripts/Invoke-RadIA.RealModelBenchmark.mjs
node scripts/Invoke-RadIA.RealModelBenchmark.mjs --pilot --models=gpt-5.6-sol --tasks=0,1
node scripts/Invoke-RadIA.RealModelBenchmark.mjs --probe-save-build
```

A matriz completa tem dois modelos, cinco cenários, duas repetições e ambas as revisões do código.
A ordem alterna entre baseline primeiro e candidato primeiro. Ambas as variantes têm o mesmo
limite de decisões e timeout. O acesso usa a sessão autenticada existente e consome tokens reais.
Os padrões ficam registrados em `manifest.json`; a disponibilidade depende da conta.

Os cenários cobrem conclusão por comentário, correção de compilação, edição de duas units,
alteração somente no editor e análise de múltiplos arquivos sem edição. Todos os arquivos pertencem
a um projeto descartável em `Output/Validation`. O supervisor restringe alterações às units da tarefa.
A aprovação é previamente autorizada nesse ambiente controlado; o benchmark não mede os diálogos
interativos de permissão.

A conclusão exige status nativo `completed` e verificação independente. Os buffers editados são
copiados para outro diretório, compilados e executados com asserções. Tarefas somente no editor
também exigem conteúdo em disco intacto. Análises exigem o total correto e arquivos intactos.
Falhas precoces nunca contam como economia. Falhas do provedor invalidam a comparação.

O transporte CLI acrescenta tokens de sistema e pode executar ferramentas de leitura; essas chamadas
são registradas separadamente das ferramentas do runtime nativo. Os tokens vêm dos eventos reais
do provedor, sem estimativa por caracteres. Consumo não informado em requisições com falha não pode
ser medido. Os cenários não comprovam comportamento com componentes visuais de terceiros ou todos
os fluxos da IDE.
As requisições têm intervalo deliberado de dez segundos; as durações não representam a latência
da interface em produção. A sonda de gravação e build não usa modelo e verifica o mesmo buffer
corrigido antes e depois de gravar apenas o arquivo descartável da tarefa. Ela restaura esse
arquivo após registrar os resultados.

Resultados, snapshots, logs de compilação e relatórios agregados ficam no diretório datado da execução.
Pilotos, falhas de preparação e sondagens iniciais não devem compor a amostra final.
Os arquivos usam CRLF, conforme exigido pelo RAD Studio. Os índices são 0: comentário,
1: erro de compilação, 2: duas units, 3: somente editor e 4: análise. Uma execução completa
interrompida pode ser retomada com `--resume=Output/Validation/RealModelBenchmark/run-<timestamp>`;
os resultados existentes são preservados. O histórico de manifests registra as revisões do supervisor
nas retomadas. Uma conexão da bridge rejeitada antes da entrega pode ser repetida; gravações com
resultado incerto não são repetidas automaticamente.

Inglês: [README.md](README.md).
