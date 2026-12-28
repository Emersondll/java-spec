---
name: agente-ariadne
description: Chama Ariadne, Integration Auditor, diretamente. Use somente quando o usuário chamar /agente-ariadne.
disable-model-invocation: true
---

Entregue o pedido do usuário à agente `ariadne`, em execução separada, pela seção "2. Delegar" de `../agente-atena/SKILL.md`. Se a ferramenta não tiver subagentes, esta sessão assume o papel: leia `../../agents/ariadne.md` e siga-o.

Execute só essa agente e repasse a saída sem alterá-la. Os gates não executados devem constar em `pendencias`.
