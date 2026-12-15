# Referência completa das configurações

Este é o catálogo central das opções exibidas em **Tools > Options > Rad IA**. Use `Ctrl+F` para
procurar o texto de uma aba, campo ou botão exatamente como aparece na IDE. Para um roteiro inicial,
consulte o [manual do usuário](../guides/user_manual.pt-BR.md); para problemas, consulte a
[solução de problemas](../guides/troubleshooting_agentic_platform.pt-BR.md).

O terminal acompanha o tema da IDE sem configuração adicional. Texto e fundo padrão mudam juntos;
cores ANSI explícitas são preservadas. Veja [aparência do terminal](../guides/terminal.pt-BR.md#aparência-e-legibilidade).

O chat mantém a página ao mover ou redimensionar a janela.
A identificação do painel nativo é mantida quando o Delphi recria a janela, sem configuração
adicional. Use os controles de janela do Delphi para mover ou acoplar o painel. Consulte o
[acoplamento do chat](../guides/user_guide_chat_sessions.pt-BR.md#acoplar-e-desacoplar-o-chat)
para recuperação de conteúdo vazio e limites do estado em memória.


O menu com ícone de cérebro no rodapé reúne **Provider**, **Model** e **Thinking**. Veja
[como escolher o modelo](../guides/user_guide_chat_sessions.pt-BR.md#escolher-provedor-modelo-e-raciocínio).


A barra **Thinking** possui quatro posições: **Low**, **Medium** (padrão), **High** e **Extra high**.
As setas mudam um nível; Home/End escolhem os extremos. A mudança afeta a próxima mensagem, sem
enviá-la. O suporte de esforço pelo provedor/modelo continua seguindo o executor efetivo.

O seletor mostra modelo + cérebro até **620 px** e somente o cérebro até **360 px**.
O hint e o nome acessível preservam a seleção completa de provedor/modelo/esforço.

Os modelos são agrupados por provedor configurado; a busca considera ambos os nomes. A seleção
muda o par provedor/modelo. Grupos inativos usam catálogos fallback registrados, sem varredura de rede.

## Como usar esta referência

- **Quando alterar** explica a situação prática que justifica a opção.
- **Efeito e cuidados** explica o comportamento, dependências e impacto de segurança.
- Campos de segredo são protegidos localmente com Windows DPAPI e nunca devem ser colocados em logs,
  prompts, templates ou capturas de tela.
- Alterações de provider e modelo são recarregadas ao salvar; não é necessário reiniciar o Delphi.

## Providers

### Opções comuns a providers de IA

| Opção | Quando alterar | Efeito e cuidados |
|---|---|---|
| API Key | Ao conectar uma conta por chave | Autentica chamadas ao provider. É armazenada com DPAPI. A cobrança e os limites pertencem à conta do provider. |
| Obter API Key | Quando ainda não possui uma chave | Abre a página oficial do provider. O RadIA não cria, lê ou transmite a chave até o usuário inseri-la. |
| Temperature (0.0 - 1.0) | Para respostas mais determinísticas ou criativas | Valores baixos reduzem variação; valores altos ampliam variação. **Auto (Smart Parameters)** pode assumir esse ajuste. |
| Max Output Tokens | Para limitar explicitamente uma resposta | Vazio por padrão: o RadIA não impõe limite e usa o padrão do provider. Não representa a janela de contexto nem um limite de cobrança. |
| Timeout (seconds) | Quando o provider ou a rede exige mais tempo | Cancela a espera local após o limite; não altera limites do serviço remoto. |

### Gemini

| Opção | Quando alterar | Efeito e cuidados |
|---|---|---|
| Connection Method | Para escolher **API Key (BYOK)** ou **Web Login** | A chave usa a API do Google; o login usa a sessão autorizada pelo fluxo do provider. |
| Sign In with Google / Sign Out | Para iniciar ou encerrar a sessão web | Abre o login oficial e atualiza a sessão local. Salve a configuração depois de trocar o método. |

### OpenAI

| Opção | Quando alterar | Efeito e cuidados |
|---|---|---|
| Connection Method | Para escolher **API Key (BYOK)** ou **ChatGPT Pro via Codex CLI** | API key usa HTTP e cobrança da plataforma API. ChatGPT Pro usa a sessão e a cota do Codex CLI, inclusive com orquestração RadIA native. Configurações OAuth legadas são migradas automaticamente. |
| Configure Codex CLI login | Antes de usar ChatGPT Pro | Abre o cliente Codex em **CLI & MCP**, onde **Start login**, **Logout** e **Diagnose** controlam e verificam a sessão compartilhada. |
| Custom Base URL (optional) | Somente para endpoint compatível com OpenAI | Vazio usa o endpoint oficial. Informe a URL base completa, incluindo `/v1` quando o serviço exigir. |
| Sign In with ChatGPT / Sign Out | Para autorizar ou encerrar o transporte OAuth | Exige um Codex CLI resolvido em **CLI & MCP**. Não instala npm automaticamente sem confirmação. |

### Claude, DeepSeek, Groq, OpenRouter, Alibaba Qwen e Mistral AI

Essas abas usam **API Key** e as três opções avançadas comuns. Selecione o provider somente depois de
salvar uma chave válida. O link **Obter API Key** abre a página oficial correspondente.

Nos modelos Claude 5, o RadIA não envia `temperature`, `top_p` ou `top_k`, porque a API da
Anthropic rejeita parâmetros de amostragem não padrão nesses modelos. Use instruções no prompt do
sistema para orientar estilo, criatividade ou determinismo ao trabalhar com Claude. Na aba Claude,
o campo de temperatura fica desabilitado e é mantido apenas como valor local legado.

### Ollama e LM Studio

| Opção | Quando alterar | Efeito e cuidados |
|---|---|---|
| Server URL | Ao usar um servidor local ou de rede | Informe esquema, host e porta, por exemplo `http://localhost:11434`. HTTP deve ser usado somente em loopback ou rede confiável. |

Esses providers não exigem CLI nem chave de nuvem. O catálogo de modelos vem do servidor configurado;
se ele não responder, verifique processo, porta, firewall e URL.

### GitHub Copilot

| Opção | Quando alterar | Efeito e cuidados |
|---|---|---|
| GitHub User Token | Quando já possui um token compatível | O token é protegido com DPAPI. Use apenas tokens da própria conta. |
| Conectar Conta do GitHub | Para autorizar pelo device flow | Exibe o código e abre o fluxo oficial do GitHub; o RadIA salva o token após autorização. |
| Importar do VS Code | Quando o VS Code já possui uma sessão válida | Importa as credenciais locais compatíveis. Não modifica a configuração do VS Code. |

### Azure OpenAI

| Opção | Quando alterar | Efeito e cuidados |
|---|---|---|
| API Key | Ao conectar o recurso Azure | Chave do recurso, protegida com DPAPI. |
| Endpoint Base URL | Sempre que configurar o Azure | URL completa do recurso, como `https://recurso.openai.azure.com`. |
| Deployment Name | Sempre que configurar o modelo | Nome do deployment criado no Azure, não necessariamente o nome do modelo base. |
| API Version | Quando exigido pelo deployment | Versão enviada no parâmetro `api-version`; use uma versão aceita pelo recurso. |

### AWS Bedrock

| Opção | Quando alterar | Efeito e cuidados |
|---|---|---|
| AWS Access Key ID / Secret Access Key | Ao usar credenciais explícitas | Use uma identidade com o menor conjunto de permissões necessário. Os valores sensíveis são protegidos localmente. |
| AWS Session Token | Para credenciais temporárias | Obrigatório quando a credencial STS inclui token; deixe vazio para chave duradoura. |
| AWS Region | Sempre que configurar Bedrock | Região que disponibiliza o modelo e na qual a conta possui acesso, por exemplo `us-east-1`. |
| IAM Console | Para criar ou revisar permissões | Abre o console oficial. O RadIA não altera políticas IAM. |

### Descoberta e modelos de fallback

Ao salvar ou trocar o provider, o RadIA solicita a lista atual ao transporte compatível. A lista é
atualizada imediatamente, sem reiniciar o Delphi. Se a descoberta não estiver disponível ou
falhar, o RadIA usa os fallbacks abaixo; eles não garantem acesso, pois conta, plano, região e
endpoint continuam determinando quais modelos podem ser chamados.

| Provider | Fallbacks distribuídos |
|---|---|
| Google Gemini | `gemini-3.6-flash`, `gemini-3.5-flash`, `gemini-3.5-flash-lite` |
| OpenAI | `gpt-5.6-terra`, `gpt-5.6-sol`, `gpt-5.6-luna` |
| Anthropic Claude | `claude-sonnet-5`, `claude-opus-5`, `claude-fable-5` |
| DeepSeek | `deepseek-chat`, `deepseek-reasoning` |
| Groq | `llama-3.3-70b-versatile`, `mixtral-8x7b-32768`, `gemma2-9b-it` |
| OpenRouter | `google/gemini-2.5-pro`, `meta-llama/llama-3.3-70b-instruct`, `deepseek/deepseek-r1` |
| Alibaba Qwen | `qwen2.5-coder-32b-instruct`, `qwen2.5-coder-7b-instruct`, `qwen2.5-plus` |
| Mistral AI | `codestral-latest`, `mistral-large-latest`, `open-codestral-7b` |

Ollama e LM Studio sempre refletem o servidor configurado. Azure usa o nome do deployment, e
Bedrock depende dos IDs liberados na região. Se a lista continuar vazia, valide credencial,
endpoint e permissão; não reinicie a IDE como primeira tentativa.

## General / Logs

O padrão é **Automatic**. Para remover a instrução de idioma, selecione **None**.
A preferência agora é independente da versão do Delphi: usuários que desativaram a injeção da
versão também recebem a instrução de idioma enquanto **Automatic** estiver selecionado.


| Opção | Quando alterar | Efeito e cuidados |
|---|---|---|
| Auto (Smart Parameters) | Recomendado para a maioria dos usuários | Permite ao RadIA escolher parâmetros não definidos explicitamente conforme provider e tarefa. |
| Inject Delphi version in prompt | Recomendado em projetos dependentes da versão | Inclui a versão ativa para reduzir sugestões incompatíveis com Delphi 12 ou 13. |
| Preferred response language | Quando quiser escolher o idioma das respostas | Automatic segue o idioma de exibição do Windows; None não adiciona instrução de idioma; opções nomeadas solicitam esse idioma. |
| Prefer concise AI responses | Quando deseja respostas menores | Solicita concisão por padrão; um pedido explícito ainda pode exigir detalhes. |
| Enable logging | Ao investigar problemas | Registra diagnósticos locais sanitizados. Desative quando não precisar de investigação prolongada. |
| Métricas do agente nativo no log | Ao investigar demora ou consumo de tokens | Com **Enable logging** ativo, eventos `AgentMetrics` registram contagens de caracteres, tokens informados pelo provider, duração, latência até a primeira decisão, resultado e tipo de decisão. Não incluem prompt, código, argumentos ou resultados. |
| Log Folder Path / `...` | Para mudar ou escolher a pasta de logs | Use uma pasta gravável. Não selecione pastas compartilhadas com usuários não confiáveis. |
| Max Log File Size (KB) | Para controlar uso de disco | Limita a rotação/tamanho dos logs locais, não a resposta do modelo. |
| Enable local token quota | Para impor um aviso/limite local mensal | Desligado, o agente não aplica orçamento local de tokens por execução. Janelas de etapas com verificação de progresso, duração e proteção contra loops continuam independentes. Não substitui limites do provider. |
| Monthly Token Limit | Ao definir o orçamento local | Quantidade mensal aceita pelo controle do RadIA. |
| Monthly Used Tokens | Para acompanhar consumo estimado | Contador local; pode divergir da contabilização oficial do provider. |
| Reset Usage | Ao iniciar deliberadamente um novo acompanhamento | Zera somente o contador local, sem alterar cobrança externa. |
| Agent result compaction profile | Para equilibrar economia e diagnóstico | `Balanced` é o padrão; `Conservative` preserva uma margem maior; `Off` restaura o contexto integral. Não altera checkpoints nem resultados das tools. |
| Maximum agent decision context characters | Quando a janela do modelo ou a jornada exigir outro limite | Aceita 16.000–1.000.000; padrão 120.000. O agente envia quatro etapas recentes e até 32 referências limitadas a evidências bem-sucedidas; resultados omitidos continuam recuperáveis pelas tools de resultado. |

Na execução nativa com o contrato padrão, um pedido explícito como "não grave em disco" desativa a
validação automática por build. Contratos explícitos do chamador mantêm precedência.
Uma análise pura dispensa diagnósticos do compilador e build, salvo pedido explícito. A exigência de
build valida alterações; sua presença sozinha não transforma uma análise em tarefa de compilação.
Relatórios de benchmark retidos podem ser reconstruídos offline, sem chamar modelos nem abrir a IDE.
Falhas continuam visíveis e consumo não informado permanece desconhecido; veja o
[guia de compactação](../guides/agent_result_compaction.pt-BR.md).

## Security & Consent

### Execução de ferramentas

| Opção | Quando alterar | Efeito e cuidados |
|---|---|---|
| Consent dialog timeout | Para aumentar ou reduzir o tempo de decisão | Aceita 15–600 segundos. Ao expirar, a operação é cancelada; nunca é aprovada automaticamente. |
| Show tool arguments | Recomendado para revisão detalhada | Mostra JSON sanitizado antes da aprovação. Segredos continuam removidos. |
| Permission reuse level | Para escolher quanto o RadIA pode reutilizar uma aprovação | `Strict` pergunta em cada chamada; `Tool` lembra somente a tool; `Category` lembra tools de mesmo risco; `Trusted` cobre tools seguras no mesmo projeto, origem, escopo e sessão. O padrão é `Category`. |
| Allow session permission for reversible writes | Para reduzir confirmações em edições reversíveis | Habilita **Allow session** para tools compatíveis da mesma origem, projeto, escopo e risco. |
| Allow session permission for structural writes | Durante uma jornada estrutural confiável | Permite que preview, criação e abertura compatíveis compartilhem a aprovação; vem habilitada. |
| Allow session permission for build, tests, and execution | Quando o plano exigir validação repetida | Compartilha a aprovação apenas dentro da categoria de execução; vem habilitada. |
| Revoke session permissions | Ao terminar uma tarefa ou suspeitar de escopo excessivo | Revoga imediatamente todas as permissões lembradas na sessão atual da IDE. |

O diálogo é único para chat, agente, MCP e terminal. **Source** identifica claramente a superfície,
os argumentos são sanitizados antes da exibição e solicitações concorrentes aguardam somente até o
timeout configurado. Tools sensíveis continuam negadas, exceto quando o contrato exige
`ConsentEveryTime`; essa exceção nunca permite autorização de sessão.
Arquivos que controlam outras IAs, como `AGENTS.md`, `CLAUDE.md`, `GEMINI.md`, `default.rules` e
conteúdo em `.codex`, `.claude`, `.gemini`, `.copilot` ou `.github/skills`, sempre exigem uma nova
confirmação de escrita. Uma permissão concedida para a sessão não é reutilizada nesses arquivos.
O nível `Trusted` também não cobre operações destrutivas, sensíveis ou marcadas com
`ConsentEveryTime`. Todas as concessões expiram ao fechar a IDE e podem ser revogadas imediatamente.

## Knowledge & Embeddings

| Opção | Quando alterar | Efeito e cuidados |
|---|---|---|
| Enable local semantic project knowledge | Para pesquisas semânticas no projeto | Cria índice reconstruível local, sem rede. Vem desabilitado por padrão. |
| Include approved agent run summaries | Para recuperar decisões de execuções anteriores | Indexa até 50 resumos redigidos dos últimos 30 dias, isolados pelo projeto; revise-os pela pesquisa local. Argumentos e resultados de tools não entram. |
| Knowledge excluded file fragments | Para excluir arquivos sensíveis ou gerados | Fragmentos separados por `;`; qualquer caminho correspondente fica fora do índice. |
| Knowledge excluded project fragments | Para excluir projetos por nome ou caminho | Use para testes, terceiros, artefatos ou áreas confidenciais. |
| Use a remote embedding provider | Quando o índice local precisar de embeddings remotos | Não envia conteúdo enquanto o consentimento remoto separado não estiver marcado e válido. |
| I consent to sending bounded project text | Somente após revisar endpoint e política de dados | Autoriza envio limitado ao endpoint configurado; pode ser revogado desmarcando a opção. |
| Remote embeddings endpoint | Ao habilitar embeddings remotos | Aceita HTTPS ou HTTP em loopback. Não use HTTP remoto. |
| Embedding model / API key | Conforme o endpoint | Modelo deve existir no serviço; chave fica protegida com DPAPI. |
| Dimensions / timeout / maximum input | Para compatibilidade e limites | Dimensão deve corresponder ao modelo; timeout limita espera; input limita texto enviado por requisição. |

## Editor Assistance

| Opção | Quando alterar | Efeito e cuidados |
|---|---|---|
| Enable ghost text (inline completion) | Para receber sugestões enquanto edita | Envia contexto limitado ao provider/modelo inline configurado ou, se vazios, ao provider/modelo globais ativos. Usa FIM dedicado quando a capability existe e fallback explícito nos demais casos. |
| Idle delay (250–5000 ms) | Para equilibrar rapidez e quantidade de chamadas | Valor menor solicita mais cedo e pode aumentar chamadas; valor maior reduz interrupções. |
| Excluded languages | Para impedir completação em linguagens específicas | Lista separada por `;`, por exemplo `sql;markdown`. |
| Excluded file fragments | Para impedir completação em arquivos específicos | Fragmentos de nome ou caminho separados por `;`. |
| Excluded project fragments | Para impedir completação em projetos específicos | Fragmentos de nome ou caminho separados por `;`. |
| RadIA shortcut profile | Para personalizar completion, terminal e revisão por bloco | Pares `ação=atalho` separados por `;`. Além de `request`, `accept`, `nextWord`, `alternative`, `completionNext`, `completionPrevious`, `reject` e `terminal`, aceita `reviewAccept`, `reviewReject`, `reviewNext`, `reviewPrevious`, `reviewEdit`, `reviewExplain`, `reviewApply` e `reviewClear`. Perfis antigos herdam novos padrões e conflitos são validados ao salvar. |
| Show Inline Completion Route Status | Para entender a última solicitação | No menu Rad IA do editor ou em Tools, mostra rota, provider, modelo, latência e motivo do fallback sem expor código. |
| Show Semantic Editor Context | Para conferir o contexto antes do envio | No menu Rad IA do editor ou em Tools, mostra unit, símbolo no cursor, imports e declarações próximas; é somente leitura e não altera o buffer. |

## CLI & MCP

CLI e MCP são independentes. O agente nativo não exige CLI para providers por API key ou locais. MCP
permite que um cliente externo acesse as ferramentas protegidas do RadIA.
Os nós pais **CLI & MCP** e **External CLI clients** exibem somente orientação. Use **Chat
Orchestration** para escolher execução nativa ou por CLI externo, um cliente específico para
configurar sua instalação ou **MCP Connection** para configurar apenas a conexão MCP.
Use **External MCP Servers** para o fluxo inverso: consumir servidores locais dentro do RadIA.

| Opção | Quando alterar | Efeito e cuidados |
|---|---|---|
| Chat executor | Para escolher orquestração nativa ou externa | **RadIA native agent** usa o runtime interno; **External CLI** entrega o objetivo ao cliente selecionado. |
| CLI client | Ao diagnosticar, instalar ou usar uma CLI externa | Seleciona Codex, Claude, Gemini ou Copilot e também o perfil de configuração MCP correspondente. |
| CLI executable override | Quando a CLI é portátil ou não está no PATH | Informe o caminho completo de `.exe`, `.cmd` ou `.bat`. O mesmo resolver é usado por diagnóstico e execução. |
| Browse... | Para localizar uma CLI existente | Seleciona o arquivo sem exigir Node.js/npm. |
| Diagnose | Depois de instalar, trocar caminho ou autenticar | Resolve o caminho efetivo, lê versão e verifica autenticação quando o cliente oferece esse comando. |
| Install/Update channel | Quando não há executável utilizável | Mostra pacote, comando e pré-requisitos; só executa o canal oficial após confirmação. A alternativa é cancelar e selecionar um executável portátil. |
| Manual steps | Quando a automação não é desejada ou falhou | Copia URL oficial, comando completo, nomes esperados e alternativa portátil; pode abrir a documentação oficial. |
| Start login | Depois de detectar a CLI e antes do primeiro uso autenticado | Abre o login em terminal visível e repete o diagnóstico quando o terminal é fechado. |
| MCP client configuration | Somente para override ou diagnóstico avançado | Caminho completo do JSON/TOML do cliente. O padrão é detectado por cliente. |
| RadIA MCP bridge | Somente se a instalação foi movida ou reparada | Caminho da bridge fornecida pelo instalador junto à BPL. Não requer download separado. |
| Preview | Antes de conectar ou reparar | Mostra o conteúdo proposto sem gravar arquivos. |
| Connect / Repair | Para adicionar ou corrigir a entrada `radia` | Pede confirmação, cria backup versionado, grava e verifica. Recusa substituir uma entrada `radia` não gerenciada. |
| Disconnect | Para remover a integração | Remove somente a entrada gerenciada pelo RadIA e mantém as demais configurações do cliente. |
| Test Handshake | Depois de conectar e com a IDE ativa | Executa `initialize`, `ping` e `tools/list`; não modifica projeto nem configurações. |

O bloco **MCP connection** é explicitamente independente do executor do chat. O histórico sanitizado
de instalação e reparo fica em `%USERPROFILE%\RadIA\cli-mcp-setup-history.jsonl`.

### External MCP Servers

Esta página administra servidores que o RadIA consome como cliente. Ela é independente da bridge
que expõe as ferramentas da IDE para CLIs. Alterações em servidores e concessões ficam em um preview
local até **Apply**; o botão global **Save** das demais configurações não substitui essa confirmação.

| Opção | Quando usar | Efeito e cuidados |
|---|---|---|
| Servers | Para selecionar uma configuração existente | Mostra somente nome amigável e ID; comando, argumentos e paths não entram em `/status`. |
| Stable ID | Ao adicionar um servidor | Define o namespace `mcp.<servidor>.*`; use apenas letras, números, hífen ou sublinhado. |
| Display name | Para facilitar identificação | Nome visual sem efeito no protocolo. |
| Executable or command | Ao apontar para um servidor local | Informe o executável ou comando existente; o RadIA não exige npm nem baixa dependências silenciosamente. |
| Arguments | Quando o servidor exige parâmetros | Um argumento literal por linha; não há expansão por shell. |
| Working directory | Quando o processo precisa de uma pasta inicial | Deve ser um caminho absoluto e fica protegido no snapshot DPAPI. |
| Timeout | Para limitar conexão e chamadas | Aceita 1.000 a 600.000 ms. |
| Enable this server | Para ativar ou pausar | Um servidor desabilitado permanece salvo, mas não inicia nem publica conteúdo. |
| Add / Update | Depois de revisar os campos | Altera apenas o preview pendente. |
| Remove | Para excluir um servidor | Confirma a remoção e retira do preview as concessões pertencentes ao servidor. |
| Test | Antes de salvar | Conecta e descobre tools, resources e prompts sem publicar tools nem alterar o arquivo. |
| Import | Para aproveitar um JSON existente | Lê `mcpServers` ou `servers`, valida o arquivo inteiro e mescla o resultado apenas no preview. |
| Tool grants | Para autorizar uma tool descoberta | Sem concessão explícita, a tool nunca entra no registry compartilhado. |
| Risk | Ao criar a concessão | A classificação local governa consentimento; anotações do servidor não podem reduzi-la. |
| Path arguments | Quando argumentos JSON contêm caminhos | Nomes separados por vírgula são confinados ao projeto ativo. |
| Ask on every call | Para exigir confirmação recorrente | Ignora lembranças de sessão para essa tool. |
| Allow non-path-limited access | Somente quando não há path confinável | É uma autorização explícita; revise com cuidado antes de aplicar. |
| Apply | Depois de revisar servidores e concessões | Mostra as quantidades, pede confirmação, protege o snapshot com DPAPI e atualiza sem restart. |
| Refresh | Para reconectar o snapshot salvo | Descarta o preview pendente e atualiza descoberta em background sem reiniciar o Delphi. |

Se **Apply** ou **Refresh** falhar, o runtime anterior continua ativo e a tela mostra uma ação
recuperável. Use `/status mcp` para contagens sanitizadas e `/doctor` para a próxima ação.

### Fluxo guiado e recuperação

| Situação | O que o RadIA faz | Como continuar |
|---|---|---|
| Tudo já configurado | Detecta caminho, versão e autenticação disponível; não instala nada. | Use o executor ou teste o handshake MCP. |
| CLI ausente | Oferece o canal oficial após mostrar comando, origem e pré-requisitos. | Autorize ou use **Browse...** para um executável existente. |
| Node.js/npm ausente | Usa WinGet diretamente para Codex e Claude; oferece Node.js LTS somente quando a CLI escolhida realmente exige npm, como Gemini. | Exibe o canal e o comando, pede consentimento e revalida após a instalação. |
| Usuário recusa | Nenhuma alteração é feita. | Use **Manual steps**, **Browse...** ou mantenha o agente nativo. |
| Instalação falha | Mostra erro acionável, preserva saída visível e registra metadados sanitizados. | Corrija a causa indicada, execute **Diagnose** e retome. |
| Instalação manual | Procura override, `PATH`, npm, Node.js e links do WinGet. | Clique **Diagnose**; não é necessário reiniciar o Delphi. |
| Configuração MCP inválida | Não sobrescreve o arquivo e desabilita a gravação. | Corrija o arquivo indicado e gere novo **Preview**. |
| Primeiro MCP | Mostra preview, pede consentimento, cria backup, verifica e permite handshake. | Execute **Connect / Repair** e depois **Test Handshake**. |

Cancelar ou recusar mantém o ambiente inalterado e deixa uma alternativa visível.

Para requisitos, autenticação e limitações de WSL, consulte
[Orquestração nativa e executores por CLI](../guides/cli_executors.pt-BR.md). Para formatos e descoberta, consulte
[Integração MCP](../guides/mcp_integration_guide.pt-BR.md).

## Configurações efetivas por escopo

O botão **Settings > Scope** fica no compositor do chat, não na janela global de opções. Ele permite
substituir provider, modelo, executor, máximo de tokens, timeout e orçamento do agente para o projeto
ativo, a sessão atual ou somente a próxima solicitação. Cada linha mostra **Source**, **Apply** e
**Inherit**; **Restore all inheritance** limpa o nível selecionado. Credenciais continuam globais.
**Export scope...** grava, somente após escolha explícita do usuário, um JSON sanitizado do projeto
ou da sessão; o caminho do projeto e segredos não são incluídos.

Os mesmos controles estão disponíveis por `/scope`, e `/status settings` confere o resultado. A
lista de modelos e a rota efetiva são atualizadas sem reiniciar o Delphi. Consulte
[Configurações por projeto, sessão e solicitação](../guides/hierarchical_settings.pt-BR.md) para precedência,
formatos, persistência e recuperação.

## Memory Diagnostics

| Opção | Quando alterar | Efeito e cuidados |
|---|---|---|
| FastMM5 root | Ao habilitar investigação dinâmica de memória | Pasta fornecida pelo usuário que contém `FastMM5.pas`; o RadIA não baixa nem redistribui FastMM5. |
| Browse... | Para selecionar a raiz instalada | Escolhe a pasta sem alterar o projeto. |
| License confirmation | Antes de usar FastMM5 | Confirma que a cópia foi fornecida pelo usuário e permanece sob a licença própria. |
| Validate installation | Depois de selecionar a raiz | Verifica layout e disponibilidade sem modificar o projeto ativo. |

Consulte o [guia do diagnóstico de memória](../guides/fastmm5_diagnostic_session.pt-BR.md) antes da
primeira sessão.

## System

O campo **System Prompt** define instruções permanentes para novas conversas. Use-o para convenções
estáveis, idioma ou restrições arquiteturais. Não coloque credenciais, dados pessoais ou instruções
temporárias; para tarefas pontuais, use a mensagem do chat ou um template.

## Templates

| Opção | Quando alterar | Efeito e cuidados |
|---|---|---|
| New | Para criar um prompt reutilizável | Cria uma entrada editável sem afetar templates existentes. |
| Delete | Para remover uma entrada personalizada | Solicita confirmação; templates padrão podem ser restaurados. |
| Template Name / Description | Ao identificar e explicar o template | Use nomes únicos e descrições que indiquem entrada e resultado esperados. |
| Slash Command | Para chamar o template pelo chat | Deve começar com `/` e ser único. Evite nomes dos comandos internos. |
| Template | Ao definir o prompt reutilizado | Pode conter instruções e placeholders, mas nunca segredos. |
| Gera Projeto Completo | Quando a resposta representa múltiplos arquivos | Ativa o tratamento de geração de projeto e a revisão correspondente. |
| Save Template | Depois de revisar campos e conteúdo | Valida e persiste a entrada. |
| Exportar / Importar | Para backup ou compartilhamento controlado | Revise conteúdo importado; merge preserva entradas existentes e substituição troca a biblioteca. |
| Restore Defaults | Para recuperar templates distribuídos | Sobrescreve alterações dos templates padrão após confirmação. |

## Onde buscar ajuda

| Necessidade | Documento |
|---|---|
| Primeiros passos | [Manual do usuário](../guides/user_manual.pt-BR.md) |
| Todas as capacidades | [Mapa de capacidades](capabilities.pt-BR.md) |
| Ferramentas e consentimento | [Guia das ferramentas agentivas](../guides/user_guide_agentic_tools.pt-BR.md) |
| Comandos do chat | [Comandos de barra](slash_commands.pt-BR.md) |
| Configurações por projeto, sessão ou solicitação | [Configurações por escopo](../guides/hierarchical_settings.pt-BR.md) |
| Erros e recuperação | [Solução de problemas](../guides/troubleshooting_agentic_platform.pt-BR.md) |


Somente a lista de modelos tem rolagem dentro do menu. A busca e o rodapé Thinking permanecem visíveis,
permitindo ajustar o raciocínio sem retornar ao fim de um catálogo longo.


O botão de resposta resume a próxima mensagem efetiva, incluindo substituições de projeto, sessão e
solicitação. O tooltip informa a origem de cada configuração. Escolhas de modelo atualizam o padrão
global; substituições em Scope mantêm precedência até restaurar a herança. Rotas CLI exibem
Model managed by CLI para indicar que o modelo é definido pelo executor externo.


A disponibilidade de Thinking acompanha o executor efetivo. Atualmente apenas Codex CLI recebe
essa preferência; provedores nativos e outros adaptadores CLI deixam a barra desabilitada com
explicação. O resumo exibe Thinking managed by route. O nível salvo é preservado ao trocar de rota.
O suporte do modelo Codex é definido pelo executor; solicitações conversacionais usam Low em vez
do nível salvo. Habilitar um provedor não implica suporte ao esforço de raciocínio.


O rodapé compacto mantém Mode, o seletor de resposta e More em uma linha. As configurações avançadas
iniciam recolhidas; More abre e Less recolhe. Abaixo de 420 px, o ícone de reticências preserva
o tooltip e o nome acessível. O espaçamento menor deixa mais área para o prompt e a conversa.
Em janelas baixas, o menu de resposta também reduz os espaços, mantendo busca e Thinking fora
da lista de modelos com rolagem.

Os diagnósticos distinguem o cache local de respostas do cache de prefixo do provedor. Uma resposta nova
do Codex CLI, inclusive após recuperar uma sessão, informa os tokens do provedor sem marcar acerto local.
Com ChatGPT Pro via Codex CLI, **Cancel** encerra a árvore de processos da solicitação atual e descarta
respostas tardias, inclusive decisões do agente nativo. O consumo já informado pelo provedor permanece
registrado; consumo não informado antes do cancelamento permanece indisponível. Edições aplicadas não
são desfeitas. Consulte o [guia de CLI](../guides/cli_executors.pt-BR.md) antes de tentar novamente.
Contagens de cache de prefixo no benchmark não significam que a solicitação ao provedor foi evitada. Veja
os campos e limites das medições no [guia de compactação](../guides/agent_result_compaction.pt-BR.md).

As telas de chat e diff executam scripts locais incluídos no produto sob uma Content Security Policy
que bloqueia JavaScript inline e conexões remotas. Copiar, aplicar e navegar pelos arquivos continuam
disponíveis pelos controles registrados. Ícones decorativos são ocultos dos leitores de tela; os botões
mantêm seus nomes acessíveis. Quando o Windows solicita movimento reduzido, animações, transições e
rolagem suave na navegação são desativadas automaticamente, sem configuração separada no RadIA.
Se o acesso à área de transferência falhar, o chat mostra uma orientação para copiar manualmente,
sem exibir a marca de sucesso. Consulte a recuperação no
[guia do chat](../guides/user_guide_chat_sessions.pt-BR.md).
