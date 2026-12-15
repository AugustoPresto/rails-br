# Changelog

Formato baseado em [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/),
versionamento [SemVer](https://semver.org/lang/pt-BR/).

## [Não lançado]

## [0.7.1] - 2026-12-14

### Alterado
- Rails 8.1 passa a ser testado no CI (Ruby 3.2, 3.3 e 3.4). Nenhuma mudança no código foi necessária.
- README com a tabela de compatibilidade atualizada e a suíte de integração em apps reais estendida ao Rails 8.1.

## [0.7.0] - 2026-12-01

### Adicionado
- Tipos `:br_cpf`, `:br_cnpj` e `:br_cep`: gravam e consultam o documento sem máscara, mantendo o texto inválido para o
  validador acusar.
- `RailsBr::Types.check!`: confere as linhas antes de `insert_all`, `upsert_all` ou `update_all`, que gravam `NULL`
  no lugar de valores e datas inválidos.
- README: consultas com texto digitado, JSON no padrão brasileiro e dados antigos inválidos.

## [0.6.0] - 2026-12-01

### Adicionado
- `RailsBr::Boleto`: leitura e validação do boleto de cobrança, pelo código de barras ou pela linha digitável, com
  conversão entre os dois, banco, valor e vencimento.
- `RailsBr::Boleto` lê também o boleto de arrecadação (contas de consumo e tributos), com segmento, valor e
  identificação da empresa.
- Validador `boleto: true`, com a opção `type:` para aceitar só cobrança ou só arrecadação.

## [0.5.0] - 2026-11-30

### Adicionado
- `RailsBr::CEP`: validação de formato e máscara, com o validador `cep: true`.
- `RailsBr::ViaCEP.lookup`: consulta de endereço por CEP no ViaCEP, sem novas dependências.
- `RailsBr::Holidays`: feriados nacionais a partir de 2003, incluindo a Sexta-feira Santa, e a data da Páscoa.
- `RailsBr::BusinessDays`: `business_day?`, `roll_forward`, `add` e `count`, nos calendários nacional e bancário,
  com datas extras.

### Corrigido
- Texto com codificação inválida (bytes fora do UTF-8, UTF-16 e afins) não levanta mais `ArgumentError` nem
  `Encoding::CompatibilityError`: em CPF, CNPJ, chave Pix e BR Code, `valid?` devolve `false` e `parse!` levanta
  `RailsBr::InvalidValueError`, assim como `Pix::BRCode.static` e `Pix::TLV.parse`.
- Os validadores ActiveModel registram um erro para texto com bytes inválidos, em vez de levantar exceção.
- `Pix::BRCode.static` aceita nome, cidade e descrição em outras codificações conversíveis para UTF-8, como
  ISO-8859-1.

## [0.4.0] - 2026-11-30

### Adicionado
- `RailsBr::InWords.number`: números inteiros por extenso, no masculino ou no feminino.
- `RailsBr::InWords.currency`: valores em reais por extenso, sempre a partir de `BigDecimal` ou `Integer`.
- `RailsBr::InWords.date`: datas por extenso.

## [0.3.0] - 2026-11-26

### Adicionado
- `scale:` no tipo `:br_currency` e em `Currency.parse`, `parse!` e `format`, para valores com mais de 2 casas.

### Corrigido
- Formulários de edição mostram `:br_currency` e `:br_date` no padrão brasileiro. Antes apareciam como `1234.5` e
  `2026-01-05`, e reenviar sem mudar nada era rejeitado.
- Um valor lido do banco com mais de 2 casas decimais não torna mais o registro inválido.

## [0.2.1] - 2026-11-26

### Alterado
- A dependência `bigdecimal` passa a ter teto (`>= 2.0`, `< 5`), o que elimina o aviso do `gem build`.
- README do pacote atualizado: instalação pelo RubyGems.

## [0.2.0] - 2026-11-26

### Adicionado
- Tipos de atributo `:br_currency` e `:br_date` (ActiveModel e ActiveRecord) e validadores
  `br_currency: true` e `br_date: true`, que acusam texto inválido.
- `RailsBr::DateFormat`: leitura estrita (`parse`, `parse!`) e formatação (`format`) de datas `dd/mm/aaaa`.
- `RailsBr::Currency`: leitura estrita (`parse`, `parse!`) e formatação (`format`) de valores em reais, sempre
  com `BigDecimal`.

## [0.1.0] - 2026-11-25

### Adicionado
- `RailsBr::Pix::BRCode.static`: geração do BR Code estático ("Pix copia e cola") com valor (`BigDecimal`,
  `Integer` ou `String`, nunca `Float`), `txid` e `infoAdicional`; remove acentos de nome e cidade e valida
  tamanhos. Reproduz byte a byte o exemplo oficial do Banco Central.
- `RailsBr::Pix::BRCode`: leitura e validação do "Pix copia e cola" (TLV/EMV, CRC16, campos obrigatórios e
  regras do Pix), com `key`, `url`, `name`, `city`, `amount` (`BigDecimal`), `txid`, `info`, `static?` e `dynamic?`.
- `RailsBr::Pix::CRC16` (CCITT-FALSE) e `RailsBr::Pix::TLV`.
- Dependência de runtime em `bigdecimal` (bundled gem a partir do Ruby 3.4).
- `RailsBr::Pix::Key`: detecção do tipo (`:cpf`, `:cnpj`, `:phone`, `:email`, `:evp`) e validação estrita
  da chave Pix, conforme os manuais do Banco Central.
- Validador ActiveModel `validates :pix_key, pix_key: true`, com mensagens em `pt-BR` e `en`.
- `RailsBr::CNPJ`: suporte ao CNPJ numérico e ao alfanumérico da Receita Federal, com `alphanumeric?`,
  máscara, normalização para maiúsculas e `parse!`.
- Validador ActiveModel `validates :cnpj, cnpj: true`, com mensagens em `pt-BR` e `en`.
- `RailsBr::Document`: base comum de CPF e CNPJ (igualdade, `to_s`, `parse!`).
- `RailsBr::CPF`: value object imutável com validação (módulo 11), máscara e `parse!`.
- Validador ActiveModel `validates :cpf, cpf: true`, com mensagens em `pt-BR` e `en`.
- Esqueleto do projeto: gemspec, estrutura `lib/`, RSpec, RuboCop, Appraisal e CI.
