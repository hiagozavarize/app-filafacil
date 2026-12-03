# Bot WhatsApp — Evolution API (FilaFácil UBS)

Este diretório contém toda a infraestrutura pronta em **Docker Compose** para rodar a **Evolution API v2** (com PostgreSQL e Redis) utilizada pelo bot de confirmação de agendamentos do **FilaFácil UBS**.

## 1. Como subir a Evolution API

Certifique-se de ter o **Docker Desktop** instalado e aberto, depois execute:

```bash
cd evolution-api
docker compose up -d
```

A API ficará disponível em `http://localhost:8080` com as credenciais padrão já pré-configuradas no app:
- **API Key:** `filafacil-ubs-evolution-key-2026`
- **Nome da Instância:** `filafacil-ubs`

## 2. Qual URL usar no App FilaFácil UBS?

Abra a tela **Bot WhatsApp (Evolution API)** no aplicativo (pelo menu inicial, perfil ou comprovante):
- **Emulador Android:** `http://10.0.2.2:8080` *(padrão automático no Android)*
- **iOS Simulator / macOS / Web:** `http://localhost:8080` *(padrão automático nas demais plataformas)*
- **Celular físico na mesma rede Wi-Fi:** `http://SEU_IP_LOCAL:8080` (ex.: `http://192.168.1.15:8080`)
- **Servidor em nuvem (Render / VPS / Railway):** `https://sua-evolution-api.dominio.com`

## 3. Como conectar o número de WhatsApp da UBS

1. No app **FilaFácil UBS**, toque em **Bot WhatsApp (Evolution API)**.
2. Toque em **Gerar QR Code para Conectar** (o app cria a instância `filafacil-ubs` automaticamente caso ainda não exista).
3. No WhatsApp do aparelho que será o Bot da UBS, acesse **Configurações > Aparelhos conectados > Conectar um aparelho** e escaneie o QR Code exibido na tela.
4. Assim que o status mudar para **Bot Conectado**, basta clicar em **Enviar Senha pelo WhatsApp** na tela de comprovante para o bot enviar automaticamente a mensagem de confirmação ao paciente!
