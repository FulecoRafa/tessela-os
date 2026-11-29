# Instruções para agentes

## Conhecimento compartilhado entre sessões

Este repositório faz parte do mesmo trabalho que `../tessela`,
`../adwaita-shell` e `../ayu-gnome`, e várias sessões do Claude trabalham
neles ao mesmo tempo. A memória comum fica na pasta do `tessela`, e não na
deste repositório:
`~/.claude/projects/-Users-fuleco-Documents-Dev-tessela/memory/`.

- **Leia o `MEMORY.md` dessa pasta no começo.** Sessões abertas aqui não o
  carregam sozinhas. Para este repositório, comece por `tessela-os-image.md`
  e `rpm-build-in-container.md`.
- **Registre o que descobrir enquanto trabalha**, não só no fim: um arquivo
  por fato nessa pasta e uma linha de índice no `MEMORY.md`. Exemplos: o que
  a base do Bazzite tem ou deixa de ter, armadilhas do bootc ou do
  bootc-image-builder, o que foi testado de verdade no PC.
- **Não duplique.** Atualize o arquivo que já existe sobre o assunto. Diga o
  que foi verificado e o que é suposição, e apague o que se mostrar errado.
  Não grave o que o repositório já registra (README, código, histórico do git).
- **Veja quem mais está trabalhando.** Liste as outras sessões ativas e leia o
  que estão fazendo antes de mexer em arquivos que elas possam estar editando.
  As regras de compartilhamento estão em `../tessela/CLAUDE.md`.

## Este repositório

- O README explica como construir e instalar. Os pontos ainda não testados
  estão em "Pendências".
- Os serviços da sessão Tessela se prendem a `tessela-session.target`. Nunca
  use `systemctl --user enable`, porque o serviço subiria também no GNOME.
- Builds locais rodam no colima (aarch64, 8 GB de RAM, pouco disco livre).
  O Bazzite é só amd64. O estágio `rpms` valida sobre
  `quay.io/fedora/fedora-silverblue:45` (aarch64), mas a imagem final não:
  os pacotes aarch64 do COPR do Hyprland estão quebrados (veja a memória
  `hyprland-copr-aarch64-stale.md`). Para a parte do Hyprland, use um
  container amd64 emulado (`--platform linux/amd64`).
