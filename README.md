# Marques Na Brasa — sistema oficial (link único)

Mesmo modelo do sistema que já funciona: **página no GitHub Pages + banco no Supabase**.
Um link só abre tudo: casa no PC (aba nova, fora do WhatsApp), garçom no celular,
cliente pelo QR da mesa. Pedido do celular cai em **Comandas** no PC em segundos,
mesa travada pelo código secreto da plaquinha, login por nome/senha com as abas
que o suporte liberar pra cada pessoa.

Arquivos: `index.html` (sistema), `config.js` (ligação com o banco),
`supabase-schema.sql` (banco: tabelas, regras de acesso e cardápio de 34 itens).

## Publicar (uma vez só, ~10 min — login é do Maatheus)

### 1. Banco no Supabase
1. supabase.com → New project → nome `marques-na-brasa`, região São Paulo, senha do banco guardar.
2. SQL Editor → colar `supabase-schema.sql` inteiro → Run.
3. Authentication → Sign In / Providers → Email → **desligar "Confirm email"**
   (o login é por nome, ex.: `matheus@marques.local`, não é e-mail de verdade).
4. Authentication → Users → Add user: e-mail `matheus@marques.local`, senha que o
   Maatheus escolher, marcar auto-confirm.
5. SQL Editor → rodar (cria o suporte com todas as abas):
   ```sql
   insert into public.profiles(id,name,approved,is_support,tabs)
   select id,'Matheus',true,true,array['comandas','mesas','itens','caixa','acesso']
   from auth.users where email='matheus@marques.local';
   ```
6. Project Settings → API: copiar **Project URL** e **anon public key** para `config.js`.
   (A anon key pode ficar pública: quem protege é a regra do banco. A `service_role`
   NUNCA entra no site.)

### 2. Link no GitHub Pages
1. github.com → New repository → `marques-na-brasa` (público, igual ao outro sistema;
   o código não tem senha nenhuma).
2. Upload de `index.html` e `config.js` já preenchido.
3. Settings → Pages → Branch `main`, pasta `/ (root)` → Save.
4. Link oficial: `https://SEU-USUARIO.github.io/marques-na-brasa/`

### 3. Ligar e testar (celular → PC)
1. Abrir o link no PC, entrar como Matheus.
2. Aba **Mesas QR** → "Gerar códigos das mesas" → imprimir plaquinhas.
3. Deixar Comandas aberto no PC. Escanear a plaquinha da **Mesa 03** com o celular:
   abre só a Mesa 03, sem seletor. Preencher nome, montar pedido, enviar.
4. O pedido cai no PC em Comandas ("Chegou do celular") → Aceitar na comanda.
5. Donos/garçom: cada um toca "Primeiro acesso" no login com nome e senha;
   o suporte libera na aba **Acesso** escolhendo as abas (garçom: só Comandas).

## Regras que já estão no banco
- Cliente sem login só envia pedido pela função que confere o código da mesa:
  mudar o número no link sem o código = recusado.
- Cada pessoa só vê/usa as abas liberadas (conferido no banco, não só na tela).
- Só o suporte libera/bloqueia acessos. Suporte aparece só no rodapé:
  "Desenvolvido por EM Desenvolvimento".
- Sem `config.js` preenchido a página avisa e não finge sincronizar;
  a demonstração é só nesta tela e vem marcada como demonstração.
