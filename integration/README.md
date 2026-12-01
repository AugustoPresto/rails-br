# Testes em aplicações Rails reais

O CI testa a gem isolada. Aqui cada combinação de Ruby e Rails gera um app com `rails new`, instala a gem como um
usuário instalaria e roda contra um banco de verdade. Requer Docker com Compose.

```bash
./run.sh                  # matriz completa: PostgreSQL, MySQL e Ruby sem Rails
./run.sh 3.4 8.0          # uma combinação (PostgreSQL)
./run.sh 3.4 8.0 mysql    # uma combinação com MySQL
./run.sh scale 3.4 8.0    # carga com 1 milhão de registros
```

Por padrão, a gem vem do RubyGems, e `RAILS_BR_VERSION` escolhe a versão. Os testes atuais exigem a 0.7.0 ou mais
nova. Os resultados ficam em `results/` (fora do Git).

Para testar **antes de publicar**, gere o arquivo na raiz do projeto e informe o caminho. Só o que está empacotado é
usado.

```bash
gem build rails-br.gemspec
```

```bash
RAILS_BR_GEM=rails-br-0.7.0.gem integration/run.sh
```

## O que é verificado

| Etapa | Conteúdo |
|---|---|
| Testes do app | Boot e `eager_load`, validadores e tipos pelo Railtie, mensagens em pt-BR, gravação e releitura, agregações e consultas, reenvio do formulário de edição, valores com 4 casas, formulários HTTP, parâmetros inesperados e 10 mil documentos gerados fora da gem |
| Recursos novos | Validadores de CEP e boleto, tipos de documento, checagem em lote, extenso e dias úteis com valores do banco e texto com bytes inválidos no model e por HTTP |
| Sondagem | Registra o comportamento em casos de risco (`insert_all`, `update_all`, consultas, dados legados) |
| Produção | Puma com 16 threads e 3.200 requisições simultâneas, com cada resposta conferida |
| Sem Rails | A gem num Ruby puro, com uma consulta real ao ViaCEP e o primeiro uso concorrente dos módulos carregados sob demanda |
| Carga | 1 milhão de registros, comparando o mesmo trabalho com e sem a gem |

Os dados são sintéticos, e a única consulta externa usa um CEP público (Praça da Sé). Os documentos vêm de geradores próprios do teste, para a gem não validar o
próprio cálculo.
