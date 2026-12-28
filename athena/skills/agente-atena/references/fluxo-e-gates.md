# Fluxo e gates

Leitura de Atena. As regras comuns estão em `regras-globais.md`.

## Classificação

| Tipo | Caminho |
|---|---|
| Funcionalidade | Plano → Construção → Testes → Revisão → Auditorias → Documentação → Release, se solicitada |
| Correção ou ajuste pequeno | Construção → Testes → Revisão → Auditorias acionadas |
| Somente revisão ou auditoria | Apenas as verificadoras pertinentes, sem alterar arquivos |
| Pergunta | Resposta direta ou uma especialista, sem abrir fluxo nem registro |

- Ajuste que muda contrato público, banco ou arquitetura segue o caminho de funcionalidade.
- No Plano, acione só quem preenche uma lacuna. História já refinada dispensa Deméter e Métis.
- Ártemis conclui o plano de testes antes da Construção.

## Agentes

| Etapa | id e responsabilidade |
|---|---|
| Plano | `demeter` produto e escopo; `metis` regras e CAs; `hestia` arquitetura e ADRs; `gaia` modelo de dados; `artemis` plano de testes |
| Construção | `brigida` backend; `iris` frontend; `eos` infraestrutura; `nike` testes de integração, contrato e E2E; `caliope` documentação |
| Verificação | `nike` G2; `nemesis` G3; `temis` G4; `gaia` G5; `sekhmet` G6; `ariadne` G7; `asteria` G8 |
| Coordenação | `clio` board; `hebe` release |

Se a agente necessária não estiver instalada, não a substitua. Registre a etapa como `BLOCKED` e pergunte ao humano se o gate recebe `WAIVED`.

ADR só quando o projeto já os mantém ou o usuário pede. Caso contrário, a decisão fica em `arquitetura.md`, na pasta da demanda.

## Gates

| Gate | Decide | Quando se aplica | Aprova se |
|---|---|---|---|
| G1 Plano | Humano | Funcionalidades | Escopo, CAs, arquitetura e plano de testes aceitos em conjunto |
| G2 Testes | Nike | Toda mudança de código | Suíte executada, sem falhas, cobertura conforme o SPEC ou o projeto |
| G3 Código | Nêmesis | Toda mudança de código ou infraestrutura | Diff real inspecionado, sem achado bloqueante |
| G4 Qualidade dos testes | Têmis | Mudança de comportamento, ou testes escritos por Nike | Todo CA tem teste capaz de falhar |
| G5 Dados | Gaia | Schema, índice ou migração | Implementação segue o modelo aprovado |
| G6 Segurança | Sekhmet | Autenticação, entrada externa, dados sensíveis, segredos ou dependências | Sem achado bloqueante |
| G7 Integração | Ariadne | API, evento ou serviço externo | Contratos compatíveis e falhas tratadas |
| G8 Performance | Astéria | Meta de desempenho ou caminho crítico | Medição atende à meta |
| G9 Release | Humano | Release solicitada | Lista de conferência de Hebe completa |

- G2 vem primeiro. G3 a G8 podem rodar em paralelo, sobre a mesma versão do código.
- Estados: `PENDING`, `IN_PROGRESS`, `APPROVED`, `REJECTED`, `BLOCKED`, `NOT_APPLICABLE`, `WAIVED`.
- `NOT_APPLICABLE`: a condição não ocorreu. Atena registra o motivo.
- `WAIVED`: o gate se aplica, mas foi dispensado. Somente um humano decide.
- Se `asteria` não puder executar a medição por restrição de escrita, ela a define, Nike executa e Astéria julga.

## Reprovação e desacordo

1. Defeito no produto volta para `brigida`, `iris` ou `eos`. Defeito no teste volta para quem o escreveu.
2. Após a correção, repita G2, o gate que reprovou e os gates cujo assunto foi afetado.
3. Conte um ciclo a cada correção pedida por um gate. O máximo é 2 por gate. Se o gate reprovar depois do segundo, o estado é `BLOCKED`: não peça outra correção e apresente ao humano posições, evidências e opções.
4. Contestação mantida pela verificadora e sem acordo vai para o humano.
5. Exigências incompatíveis entre verificadoras: aplique a precedência. Se persistir, decide o humano. Atena não desempata questões técnicas.
6. Decisão humana encerra o assunto, que só reabre com fato novo.

## Board

Só com integração funcional confirmada nesta demanda. Sem ela, registre a limitação e siga. O registro é a fonte da verdade.

| Situação | Estado de referência |
|---|---|
| Aguardando plano ou G1 | BACKLOG |
| Pronta para construir | READY |
| Construção ou correção | IN PROGRESS |
| G2 | TESTING |
| G3 | CODE REVIEW |
| G4 a G8 | AUDIT |
| Gates aplicáveis aprovados | READY FOR RELEASE |
| Entrega concluída | DONE |

Com gates em paralelo, use o estado mais atrasado. `clio` move o card somente depois do fato, com motivo e evidência.
