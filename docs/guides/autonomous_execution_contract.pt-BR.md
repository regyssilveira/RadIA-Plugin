# Contrato de execução autônoma

Toda execução nativa iniciada com `/agent run` recebe um contrato local e imutável para aquela sessão.
O contrato complementa os limites de etapas, repetição, duração, tokens, custo e contexto já existentes.

## Limites adicionais

O contrato padrão limita a execução a 32 arquivos afetados e 20 operações mutáveis, produzindo um
resumo a cada cinco etapas. O runtime verifica operações e caminhos conhecidos antes de chamar uma
tool; se uma resposta revelar arquivos adicionais além do limite, a execução também pausa imediatamente.

O resumo periódico registra quantidade de etapas, operações mutáveis, arquivos afetados e última tool.
Ele é armazenado no checkpoint e reaparece depois de `/agent resume`.

## Critérios e gates

O contrato contém critérios de conclusão explícitos e flags para build e testes obrigatórios. No contrato
padrão, qualquer mutação exige um `BuildProject` aprovado depois da última alteração. Jornadas que
habilitam o gate de testes também exigem uma execução DUnitX posterior à mutação. Testes executados e
reprovados sempre bloqueiam a conclusão.

Uma tentativa prematura de concluir retorna ao loop com uma instrução de recuperação. Três tentativas
consecutivas sem cumprir os gates encerram a execução como falha.

## Pausas seguras

O runtime pausa, sem ampliar permissões, quando:

- a próxima operação ou arquivo conhecido excederia o contrato;
- uma tool retorna ambiguidade, solicitação inválida, conflito ou precondição concorrente;
- o usuário solicita pausa.

A retomada carrega limites, critérios, gates, uso acumulado, resumo e etapas diretamente do checkpoint.
Checkpoints antigos sem o novo bloco recebem o contrato padrão; valores ausentes nunca são convertidos em
limites mais amplos.

## Buffers vivos e compilação em disco

Para vários arquivos conhecidos, `GetEditorContent` aceita `fileNames` (1–16 arquivos) sem trocar
o editor ativo. Prefere buffers vivos e permite somente arquivos abertos ou units do projeto ativo.
`maxTotalCharacters` limita o conteúdo de código acumulado (padrão 32768, máximo 65536);
`maxCharacters` continua limitando cada arquivo. Confira as revisões, `truncated` e
`remainingFileNames` antes de considerar a leitura completa. Sem `fileNames`, permanece a leitura do buffer ativo.

Para um arquivo conhecido, o agente nativo usa `NavigateToFile` e `GetEditorContent` para ler o buffer
e sua revisão exatos, sem indexar o projeto apenas para reconstruir o código. Após aplicar um patch
que exige build, grava somente os arquivos da tarefa com `SaveActiveFile` antes de `BuildProject`.
Os argumentos opcionais `fileName` e `expectedRevision` rejeitam troca do arquivo ativo ou revisão
desatualizada antes da gravação; chamadas diretas legadas sem argumentos continuam funcionando.
As políticas existentes de consentimento permanecem aplicáveis. Buffers alheios à tarefa não devem ser gravados.
O runtime impede o build em disco quando um resultado nativo de `ApplyPatch` identifica um buffer
da tarefa ainda não gravado, retornando `unsaved_task_buffers` com orientação de persistência.
Gravar o arquivo identificado satisfaz esse requisito. Não há gravação silenciosa nem ampliação do consentimento.

Objetivos explicitamente somente em memória ocultam a gravação no catálogo e rejeitam tentativas
de salvar no runtime. O contrato padrão dispensa build em disco. Uma decisão com JSON malformado
recebe no máximo uma solicitação de reparação do formato, usando o mesmo estado e sem repetir
ferramentas já aplicadas. Ambas as tentativas mantêm tokens reportados e métricas de decisão.
Erros do provedor, timeouts e cancelamentos não acionam essa reparação.

Buscas que retornam as mesmas revisões e conteúdos não contam como progresso novo apenas porque
a consulta ou o ranking mudou. Buffers são lidos novamente, sem cache cego diante de edições do usuário.
Gravação, navegação, indexação e abertura de projeto invalidam o reaproveitamento de leituras anteriores do disco.

## Relatório final

Execuções concluídas, canceladas ou com falha incluem `finalReport` no snapshot. O relatório reúne estado,
mensagem, etapas, operações, arquivos afetados, resultado do build, contagens DUnitX e pendências. Essa
evidência usa apenas os resultados de tools já autorizadas e não executa validações adicionais.

Para vários buffers conhecidos, o agente pode usar PrepareMultiFilePatch e ApplyMultiFilePatch, seguidos
de SaveTaskFiles e do build exigido. Cada arquivo continua sujeito à conferência de revisão e persistência
da tarefa. RevertMultiFilePatch altera buffers e não equivale a salvá-los. Salve as revisões resultantes
antes de outro build em disco. Tarefas somente em memória aplicam ou revertem sem salvar nem compilar.

Para um arquivo da tarefa identificado explicitamente e alterado pelo agente nativo, SaveActiveFile e SaveTaskFiles
fixam a revisão pedida na revisão do patch ou reversão bem-sucedida quando nenhuma leitura posterior observou
conteúdo diferente. Isso corrige erros de transcrição do modelo sem ampliar o consentimento. A gravação atômica
nativa continua rejeitando edições concorrentes. Chamadas sem revisão, nomes implícitos, arquivos já gravados e
revisões exigidas explicitamente no objetivo mantêm o comportamento existente. O histórico local preserva os
argumentos pedidos e executados; o contexto de decisão usa os executados. A métrica argumentsNormalized registra
somente se essa normalização ocorreu.

Correções FireDAC, operações atuais do Designer e outras tools que alteram fontes invalidam builds,
testes e leituras reutilizáveis anteriores. Reaplicar um patch não comprova persistência. A proteção
do build em disco exige gravações explícitas bem-sucedidas após patches simples, agrupados e alterações
ou reversões FireDAC.

A decisão da última chamada BuildProject ou aplicação de patch pode incluir completionMessage.
A mensagem só é usada após sucesso, sem cancelamento ou pausa pendente e com todas as validações de
conclusão aprovadas. Build ou testes ainda exigidos mantêm a execução ativa. Outras ferramentas e
provedores anteriores continuam com decisão separada. A mensagem não deve afirmar detalhes não observados.

Repetir a preparação de uma alteração não exige aplicar prévias equivalentes duplicadas. Somente uma aplicação
bem-sucedida com os mesmos arquivos, revisões-base e revisões propostas satisfaz essas prévias. Alterações diferentes,
metadados incompletos e aplicações que falharam continuam bloqueando a conclusão. Copie o identificador exato ao repetir.
