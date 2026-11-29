# tessela-os

Uma imagem [bootc](https://containers.github.io/bootc/) em cima do
[Bazzite](https://bazzite.gg) GNOME. A imagem traz o GNOME de sempre e, ao
lado dele, uma sessão **Tessela**: Hyprland com o
[adwaita-shell](https://github.com/FulecoRafa/adwaita-shell) (barra, painéis,
OSD) feito em [Tessela](https://github.com/FulecoRafa/tessela). As duas
sessões aparecem na tela de login (GDM), na engrenagem do canto.

| Imagem | Base |
|---|---|
| `ghcr.io/fulecorafa/tessela-os:stable` | `bazzite-gnome:stable` (AMD, Intel) |
| `ghcr.io/fulecorafa/tessela-os-nvidia:stable` | `bazzite-gnome-nvidia-open:stable` |

As atualizações são as do Bazzite. A imagem é refeita todo dia sobre a base
do dia, e o sistema instalado segue a imagem com `bootc upgrade`, como
qualquer Bazzite.

## Instalar

### Caminho rápido: Bazzite GNOME e depois `bootc switch`

1. Instale o **Bazzite GNOME** pela ISO oficial (bazzite.gg; escolha a
   edição GNOME e, se for o caso, a NVIDIA).
2. Já no sistema instalado:

   ```bash
   sudo bootc switch ghcr.io/fulecorafa/tessela-os:stable
   ```

   Com NVIDIA:

   ```bash
   sudo bootc switch ghcr.io/fulecorafa/tessela-os-nvidia:stable
   ```

3. Reinicie. Na tela de login, a engrenagem traz **Tessela** e **GNOME**.

Para voltar, use `sudo bootc rollback` (a imagem anterior continua no disco)
ou `bootc switch` de novo para `ghcr.io/ublue-os/bazzite-gnome:stable`.

### Pela ISO

`build-iso.yml` gera uma ISO de instalação da imagem (veja
[Distribuir](#distribuir)). Ela instala a imagem e aponta o sistema para o
registro, de modo que as atualizações chegam sem um `bootc switch`.

### De uma imagem feita na própria máquina

No Bazzite, com os checkouts de `tessela` e `adwaita-shell` ao lado deste:

```bash
sudo ./build.sh image
```

```bash
sudo bootc switch --transport containers-storage ghcr.io/fulecorafa/tessela-os:latest
```

A imagem vai para o armazenamento do root, e o `bootc` a lê de lá. Nesse
caso, `bootc upgrade` não tem de onde puxar; um `bootc switch` para o
registro volta ao caminho normal.

## A sessão

- Compositor: Hyprland 0.57 (COPR `sdegler/hyprland`), com a configuração
  em Lua de `/usr/share/tessela-os/hypr/`.
- Shell: `adwaita-shell.service` (unidade de usuário), mais `mako` para as
  notificações (o adwaita-shell ainda não desenha os pop-ups),
  `hyprpolkitagent`, `hypridle` e `hyprlock`.
- Atalhos (em `binds.lua`): `Super+Enter` abre o terminal (ghostty, se
  houver, ou Ptyxis); `Super+R` abre o fuzzel; `Super+Ctrl+L` bloqueia;
  `Super+Shift+E` abre o menu de saída; `Print` tira screenshot.

Os serviços da sessão ficam presos a `tessela-session.target`, que só sobe
dentro do Hyprland. No GNOME nada disso roda. **Não** rode
`systemctl --user enable adwaita-shell`: isso faria o serviço subir também no
GNOME.

### Personalizar

`tessela-session` usa `~/.config/hypr/hyprland.lua` se o arquivo existir, e
senão o do sistema. Para partir do que a imagem traz:

```bash
mkdir -p ~/.config/hypr && cp /usr/share/tessela-os/hypr/*.lua ~/.config/hypr/
```

Mantenha a linha de `hl.on("hyprland.start", ...)` que roda
`/usr/libexec/tessela-os/session-start`, porque é ela que sobe o
adwaita-shell. A configuração do adwaita-shell fica em
`~/.config/adwaita-shell/` (veja o README dele).

## Construir

```bash
./build.sh image
```

O script faz um `git archive` dos checkouts `../tessela` e `../adwaita-shell`
(só o que está commitado) e então builda o `Containerfile`:

1. **rpms**: sobre a própria base, gera os RPMs `tessela-cli` e
   `adwaita-shell` a partir dos specs em `packaging/rpm/` dos dois projetos.
   Por ser a mesma base, as bibliotecas batem com as do sistema.
2. **imagem**: na base, roda `build_files/build.sh`, que instala os RPMs, o
   Hyprland e o resto da sessão, copia `system_files/` para `/` e termina com
   `Hyprland --verify-config` e `bootc container lint`.

As variáveis estão no cabeçalho de `build.sh`: `TESSELA_REF`,
`ADWAITA_SHELL_REF`, `BASE_IMAGE` (`…/bazzite-gnome-nvidia-open` para
NVIDIA), `IMAGE`, `TAG`, `ENGINE`. A primeira build leva bastante tempo por
causa do Rust (GPUI); depois o cache de crates ajuda.

## Distribuir

- **CI** (`.github/workflows/build.yml`): todo dia, a cada push em `master` e
  à mão. Gera as duas imagens e as publica no `ghcr.io` do dono do
  repositório com as tags `stable`, `stable-AAAAMMDD` e o sha curto. Os
  fontes vêm de `FulecoRafa/tessela` e `FulecoRafa/adwaita-shell` nas refs
  das variáveis `TESSELA_REF` e `ADWAITA_SHELL_REF` do repositório (ou
  `master`). Se os repositórios forem privados, um segredo `SOURCES_TOKEN`
  com leitura neles.
- **ISO** (`.github/workflows/build-iso.yml`, à mão): `bootc-image-builder`
  `anaconda-iso` da imagem publicada, entregue como artefato do workflow.
  Localmente, em Linux: `sudo ./build.sh iso`.
- O pacote no `ghcr.io` nasce privado. Para que outras máquinas façam
  `bootc switch` sem login, torne-o público nas configurações do pacote.

## Pendências

- **As refs precisam estar no GitHub.** Hoje o `tessela` está na branch
  `shared-runner` e o `adwaita-shell` tem 6 commits à frente de
  `origin/master`, e o CI só enxerga o que foi enviado. Envie as branches e
  aponte `TESSELA_REF` e `ADWAITA_SHELL_REF` para elas.
- **Assinatura.** Sem ela, a imagem é seguida como
  `ostree-unverified-registry:`. Para assinar: `cosign generate-key-pair`, a
  chave privada no segredo `SIGNING_SECRET`, `cosign.pub` na raiz. Depois
  disso, falta mandar a política (`/etc/containers/policy.json` e
  `registries.d`) na imagem e trocar para `ostree-image-signed:`, como faz o
  image-template do Universal Blue.
- **Hospedar a ISO.** Ela passa dos 2 GB de um asset de release do GitHub. O
  artefato do workflow dura 7 dias; para distribuir, um bucket (R2/S3) ou
  similar.
- **O que já foi testado** (no Mac, em containers):
  - o estágio `rpms` completo sobre `fedora-silverblue:45` (aarch64), com
    LTO thin em 8 GB de RAM;
  - num Fedora 45 amd64: a instalação dos pacotes do COPR e o
    `Hyprland --verify-config` da configuração Lua (com os `require`).
- **Ainda não testado num Bazzite de verdade**:
  - a build completa da imagem sobre a base do Bazzite e o
    `bootc container lint`;
  - a ISO do `bootc-image-builder` para uma base Bazzite;
  - a sessão de ponta a ponta no GDM: o `start-hyprland`, o adwaita-shell
    subindo pelo `tessela-session.target` e o hypridle/hyprlock com essas
    configurações (os `.conf` deles não têm verificação sem tela).
