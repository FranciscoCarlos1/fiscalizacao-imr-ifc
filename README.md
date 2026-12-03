# Sistema de Gestão de Contrato — Fiscalização, Jornada e Medição (IMR)
**IFC — Campus São Bento do Sul • Pregão nº 429/2026 • Contratada: Marke Soluções Urbanas e Ambientais Ltda**

Aplicação web estática (100% client-side, pronta para hospedagem gratuita no **GitHub Pages**) que integra automaticamente as planilhas de fiscalização contratual:

1. **Planilha de Horários (`relatorio_terceirizados.csv` / `.xlsx`):** Lê os registros de entrada e saída da portaria, pareia turnos no mesmo dia, aplica a tolerância configurável, apura os minutos não trabalhados e calcula a glosa diária por funcionária conforme o **subitem 7.5.4 do Termo de Referência (Edital 90181/2026)**.
2. **Anexo IX (`MAT.UTEN`, `Custos por posto`, `Cálculo custoM²`):** Atualiza o quantitativo mensal dos 51 materiais, recalcula o Módulo 5 (Insumos) e o Módulo 6 (Custos Indiretos, Lucro e Tributos) e atualiza o Valor Mensal Medido. Novembro/2026 usa seus parâmetros próprios da planilha (equipamentos de R$ 6,50 e base de R$ 30.746,26); as competências seguintes usam as 18 categorias e a base contratual de R$ 40.149,99 da planilha de dezembro/2026.
3. **Apuração de VT & Reembolso Creche:** Deduz automaticamente a proporcionalidade de dias faturados, a glosa de faltas sem reposição, os dias de Vale Transporte não pagos e a diferença de Reembolso Creche.
4. **Instrumento de Medição de Resultado (IMR):** Calcula os 5 indicadores (EPIs/Uniformes, Tempo de Resposta, Pagamento de Salários, Falta de Materiais e a Planilha de Avaliação da Qualidade com 21 quesitos), determinando o Fator de Ajuste e o **Valor Líquido Autorizado para Emissão da Nota Fiscal**.
5. **Exportação em PDF Oficial:** Gera o pacote completo ou documentos individuais (IMR, Cálculo Mensal de Jornada por Funcionária e Demonstrativo de Conferência de NF) no layout oficial A4.

## Dados compartilhados e armazenamento

O sistema pode compartilhar os dados entre usuários por meio do Supabase. Para ativar a integração neste projeto:

1. No Supabase, abra **SQL Editor** e execute [`supabase-setup.sql`](./supabase-setup.sql). O script preserva as contas existentes, atribui **Administrador** a `francisco.sousa@ifc.edu.br` sem alterar e-mail ou senha e atribui **Fiscal editor** aos demais usuários existentes.
2. A URL e a chave **publishable** do projeto estão configuradas no `index.html`. Se gerar uma nova chave, atualize `SUPABASE_PUBLISHABLE_KEY` no arquivo. Nunca use nem publique a chave `service_role` ou outra chave secreta.
3. Publique a Edge Function de gestão de usuários com o Supabase CLI: `supabase functions deploy manage-app-users --project-ref boblosvyacmavhayerre`. A função usa a chave `service_role` somente no servidor. Ela valida a sessão e exige papel de administrador antes de convidar usuários, listar contas ou alterar papéis.
4. Em **Authentication → Settings**, mantenha desativado o cadastro público. Convites por e-mail dependem do SMTP configurado no Supabase; o SMTP padrão tem limite baixo e pode exigir um provedor SMTP próprio para convidar fiscais.
5. Antes do primeiro acesso, exporte um **Backup JSON**. Entre primeiro com a conta Administrador para inicializar a tabela ou migrar o snapshot existente; depois, os demais usuários poderão entrar. Dados locais de outros navegadores não são mesclados automaticamente.

Os papéis são aplicados também pelas políticas RLS: **Administrador** gerencia contratos e usuários; **Fiscal editor** consulta e altera dados, mas não gerencia usuários nem contratos; **Consulta** vê os dados e relatórios sem poder salvá-los. A conta existente do administrador principal não é recriada nem tem suas credenciais modificadas. Se dois editores alterarem dados simultaneamente, o sistema bloqueia uma gravação conflitante em vez de sobrescrever silenciosamente; recarregue a página para obter a versão mais recente.

Os contratos são compartilhados e selecionáveis no cabeçalho. Cada novo contrato começa com competências, funcionárias e Anexo IX próprios, sem copiar os dados operacionais do contrato atual; o encerramento preserva o histórico e impede alterações pelos fiscais editores. A migração converte automaticamente o snapshot compartilhado atual para o novo formato, mantendo os dados existentes como o contrato atual. Antes de medir ou autorizar uma nota de um novo contrato, confira os parâmetros e custos do Anexo IX, pois as fórmulas de cálculo continuam usando as bases atualmente configuradas no sistema.

Para redefinir a senha, informe seu e-mail na tela de login e clique em **Esqueci minha senha**. Abra o link recebido por e-mail, crie e confirme a nova senha; o link retorna ao endereço publicado no GitHub Pages.

Os dados da competência são salvos automaticamente. Para iniciar outro mês, use **Encerrar mês e iniciar próximo**: a competência atual permanece no histórico, a nova começa com a jornada em branco e os materiais recebem as quantidades mensais estimadas (quantidade anual ÷ 12) do Anexo IX, que podem ser ajustadas para as entregas reais. A importação de CSV/Excel mantém somente registros datados no mês selecionado. O preenchimento manual cria linhas pendentes para cada funcionária ativa em todos os dias do mês; elas não contam como faltas até que os minutos trabalhados sejam informados. Use o seletor de competências para consultar meses anteriores e gerar novamente seus relatórios.

O cadastro da aba **Funcionárias** é compartilhado entre as competências do contrato selecionado. Arquivar uma funcionária impede que seja incluída em novos preenchimentos manuais, sem apagar seus registros e relatórios anteriores; é possível reativá-la posteriormente.

O armazenamento local fica no navegador e no dispositivo atuais; limpar os dados do navegador pode removê-lo. Exporte regularmente o **Backup JSON** para manter uma cópia externa. Os PDFs continuam sendo gerados na aba de relatórios para a competência carregada.

Na aba de relatórios, selecione **Relatório Mensal de Entrega de Materiais** para exportar os 51 itens, inclusive os sem entrega, com quantidade fracionária, valor unitário, total por item e total do mês. A jornada identifica feriados nacionais e os feriados locais configurados para São Bento do Sul (aniversário municipal em 23/09 e Corpus Christi); dias sem ponto nesses feriados não geram glosa, mas jornadas registradas são apuradas normalmente.

Na aba **Materiais & Custos**, importe uma foto de nota fiscal para reconhecer no próprio navegador o número, série, emissão, emitente, destinatário e valores. O sistema também lê a tabela de produtos e sugere automaticamente o vínculo mais próximo na MAT.UTEN, preenchendo as quantidades que o OCR conseguir identificar. Confira as sugestões e complete os campos de quantidade que ficarem em branco antes de salvar; somente os itens conferidos são somados à competência escolhida. Notas já contabilizadas não são somadas novamente. A lista de notas permite excluir uma importação incorreta; os itens vinculados são descontados da MAT.UTEN após confirmação. As notas e itens ficam no histórico da competência e no Backup JSON, mas a imagem não é armazenada. O mês inicial do seletor é dezembro/2026.

Para consultar o conteúdo integral do Anexo IX, importe o arquivo XLSX no cartão **Planilha Anexo IX completa** da aba Materiais & Custos. O sistema exibe todas as abas e linhas com conteúdo, guarda essa cópia no navegador e a inclui no Backup JSON.

## Como publicar no GitHub Pages (igual ao exemplo `github.io`)

1. Crie um repositório público no seu GitHub (ex.: `fiscalizacao-imr-ifc`).
2. Envie o arquivo `index.html` (e `README.md`) para a raiz da branch `main`.
3. Acesse **Settings ➔ Pages ➔ Build and deployment**:
   - **Source:** `Deploy from a branch`
   - **Branch:** `main` / `/ (root)`
4. Clique em **Save**. Em cerca de 1 minuto o sistema estará no ar em `https://seu-usuario.github.io/fiscalizacao-imr-ifc/`.
