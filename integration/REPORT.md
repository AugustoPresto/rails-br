# Relatório: rails-br 0.7.0 em aplicações Rails reais

Executado em 01/12/2026, antes da publicação, com o arquivo `.gem` gerado do conteúdo da versão 0.7.0 (commit
`f9cb270` da `main`). Como reproduzir: [README](README.md).

As 4 combinações com Rails 8.1 foram acrescentadas em dezembro de 2026, já com a gem **publicada no RubyGems**
(0.7.0), que tem o mesmo conteúdo.

## Resumo

- A gem **funcionou em todas as combinações declaradas** de Ruby e Rails, inclusive o Rails 8.1, sem falha em testes
  ou sob concorrência.
- Os recursos novos funcionaram nos bancos reais: os tipos `:br_cpf` e `:br_cnpj` gravaram e consultaram sem máscara,
  e `RailsBr::Types.check!` impediu a gravação em lote de linhas com texto inválido.
- As sondagens de risco, que não usam os recursos novos, deram **o mesmo resultado da 0.6.0** nas 19 execuções
  com Rails 6.0 a 8.0, e o mesmo do Rails 8.0 nas 4 com Rails 8.1. Nada mudou para quem não os adota.

## Matriz

| O quê | Execuções | Resultado |
|---|---|---|
| Apps Rails com PostgreSQL 15 | 19 combinações Ruby × Rails (2.7 a 3.4, 6.0 a 8.1) | todas passaram |
| Apps Rails com MySQL 8.0 | Ruby 2.7/Rails 6.0, 3.1/7.0, 3.4/8.0 e 3.4/8.1 | todas passaram |
| Ruby sem Rails | 2.7, 3.0, 3.1, 3.2, 3.3 e 3.4 | todas passaram |

Cada app roda 26 testes (cerca de 40 mil asserções) e, em produção, com Puma e 16 threads, 3.200 requisições de
32 clientes simultâneos. Nas 23 execuções com Rails foram **598 testes sem falha** e **73.600 requisições sem
nenhuma resposta incorreta**.

## Carga com 1 milhão de registros (PostgreSQL)

Uma execução por combinação, numa única máquina (8 núcleos). Servem de ordem de grandeza: operações que não passam
pela gem variaram até 10% em relação à execução da 0.6.0. A carga não mede o boleto, os tipos de documento nem o
`check!`.

| Operação (por segundo) | Ruby 2.7, Rails 6.0 | Ruby 3.4, Rails 8.0 |
|---|---|---|
| `insert_all` com `BigDecimal` e `Date`, sem a gem | 39.217 | 57.106 |
| `insert_all` com texto brasileiro, com a gem ¹ | 33.718 | 47.608 |
| `valid?` sem validadores | 104.654 | 186.292 |
| `valid?` com um validador de formato do Rails | 70.333 | 138.105 |
| `valid?` com os 5 validadores da gem ² | 15.894 | 38.620 |
| `CPF.valid?` isolado | 133.150 | 133.027 |
| `Currency.parse` isolado | 454.023 | 541.661 |
| Gerar e validar um BR Code | 4.902 | 13.879 |

- Nos pedidos gravados por texto, nenhum campo ficou nulo e a soma no banco conferiu com a calculada em Ruby.
- ¹ De 14% a 17% mais lento, incluindo no tempo a formatação das datas em texto feita pelo próprio teste.
- ² Na 3.4, cerca de 26 µs por registro, contra 7 µs com o validador de formato. Só o CPF estava preenchido, e a
  comparação não é de igual para igual (um validador contra cinco). Há espaço para otimizar: `CPF.valid?` aloca de
  45 a 64 objetos por chamada.
- A quantidade de objetos alocados por operação não mudou em relação à 0.6.0.
- A leitura com e sem os tipos da gem não mostrou custo perceptível. A medição com a gem rodou depois da outra, com o
  cache do banco aquecido, então a vantagem observada não é significativa.
- A memória medida é dominada pelos dados que o próprio teste mantém, e não permite comparação.

## Texto com codificação inválida

A gem trata bytes inválidos como valor inválido nos documentos, no Pix, no boleto e nos validadores, o que os testes
confirmaram nos models. Em formulários HTTP, o próprio Rails recusa o parâmetro antes de chegar ao model; até a
versão 7.0, o teste de integração recebe a exceção `ActionController::BadRequest` em vez da resposta 400.

## Riscos de uso

São comportamentos do Rails que a gem não muda sozinha. A coluna da direita diz como evitar cada um.

| Comportamento | Como evitar (0.7.0) |
|---|---|
| `insert_all`, `update_all` e `update_column` com texto inválido gravam `NULL` sem aviso | Chamar `RailsBr::Types.check!` antes. Não é automático |
| `where` com texto inválido vira `= NULL` e não encontra nada, inclusive no formato ISO | Converter antes com `parse!` |
| Em JSON, os valores saem como `"1234.5"` e `"2026-01-05"`, que os tipos rejeitam | Formatar na saída |
| O mesmo CPF é salvo com e sem máscara, e a busca encontra só um | Usar os tipos `:br_cpf`, `:br_cnpj` e `:br_cep` e converter os dados antigos |
| CPF inválido já existente no banco impede atualizar outros campos | `validates :cpf, cpf: true, if: :cpf_changed?` |

Os exemplos de cada solução estão no [README da gem](../README.md).

## O que funcionou sem ressalvas

Registro automático pelo Railtie, `eager_load` em produção, mensagens em pt-BR, somas, médias, ordenação,
agrupamento, consultas com texto brasileiro válido e com faixas de `Date`, parâmetros inesperados em formulários,
`Float` em JSON recusado, BR Code gerado por HTTP e lido de volta, primeiro uso concorrente dos módulos carregados
sob demanda e 10 mil CPFs e CNPJs gerados fora da gem (mais 20 mil adulterados, todos rejeitados).

## Limites destes testes

- Dados sintéticos. Não foram usados dados pessoais nem bases de terceiros.
- Não cobrem bancos além de PostgreSQL e MySQL, JRuby, nem uso prolongado em produção.
