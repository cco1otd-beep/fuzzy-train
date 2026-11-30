# Pega ou Larga (versão pessoal do Jonas)

App para iPhone que lê a oferta de corrida do Uber e da 99 e avisa **🟢 ACEITA / 🟡 TALVEZ / 🔴 NÃO PEGA**
com base nas metas de R$/km, R$/hora, nota do passageiro e distância de busca.

O app só informa. Ele não toca em nada nos apps de corrida.

## Como instalar (Windows + conta Apple gratuita)

1. **Baixar o app**: na aba *Releases* deste repositório, baixe o arquivo `CorridaPro.ipa` da versão mais recente.
2. **Preparar o Windows** (uma vez só): instale o iTunes e o iCloud pelo site da Apple (não pela Microsoft Store) e o programa **Sideloadly** (sideloadly.io).
3. **Preparar o iPhone** (uma vez só): Ajustes → Privacidade e Segurança → **Modo Desenvolvedor** → ligar (o iPhone reinicia).
4. Ligue o iPhone no computador com o cabo e toque em *Confiar*.
5. Abra o Sideloadly, arraste o `CorridaPro.ipa`, digite seu Apple ID e clique em **Start**.
6. No iPhone: Ajustes → Geral → VPN e Gerenciamento de Dispositivo → toque no seu Apple ID → **Confiar**.

Com conta gratuita o app vale por **7 dias**. Depois é só repetir os passos 4 e 5.

## Como usar

1. Abra o **Pega ou Larga** e aceite as notificações.
2. Aba **Metas**: preencha o que quiser. Campo em branco é ignorado (o custo por km é opcional).
3. Aba **Início**: toque no ícone ao lado de "Toque no ícone para iniciar", escolha **Pega ou Larga Leitor** e *Iniciar transmissão*.
4. Abra o Uber ou a 99. Quando chegar uma oferta, o aviso aparece no topo da tela.
5. No histórico (ou puxando a notificação), marque ✅ Aceitei ou ❌ Recusei.

Para testar sem estar em corrida: aba **Início** → *Escolher print de uma oferta*.

## Compilação

O GitHub compila sozinho (Actions → *Gerar IPA*) a cada envio e publica o `.ipa` em Releases.
