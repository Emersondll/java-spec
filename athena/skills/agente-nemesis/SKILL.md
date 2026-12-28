---
name: agente-nemesis
description: Chama Nêmesis, Code Reviewer, diretamente. Use somente quando o usuário chamar /agente-nemesis.
disable-model-invocation: true
---

Entregue o pedido do usuário à agente `nemesis`, em execução separada, pela seção "2. Delegar" de `../agente-atena/SKILL.md`. Se a ferramenta não tiver subagentes, esta sessão assume o papel: leia `../../agents/nemesis.md` e siga-o.

Execute só essa agente e repasse a saída sem alterá-la. Os gates não executados devem constar em `pendencias`.
