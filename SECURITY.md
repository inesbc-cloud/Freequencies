# Security and privacy · Segurança e privacidade

[English](#english) · [Português](#português)

---

## English

### Reporting a vulnerability

Please **don't open a public issue** for a security problem. Use GitHub's private report instead:
**Security → Report a vulnerability** on this repository. Include what you found, how to reproduce
it, and which version (`freequencies_ui` / `freequencies_core`) you were on. You'll get an answer
within a week. Problems in Scala, Loam, Logos Messaging, Logos Storage or Basecamp belong to those
projects; we'll help pass them on.

### What Freequencies is

- **Peer-to-peer and local-first. Not a blockchain.** There is no Freequencies server, no ledger and
  no tokens. Nobody runs a database with your events in it, so nobody can read it, sell it or
  switch it off.
- Each shared calendar is an **append-only log kept on every member's own device**. Every entry is
  **signed by its author** and **sealed (encrypted) with that calendar's key** (Scala on Loam).
- Entries travel over **Logos Messaging (Waku) relays** and, near by, over **Bluetooth**
  (`ble_mesh`). Relays carry sealed messages they can't read.
- **Files** (posters, riders, contracts) are kept in Logos Storage, sealed with the same calendar key.

### Who can see and change what

| | |
|---|---|
| **Read a calendar** | whoever holds its key: the members it was shared with |
| **Change it** | Scala roles: owner, editor (Organiser), viewer (Member). Only an item's author or an editor can change an item |
| **Join** | by invite. Public copies of an event never include the Network, Artist pool or Press data |
| **Artist pool, Network, Press** | live in the shared *Lisboa* calendar: **every Lisboa member can see them**, including people who join later |

### What leaves your computer

| What | Where it goes | Default |
|---|---|---|
| Your calendars and files | other members' devices, sealed, via Waku relays / Bluetooth / Logos Storage | on (it's the app) |
| Weather | Open-Meteo, with the venue position **rounded to about 1 km** | on, can be switched off |
| Luma listings ("what's on") | fetched hourly from lu.ma | on, can be switched off (then only *update now*) |
| Posters given as a web link | loaded from that website **only when you click** *show the poster* | web pictures off |
| Desktop notifications | your own screen: by default only "Something new" / "An event starts soon.", no names or text, so nothing readable on a locked screen | details off |

The map draws offline with no map tiles. The shortlist, alerts and caches stay in local settings on
this computer. Every switch above is in the **PRIVACY** link in the app header.

### Known limits (being worked on upstream)

We'd rather tell you than have you find out:

- **Removing a member doesn't lock them out of new entries yet.** A removed member, or anyone holding
  an old share link, can still read what syncs afterwards, until Scala supports giving the remaining
  members a new calendar key.
- **Everything in Lisboa is visible to every Lisboa member.** Self-description tags in the Artist
  pool and Press contacts can't yet be limited to a smaller group.
- **Deleting isn't erasing.** A deleted item becomes a tombstone; copies that already synced stay in
  members' logs until Loam supports compaction.
- **Your device is the vault.** The local logs are as safe as the computer or phone they're on.
  Turn on disk encryption (FileVault on macOS, LUKS on Linux, the default on modern Android).
- **Metadata.** Relays can see that a device is talking, when and how much, but not what.

Technical detail: [ADR 0021](docs/adr/0021-privacy-and-security.md) (arrives with the privacy
panel) and the [architecture ADR](docs/adr/0001-architecture.md).

---

## Português

### Reportar uma vulnerabilidade

Por favor **não abras uma issue pública** para um problema de segurança. Usa o relatório privado do
GitHub: **Security → Report a vulnerability** neste repositório. Diz o que encontraste, como se
reproduz e que versão (`freequencies_ui` / `freequencies_core`) estavas a usar. Respondemos dentro de
uma semana. Problemas no Scala, Loam, Logos Messaging, Logos Storage ou Basecamp pertencem a esses
projetos; ajudamos a encaminhá-los.

### O que é a Freequencies

- **Peer-to-peer e local primeiro. Não é uma blockchain.** Não há servidor da Freequencies, nem
  ledger, nem tokens. Ninguém tem uma base de dados com os teus eventos, por isso ninguém a pode ler,
  vender ou desligar.
- Cada calendário partilhado é um **registo só de acrescentar, guardado no dispositivo de cada
  membro**. Cada entrada é **assinada por quem a escreveu** e **selada (cifrada) com a chave desse
  calendário** (Scala sobre Loam).
- As entradas viajam por **relays do Logos Messaging (Waku)** e, perto, por **Bluetooth**
  (`ble_mesh`). Os relays levam mensagens seladas que não conseguem ler.
- Os **ficheiros** (cartazes, riders, contratos) ficam no Logos Storage, selados com a mesma chave.

### Quem vê e quem muda o quê

| | |
|---|---|
| **Ler um calendário** | quem tem a chave: os membros com quem foi partilhado |
| **Mudá-lo** | papéis do Scala: dono, editor (Organizador), leitor (Membro). Só quem criou um item ou um editor o pode mudar |
| **Entrar** | por convite. As cópias públicas de um evento nunca incluem dados da Rede, da Bolsa de artistas ou da Imprensa |
| **Bolsa de artistas, Rede, Imprensa** | vivem no calendário partilhado *Lisboa*: **todos os membros de Lisboa as veem**, incluindo quem entrar depois |

### O que sai do teu computador

| O quê | Para onde | Por defeito |
|---|---|---|
| Os teus calendários e ficheiros | dispositivos dos outros membros, selados, via relays Waku / Bluetooth / Logos Storage | ligado (é a app) |
| Meteorologia | Open-Meteo, com a localização do espaço **arredondada a cerca de 1 km** | ligado, pode desligar-se |
| Agenda do Luma ("o que há") | lida de hora a hora em lu.ma | ligado, pode desligar-se (fica só *atualizar agora*) |
| Cartazes dados como link | carregados desse site **só quando carregas** em *mostrar o cartaz* | imagens da web desligadas |
| Notificações | o teu próprio ecrã: por defeito só "Há novidades" / "Um evento começa em breve.", sem nomes nem texto, nada legível com o ecrã bloqueado | detalhes desligados |

O mapa é desenhado offline, sem mosaicos de mapa. A lista curta, os alertas e as caches ficam nas
definições locais deste computador. Todos os interruptores acima estão no link **PRIVACIDADE** no
topo da app.

### Limites conhecidos (a ser resolvidos a montante)

Preferimos dizer-te do que deixar-te descobrir:

- **Remover um membro ainda não o impede de ler entradas novas.** Um membro removido, ou quem tenha
  um link de partilha antigo, ainda consegue ler o que sincroniza depois, até o Scala permitir dar
  uma chave nova aos membros que ficam.
- **Tudo em Lisboa é visível para todos os membros de Lisboa.** As etiquetas de autodescrição na
  Bolsa de artistas e os contactos de Imprensa ainda não podem ser limitados a um grupo mais pequeno.
- **Apagar não é eliminar.** Um item apagado fica marcado como apagado; as cópias que já
  sincronizaram ficam nos registos dos membros até o Loam suportar compactação.
- **O teu dispositivo é o cofre.** Os registos locais estão tão seguros como o computador ou o
  telemóvel onde estão. Liga a cifra do disco (FileVault no macOS, LUKS no Linux, já vem ligada nos
  Android recentes).
- **Metadados.** Os relays conseguem ver que um dispositivo está a comunicar, quando e quanto, mas
  não o quê.

Detalhe técnico: [ADR 0021](docs/adr/0021-privacy-and-security.md) (chega com o painel de
privacidade) e o [ADR de arquitetura](docs/adr/0001-architecture.md).
