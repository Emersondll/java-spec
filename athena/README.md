# Athena

18 agentes que levam uma demanda de software do requisito à entrega. Atena coordena: classifica o pedido, delega às especialistas, controla os gates e registra tudo. Funciona em ferramentas de IA que leem skills em `.claude/` ou `.agents/`.

## Instalar

Precisa de `git` e `bash`. A `java-spec` é instalada junto.

```bash
./install.sh --athena                                    # todos os seus projetos (~/.claude)
./install.sh --athena --project ~/code/orders            # um projeto, em .claude
./install.sh --athena --project ~/code/orders --dir .agents  # ferramentas que não leem .claude
./install.sh --athena --link                             # symlink em vez de cópia
./install.sh --athena --project ~/code/orders --uninstall    # remove Athena e mantém a java-spec
```

Use uma pasta só por projeto: ferramentas que leem as duas mostram os comandos em dobro. Depois de instalar ou atualizar, abra uma sessão nova.

## Usar

```text
/agente Quero que o cliente cancele um pedido em até 24 horas.
/agente O desconto não é aplicado em pedidos de exatamente 100,00. Corrija.
/agente Faça só uma auditoria de segurança do módulo de pagamento.
/agente Continue a demanda 20261228-teto-desconto.
```

Para falar direto com uma especialista, use `/agente-<id>`. Ela faz só a sua parte e informa quais gates não foram executados.

| Etapa | Comandos |
|---|---|
| Coordenação | `/agente` ou `/agente-atena`, `/agente-clio` (board), `/agente-hebe` (release) |
| Planejamento | `/agente-demeter` (produto), `/agente-metis` (requisitos), `/agente-hestia` (arquitetura), `/agente-gaia` (dados), `/agente-artemis` (plano de testes) |
| Construção | `/agente-brigida` (backend), `/agente-iris` (frontend), `/agente-eos` (infraestrutura), `/agente-nike` (testes), `/agente-caliope` (documentação) |
| Verificação | `/agente-nemesis` (código), `/agente-temis` (qualidade dos testes), `/agente-sekhmet` (segurança), `/agente-ariadne` (integração), `/agente-asteria` (performance) |

## Quando você decide

O fluxo para e espera sua resposta nestes casos:

- aprovar o plano de uma funcionalidade (G1) e a release (G9)
- dispensar um gate (`WAIVED`)
- resolver um gate `BLOCKED`, depois de 2 ciclos de correção sem acordo
- autorizar commit, push, deploy, exclusão de dados, migração irreversível ou mudança de permissões

## Registro

Cada demanda fica em `.athena/demandas/<task_id>/` no projeto, com `registro.md` e os artefatos do plano. A pasta é ignorada pelo Git e existe só na sua máquina. Para guardar o histórico, copie-a antes de apagar o projeto.

## Limitações

- **Bloqueio de edição:** as verificadoras declaram modo somente leitura, mas a ferramenta pode ignorá-lo, sobretudo com subagentes genéricas, e um comando de terminal ainda pode gravar. Atena compara a versão do código antes e depois e invalida o veredito se algo mudou.
- **Sem subagentes:** Atena grava a entrada e pede que você abra uma sessão para cada agente.
- **Delegação entre especialistas:** em algumas ferramentas, só a instrução a impede.
- **Versão do código:** o identificador mostra que o código mudou, não o que mudou, quando a versão anterior não foi commitada.
- **Docker:** sem ele, testes de integração não rodam, e o G2 fica `BLOCKED` se a demanda depender deles.
- **Board:** exige uma integração autenticada. No GitHub Projects, o token do `gh` precisa do escopo `project`. Sem board, o fluxo segue pelo registro.
- **Auditoria mecânica:** `audit_java.py` exige `tree-sitter` e `tree-sitter-java`.

## Alterar

```text
athena/
├── agents/<id>.md               identidade, limites e critério de decisão
├── skills/agente-<id>/          comando de cada agente
├── skills/agente-atena/
│   ├── SKILL.md                 como Atena conduz
│   ├── references/              regras globais, fluxo e gates, modelo do registro
│   └── scripts/code-version.sh  identifica a versão do código
└── README.md
```

Regra comum vai em `regras-globais.md`; gate ou caminho, em `fluxo-e-gates.md`. Regra de Java fica na `java-spec`, nunca aqui. Reinstale depois de alterar.
