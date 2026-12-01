# SGF-IMR — Sistema Integrado de Fiscalização, Jornada e Medição (IMR)
**IFC — Campus São Bento do Sul • Pregão nº 429/2026 • Contratada: Marke Soluções Urbanas e Ambientais Ltda**

Aplicação web estática (100% client-side, pronta para hospedagem gratuita no **GitHub Pages**) que integra automaticamente as planilhas de fiscalização contratual:

1. **Planilha de Horários (`relatorio_terceirizados.csv` / `.xlsx`):** Lê os registros de entrada e saída da portaria, pareia turnos no mesmo dia, aplica a tolerância configurável, apura os minutos não trabalhados e calcula a glosa diária por funcionária conforme o **subitem 7.5.4 do Termo de Referência (Edital 90181/2026)**.
2. **Anexo IX (`MAT.UTEN`, `Custos por posto`, `Cálculo custoM²`):** Atualiza o quantitativo entregue no mês dos 51 materiais, recalcula o Módulo 5 (Insumos) e Módulo 6 (Custos Indiretos, Lucro e Tributos) e atualiza o Valor Mensal Medido.
3. **Apuração de VT & Reembolso Creche:** Deduz automaticamente a proporcionalidade de dias faturados, a glosa de faltas sem reposição, os dias de Vale Transporte não pagos e a diferença de Reembolso Creche.
4. **Instrumento de Medição de Resultado (IMR):** Calcula os 5 indicadores (EPIs/Uniformes, Tempo de Resposta, Pagamento de Salários, Falta de Materiais e a Planilha de Avaliação da Qualidade com 21 quesitos), determinando o Fator de Ajuste e o **Valor Líquido Autorizado para Emissão da Nota Fiscal**.
5. **Exportação em PDF Oficial:** Gera o pacote completo ou documentos individuais (IMR, Cálculo Mensal de Jornada por Funcionária e Demonstrativo de Conferência de NF) no layout oficial A4.

## Como publicar no GitHub Pages (igual ao exemplo `github.io`)

1. Crie um repositório público no seu GitHub (ex.: `fiscalizacao-imr-ifc`).
2. Envie o arquivo `index.html` (e `README.md`) para a raiz da branch `main`.
3. Acesse **Settings ➔ Pages ➔ Build and deployment**:
   - **Source:** `Deploy from a branch`
   - **Branch:** `main` / `/ (root)`
4. Clique em **Save**. Em cerca de 1 minuto o sistema estará no ar em `https://seu-usuario.github.io/fiscalizacao-imr-ifc/`.
