# Bot WhatsApp em Nuvem Gratuita — Evolution API (Render + Neon Postgres)

Esta pasta e o arquivo [`render.yaml`](../render.yaml) na raiz do projeto configuram o **Bot WhatsApp (Evolution API v2.3.8)** para rodar **100% na nuvem gratuitamente** (sem precisar de Docker local e sem exigir cartão de crédito), com ampla margem de uso:

- **Hospedagem do Bot (`Render Free`)**: **750 horas gratuitas/mês** (suficiente para o mês inteiro; com o *keep-alive* automático no horário das UBS consome apenas ~260h/mês, deixando quase 500h/mês de folga).
- **Banco de Dados (`Neon.tech Free` ou `Supabase Free`)**: **500 MB de PostgreSQL vitalício** (não expira como o banco grátis do Render). Configuramos a Evolution API para salvar no banco **apenas as credenciais da sessão WhatsApp**, consumindo menos de **10 MB** no total!

---

## Passo a Passo Rápido (2 minutos)

### Passo 1 — Criar o Banco PostgreSQL Gratuito no Neon (30 segundos)
1. Acesse **https://neon.tech** e entre com sua conta **GitHub** (gratuito, sem cartão).
2. Clique em **New Project**, dê o nome `filafacil-evolution` e clique em **Create**.
3. Na tela inicial do projeto, clique em **Connect**, desmarque a opção *Connection pooling* (para usar a **Direct connection** na porta `5432`) e copie a URL `postgresql://...` (que termina com `?sslmode=require`).

### Passo 2 — Publicar o Bot no Render em 1 Clique (1 minuto)
1. Acesse **https://dashboard.render.com** e entre com sua conta **GitHub**.
2. Clique em **New +** > **Blueprint**.
3. Selecione o repositório **`hiagozavarize/app-filafacil`**.
4. O Render lerá automaticamente o arquivo `render.yaml` (no plano `free`) e pedirá apenas **1 campo**:
   - **`DATABASE_CONNECTION_URI`**: cole a URL `postgresql://...` copiada do Neon no Passo 1.
5. Clique em **Apply**. Em cerca de 1 a 2 minutos o serviço ficará **Live** com uma URL como:
   - `https://filafacil-evolution-api.onrender.com`

### Passo 3 — Conectar o QR Code no App FilaFácil UBS (30 segundos)
1. Abra o app **FilaFácil UBS** e toque em **Bot WhatsApp • Evolution API**.
2. Confira se a **URL da Evolution API** corresponde à URL gerada no Render (por padrão já vem preenchida como `https://filafacil-evolution-api.onrender.com`; se o Render adicionar um sufixo, basta ajustar e tocar em **Salvar Configuração**).
3. Toque em **Gerar QR Code para Conectar** e escaneie com o WhatsApp da UBS (*Aparelhos conectados > Conectar um aparelho*).

Pronto! A sessão ficará salva no banco do Neon na nuvem e todos os cliques em **Enviar Senha pelo WhatsApp** funcionarão de qualquer celular, sem depender do seu computador!
