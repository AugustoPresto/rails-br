# Relatório: rails-br 0.6.0 em aplicações Rails reais

Executado em 01/12/2026, antes da publicação, com o arquivo `.gem` gerado a partir da `main` (commit `d3e4279`).
Como reproduzir: [README](README.md).

## Resumo

- A gem **funcionou em todas as combinações declaradas** de Ruby e Rails, sem falha em testes ou sob concorrência.
- O boleto, novo na 0.6.0, funcionou com e sem Rails: leitura de cobrança e arrecadação, validador com restrição por
  tipo, e valor e vencimento gravados e relidos do banco.
- As sondagens de risco deram **o mesmo resultado da 0.5.0** nas 19 execuções com Rails. Os riscos de uso abaixo
  continuam.

## Matriz

| O quê | Execuções | Resultado |
|---|---|---|
| Apps Rails com PostgreSQL 15 | 16 combinações Ruby × Rails (2.7 a 3.4, 6.0 a 8.0) | todas passaram |
| Apps Rails com MySQL 8.0 | Ruby 2.7/Rails 6.0, 3.1/7.0 e 3.4/8.0 | todas passaram |
| Ruby sem Rails | 2.7, 3.0, 3.1, 3.2, 3.3 e 3.4 | todas passaram |

Cada app roda 24 testes (cerca de 40 mil asserções) e, em produção, com Puma e 16 threads, 3.200 requisições de
32 clientes simultâneos. Nas 19 execuções com Rails foram **456 testes sem falha** e **60.800 requisições sem
nenhuma resposta incorreta**.

## Carga com 1 milhão de registros (PostgreSQL)

Uma execução por combinação, numa única máquina (8 núcleos). Servem de ordem de grandeza: operações que não passam
pela gem variaram até 25% em relação à execução da 0.5.0. A carga não mede o boleto.

| Operação (por segundo) | Ruby 2.7, Rails 6.0 | Ruby 3.4, Rails 8.0 |
|---|---|---|
| `insert_all` com `BigDecimal` e `Date`, sem a gem | 43.364 | 57.216 |
| `insert_all` com texto brasileiro, com a gem ¹ | 35.982 | 47.352 |
| `valid?` sem validadores | 108.837 | 188.531 |
| `valid?` com um validador de formato do Rails | 69.951 | 142.501 |
| `valid?` com os 5 validadores da gem ² | 16.500 | 38.648 |
| `CPF.valid?` isolado | 138.897 | 135.642 |
| `Currency.parse` isolado | 461.803 | 555.658 |
| Gerar e validar um BR Code | 5.025 | 14.905 |

- Nos pedidos gravados por texto, nenhum campo ficou nulo e a soma no banco conferiu com a calculada em Ruby.
- ¹ Cerca de 17% mais lento, incluindo no tempo a formatação das datas em texto feita pelo próprio teste.
- ² Na 3.4, cerca de 26 µs por registro, contra 7 µs com o validador de formato. Só o CPF estava preenchido, e a
  comparação não é de igual para igual (um validador contra cinco). Há espaço para otimizar: `CPF.valid?` aloca de
  45 a 64 objetos por chamada.
- A quantidade de objetos alocados por operação não mudou em relação à 0.5.0.
- A leitura com e sem os tipos da gem não mostrou custo perceptível. A medição com a gem rodou depois da outra, com o
  cache do banco aquecido, então a vantagem observada não é significativa.
- A memória medida é dominada pelos dados que o próprio teste mantém, e não permite comparação.

## Texto com codificação inválida

A gem trata bytes inválidos como valor inválido nos documentos, no Pix, no boleto e nos validadores, o que os testes
confirmaram nos models. Em formulários HTTP, o próprio Rails recusa o parâmetro antes de chegar ao model; até a
versão 7.0, o teste de integração recebe a exceção `ActionController::BadRequest` em vez da resposta 400.

## Riscos de uso

| Comportamento | Observação |
|---|---|
| `insert_all`, `update_all` e `update_column` com texto inválido gravam `NULL` | Esses métodos pulam validações no Rails, mas aqui o dado se perde sem aviso |
| `where` com texto inválido vira `= NULL` e não encontra nada | Inclui o formato ISO (`"2026-12-31"`) |
| Em JSON, os valores saem como `"1234.5"` e `"2026-01-05"` | Devolvidos assim à aplicação, são rejeitados; formate com os métodos da gem |
| O mesmo CPF é salvo com e sem máscara, e a busca encontra só um | A gem valida, mas não padroniza antes de gravar |
| CPF inválido já existente no banco impede atualizar outros campos | Comportamento padrão de validações; vale documentar `if: :cpf_changed?` |

## O que funcionou sem ressalvas

Registro automático pelo Railtie, `eager_load` em produção, mensagens em pt-BR, somas, médias, ordenação,
agrupamento, consultas com texto brasileiro válido e com faixas de `Date`, parâmetros inesperados em formulários,
`Float` em JSON recusado, BR Code gerado por HTTP e lido de volta, primeiro uso concorrente dos módulos carregados
sob demanda e 10 mil CPFs e CNPJs gerados fora da gem (mais 20 mil adulterados, todos rejeitados).

## Limites destes testes

- Dados sintéticos. Não foram usados dados pessoais nem bases de terceiros.
- Não cobrem bancos além de PostgreSQL e MySQL, JRuby, nem uso prolongado em produção.
