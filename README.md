# rails-br

[![Gem Version](https://img.shields.io/gem/v/rails-br.svg)](https://rubygems.org/gems/rails-br)
[![CI](https://github.com/AugustoPresto/rails-br/actions/workflows/ci.yml/badge.svg)](https://github.com/AugustoPresto/rails-br/actions/workflows/ci.yml)
[![Licença: MIT](https://img.shields.io/badge/licen%C3%A7a-MIT-blue.svg)](LICENSE.txt)
![Ruby](https://img.shields.io/badge/ruby-%E2%89%A5%202.7-red.svg)
![Rails](https://img.shields.io/badge/rails-%E2%89%A5%206.0%20(opcional)-red.svg)

Helpers brasileiros para Ruby e Rails: **CPF**, **CNPJ** (inclusive o alfanumérico), **Pix** (chaves e BR Code),
**moeda**, **data**, **por extenso**, **CEP** (com consulta no ViaCEP), **feriados**,
**dias úteis** e **boleto** (linha digitável e código de barras).
Sucessora moderna da [Brazilian Rails](https://github.com/tapajos/brazilian-rails), arquivada desde 2018.

> **Status:** versão 0.7.1. A API pode mudar até a 1.0, seguindo o [SemVer](https://semver.org/lang/pt-BR/).

## Por que esta gem

- **Sem monkey patching.** Nada de reabrir `String`, `Numeric` ou `Date`. Usamos value objects
  (`RailsBr::CPF.new("...")`) e validadores ActiveModel.
- **Núcleo em Ruby puro.** O Rails é opcional; a integração (Railtie, I18n, validadores) só é carregada
  quando ele está presente.
- **Segue a documentação oficial.** O CNPJ alfanumérico segue a Receita Federal, e o Pix segue os manuais do
  Banco Central. O CRC16 reproduz todos os exemplos oficiais, e o payload gerado é idêntico ao do manual.
- **Retrocompatível.** Ruby 2.7 a 3.4 e Rails 6.0 a 8.1, testados no CI.
- **Dinheiro com `BigDecimal`**, nunca `Float`.

## Instalação

Adicione ao `Gemfile` e rode `bundle install`:

```ruby
gem "rails-br", "~> 0.7"
```

Ou instale diretamente:

```bash
gem install rails-br
```

Não há dependências de runtime além do `bigdecimal`. O Rails (`activemodel`) só é necessário se você
usar os validadores ou os tipos de atributo.

## Recursos

| Recurso | Classe | Para quê |
|---|---|---|
| CPF | `RailsBr::CPF` | Validar e formatar |
| CNPJ | `RailsBr::CNPJ` | Validar e formatar, no formato numérico e no alfanumérico |
| CEP | `RailsBr::CEP` | Validar o formato e aplicar a máscara |
| Endereço por CEP | `RailsBr::ViaCEP` | Consultar o endereço no ViaCEP |
| Chave Pix | `RailsBr::Pix::Key` | Detectar o tipo e validar (CPF, CNPJ, telefone, e-mail, chave aleatória) |
| BR Code | `RailsBr::Pix::BRCode` | Ler, validar e gerar o "Pix copia e cola" |
| Moeda | `RailsBr::Currency` | Ler e formatar valores em reais |
| Data | `RailsBr::DateFormat` | Ler e formatar datas `dd/mm/aaaa` |
| Por extenso | `RailsBr::InWords` | Escrever números, valores em reais e datas |
| Feriados | `RailsBr::Holidays` | Listar e consultar os feriados nacionais |
| Dias úteis | `RailsBr::BusinessDays` | Conferir, somar e contar dias úteis (nacional ou bancário) |
| Boleto | `RailsBr::Boleto` | Ler e validar cobrança e arrecadação, pela linha digitável ou pelo código de barras |
| ActiveModel | `cpf`, `cnpj`, `cep`, `boleto`, `pix_key`, `br_currency`, `br_date` | Validadores com mensagens em `pt-BR` e `en` |
| Tipos | `:br_currency`, `:br_date`, `:br_cpf`, `:br_cnpj`, `:br_cep` | Atributos que leem texto brasileiro e gravam padronizado |

Todas as classes são carregadas sob demanda: `require "rails_br"` registra tudo, e cada módulo só é lido do
disco no primeiro uso.

## Uso

### CPF

```ruby
require "rails_br"

cpf = RailsBr::CPF.new("111.444.777-35")
cpf.valid?      # => true
cpf.digits      # => "11144477735"
cpf.formatted   # => "111.444.777-35"

RailsBr::CPF.valid?("111.111.111-11")  # => false (sequência repetida)
RailsBr::CPF.valid?(nil)               # => false
RailsBr::CPF.parse!("123")             # => raises RailsBr::InvalidValueError
```

A entrada é tolerante: aceita máscara e espaços. Apenas `.`, `-` e espaços são removidos. Zeros à esquerda
perdidos em um `Integer` **não** são completados: use `String`.

### CNPJ (numérico e alfanumérico)

```ruby
cnpj = RailsBr::CNPJ.new("12.ABC.345/01DE-35")
cnpj.valid?         # => true
cnpj.alphanumeric?  # => true
cnpj.formatted      # => "12.ABC.345/01DE-35"
cnpj.to_s           # => "12ABC34501DE35"

RailsBr::CNPJ.valid?("11.222.333/0001-81")  # => true (formato numérico)
RailsBr::CNPJ.valid?("12.abc.345/01de-35")  # => true (minúsculas são normalizadas)
RailsBr::CNPJ.parse!("123")                 # => raises RailsBr::InvalidValueError
```

O cálculo segue a Receita Federal: módulo 11, pesos de 2 a 9 e valor ASCII de cada caractere menos 48.
Os 2 dígitos verificadores são sempre numéricos.

### CEP

```ruby
cep = RailsBr::CEP.new("01001000")
cep.valid?      # => true
cep.formatted   # => "01001-000"
cep.digits      # => "01001000"

RailsBr::CEP.valid?("1001-000")  # => false
```

A validação é só de **formato** (8 dígitos): os Correios não publicam dígito verificador nem faixas inválidas, então
`00000-000` também passa. Formato válido não significa que o CEP existe. Guarde o CEP como texto, porque um número
inteiro perde o zero à esquerda.

### Consulta de endereço (ViaCEP)

```ruby
address = RailsBr::ViaCEP.lookup("01001-000")
address.logradouro  # => "Praça da Sé"
address.bairro      # => "Sé"
address.localidade  # => "São Paulo"
address.uf          # => "SP"

RailsBr::ViaCEP.lookup("99999-999")  # => nil (não existe na base do ViaCEP)
```

É a única parte da gem que acessa a rede, e só quando você chama `lookup`: os validadores não fazem consultas.

| Situação | Resultado |
|---|---|
| CEP em formato inválido | `RailsBr::InvalidValueError`, sem acessar a rede |
| CEP não encontrado | `nil` |
| Falha de rede, tempo esgotado, status diferente de 200 ou resposta inesperada | `RailsBr::ViaCEP::Error` |

```ruby
def address_for(zip_code)
  Rails.cache.fetch(["viacep", zip_code], expires_in: 1.week, skip_nil: true) do
    RailsBr::ViaCEP.lookup(zip_code, timeout: 2)&.to_h
  end
rescue RailsBr::ViaCEP::Error
  nil # deixe a pessoa digitar o endereço
end
```

O [ViaCEP](https://viacep.com.br/) é um serviço gratuito de terceiros, sem garantia de disponibilidade, e avisa que o
uso massivo (como validar uma base inteira) pode bloquear o acesso por tempo indeterminado. Evite chamá-lo dentro de
transações ou validações. O `timeout:` (padrão: 5 segundos) vale para cada etapa da conexão. Para usar outro cliente
HTTP, ou um substituto nos testes, passe `http:` com um objeto que receba `(uri, timeout)` e devolva
`[status, corpo]`:

```ruby
fake = ->(_uri, _timeout) { [200, '{"cep": "01001-000", "uf": "SP"}'] }
RailsBr::ViaCEP.lookup("01001000", http: fake).uf  # => "SP"
```

### Chave Pix

```ruby
key = RailsBr::Pix::Key.new("+5561912345678")
key.valid?  # => true
key.type    # => :phone   (:cpf, :cnpj, :phone, :email ou :evp)

RailsBr::Pix::Key.type_of("123e4567-e12b-12d1-a456-426655440000")  # => :evp
RailsBr::Pix::Key.valid?("111.444.777-35")  # => false (use só os dígitos)
RailsBr::Pix::Key.parse!("lixo")            # => raises RailsBr::InvalidValueError
```

A validação é **estrita**, como no DICT do Banco Central, e não normaliza a chave:

| Tipo | Formato |
|---|---|
| `:cpf` | 11 dígitos, sem máscara, com dígitos verificadores corretos |
| `:cnpj` | 14 caracteres (numérico ou alfanumérico), sem máscara, com dígitos verificadores corretos |
| `:phone` | formato internacional E.164 (`+5561912345678`); o `+55` não é exigido pela especificação |
| `:email` | até 77 caracteres, em minúsculas |
| `:evp` | chave aleatória: UUID com hífens, em minúsculas |

### BR Code ("Pix copia e cola")

Para **ler e validar** um payload:

```ruby
code = RailsBr::Pix::BRCode.new(payload)
code.valid?     # => true (estrutura, CRC16 e regras do Pix)
code.static?    # => true se tem chave Pix; code.dynamic? se tem URL
code.key        # => #<RailsBr::Pix::Key> (code.key.type => :evp)
code.name       # => "Fulano de Tal"
code.city       # => "BRASILIA"
code.amount     # => BigDecimal("100.50") ou nil
code.txid       # => "ABC123" (nil quando o payload traz "***")

RailsBr::Pix::BRCode.new("lixo").error  # => motivo da invalidez
RailsBr::Pix::BRCode.parse!(payload)    # => raises RailsBr::InvalidValueError (com o motivo)
RailsBr::Pix::CRC16.checksum("...6304") # => "1D3D"
```

Lê QR Codes estáticos, dinâmicos e com recorrência. Espaços e quebras de linha nas pontas são ignorados.

Para **gerar** o "Pix copia e cola" de uma chave fixa (QR Code estático):

```ruby
require "bigdecimal"

code = RailsBr::Pix::BRCode.static(
  key: "123e4567-e12b-12d1-a456-426655440000",
  name: "Fulano de Tal",
  city: "Brasília",              # acentos são removidos
  amount: BigDecimal("100.50"),  # opcional; BigDecimal, Integer ou String, nunca Float
  txid: "PEDIDO42",              # opcional (1 a 25 letras ou dígitos)
  info: "Pedido 42"              # opcional
)
code.to_s    # => "00020126580014br.gov.bcb.pix0136...6304XXXX"
code.valid?  # => true
```

Sem `txid`, o payload leva `***`. Nome e cidade precisam caber em 25 e 15 caracteres ASCII, depois de
remover os acentos. Dados inválidos levantam `RailsBr::InvalidValueError`.

> A gem **gera e lê** o payload, mas não desenha o QR Code. Use uma biblioteca de QR Code (como `rqrcode`) sobre
> o texto de `code.to_s`.

### Moeda

```ruby
require "bigdecimal"

RailsBr::Currency.parse("R$ 1.234,56")  # => BigDecimal("1234.56")
RailsBr::Currency.parse("-1.234")       # => BigDecimal("-1234")
RailsBr::Currency.parse("1234.56")      # => nil (formato americano)
RailsBr::Currency.parse!("abc")         # => raises RailsBr::InvalidValueError

RailsBr::Currency.format(BigDecimal("1234.5"))             # => "R$ 1.234,50"
RailsBr::Currency.format(BigDecimal("-1"), symbol: false)  # => "-1,00"
```

- **Leitura:** `R$` e sinal negativo são opcionais, e o espaço não separável é aceito. Um ponto seguido de
  3 dígitos é sempre separador de milhar. Formato americano, milhar mal agrupado e mais de 2 casas são
  rejeitados, sem adivinhar nem arredondar. Só `String` é lida.
- **Formatação:** aceita `BigDecimal` ou `Integer`, nunca `Float`, com até 2 casas. Arredonde antes, com a
  regra adequada ao seu caso.

### Data

```ruby
require "date"

RailsBr::DateFormat.parse("31/12/2026")           # => #<Date 2026-12-31>
RailsBr::DateFormat.parse("31/02/2026")           # => nil (data inexistente)
RailsBr::DateFormat.parse!("31/12/26")            # => raises RailsBr::InvalidValueError
RailsBr::DateFormat.format(Date.new(2026, 1, 5))  # => "05/01/2026"
```

- **Leitura:** `dd/mm/aaaa`, com dia e mês de 1 ou 2 dígitos. Ano com 2 dígitos, outros separadores, hora e
  texto sobrando são rejeitados. Diferente do `Date.strptime`, nada é ignorado no fim do texto.
- **Formatação:** aceita `Date` (ou `DateTime`, do qual só a data é usada). `Time` não é aceito: converta com
  `to_date`, escolhendo o fuso antes.

### Validação no ActiveModel / Rails

```ruby
class Company < ApplicationRecord
  validates :cpf, presence: true, cpf: true
  validates :cnpj, presence: true, cnpj: true
  validates :zip_code, cep: true
  validates :pix_key, presence: true, pix_key: true
  validates :payment_slip, boleto: true                       # cobrança ou arrecadação
  validates :supplier_slip, boleto: { type: :bank }           # só cobrança
end
```

No Rails, os validadores e as traduções (`pt-BR` e `en`) são carregados automaticamente. Fora do Rails, use
`require "rails_br/validators"` (requer `activemodel`). Valores em branco são ignorados; combine com
`presence: true` para exigir o campo.

As mensagens ficam em `errors.messages.invalid_cpf`, `invalid_cnpj`, `invalid_cep`,
`invalid_boleto`, `invalid_pix_key`, `invalid_br_currency` e `invalid_br_date`, e podem ser sobrescritas no `config/locales` da sua aplicação
ou com `message:`. As mensagens padrão do Rails em português (como a do `presence`) não fazem parte desta gem:
use, por exemplo, a `rails-i18n`.

### Atributos `:br_currency` e `:br_date`

```ruby
class Order < ApplicationRecord
  attribute :price, :br_currency
  attribute :due_on, :br_date

  validates :price, presence: true, br_currency: true
  validates :due_on, br_date: true
end

order = Order.new(price: "R$ 1.234,56", due_on: "31/12/2026")
order.price   # => BigDecimal("1234.56")
order.due_on  # => #<Date 2026-12-31>

order = Order.new(price: "abc", due_on: "31/02/2026")
order.price   # => nil
order.valid?  # => false, com "não é um valor em reais válido" no locale pt-BR
```

- Funcionam no `ActiveModel::Attributes` e no ActiveRecord, sobre colunas `decimal` e `date`. Fora do Rails, use
  `require "rails_br/types"` e `require "rails_br/validators"`.
- Texto inválido vira `nil`, então **use sempre os validadores**: eles examinam o valor digitado, e `allow_nil` ou
  `allow_blank` não escondem o erro. Com `presence: true`, um texto inválido acusa também o campo em branco.
- Texto é sempre lido no padrão brasileiro, inclusive em consultas: `where(due_on: "31/12/2026")` funciona, mas
  `where(due_on: "2026-12-31")` não. Veja [como consultar com texto digitado](#consultas-com-texto-digitado).
- No Rails, `text_field`, `search_field`, `telephone_field` e `hidden_field` mostram esses atributos no padrão
  brasileiro (`1.234,56` e `31/12/2026`), inclusive ao editar um registro salvo. Para usar outro texto, informe
  `value:`.
- `<input type="date">` (`date_field`) envia `aaaa-mm-dd`, que o `:br_date` rejeita. Use `text_field`.
- Em JSON, os valores continuam no padrão do Rails (`"1234.5"`, `"2026-01-05"`), que os tipos não leem de volta.
  Veja [JSON no padrão brasileiro](#json-no-padrão-brasileiro).
- Na migração, defina a precisão da coluna (por exemplo `precision: 10, scale: 2`).
- São aceitas 2 casas decimais. Para colunas mais precisas (preço unitário, cotação), declare a mesma escala no
  atributo: `attribute :unit_price, :br_currency, scale: 4`. Um valor já gravado com mais casas não impede
  atualizar o restante do registro.

### Atributos `:br_cpf`, `:br_cnpj` e `:br_cep`

Gravam o documento **sem máscara**, para o mesmo CPF não ficar salvo de dois jeitos.

```ruby
class Customer < ApplicationRecord
  attribute :cpf, :br_cpf
  attribute :zip_code, :br_cep

  validates :cpf, cpf: true, uniqueness: { allow_blank: true }
  validates :zip_code, cep: true
end

customer = Customer.new(cpf: "111.444.777-35", zip_code: "01001-000")
customer.cpf       # => "11144477735"
customer.zip_code  # => "01001000"

Customer.where(cpf: "111.444.777-35")  # consulta por "11144477735"

Customer.new(cpf: "123.4").cpf  # => "123.4" (inválido: fica como foi digitado)
```

- Use colunas de texto e **mantenha os validadores**: o tipo normaliza, mas não recusa.
- A normalização vale também em `insert_all`, `update_all` e nas consultas. No CNPJ, as letras ficam maiúsculas.
- Nos campos de texto do Rails, o documento válido aparece com máscara.
- **Antes de adotar numa tabela com dados**, converta o que já está salvo com máscara. O valor antigo é lido como está,
  mas as consultas passam a procurar sem máscara e não o encontram:

```ruby
Customer.where.not(cpf: nil).find_each do |customer|
  document = RailsBr::CPF.new(customer.cpf)
  customer.update_column(:cpf, document.digits) if document.valid?
end
```

### Gravação em lote

`insert_all`, `upsert_all`, `update_all` e `update_column` pulam as validações do Rails. Um valor ou uma data que não
pode ser lido vira **`NULL`, sem aviso**, e um documento inválido é gravado como está. Confira antes com
`RailsBr::Types.check!`, que devolve as próprias linhas ou levanta `RailsBr::InvalidValueError`:

```ruby
rows = [{ price: "R$ 10,00", due_on: "31/12/2026" }, { price: "10.00", due_on: "31/02/2026" }]

Order.insert_all(RailsBr::Types.check!(Order, rows))
# RailsBr::InvalidValueError: valores inválidos: linha 2, price: "10.00"; linha 2, due_on: "31/02/2026"

Order.where(id: 1).update_all(RailsBr::Types.check!(Order, price: "12,50"))
```

A checagem não é automática: em parte das versões do Rails, o texto já chega como `nil` ao tipo, e a gem não altera o
ActiveRecord. Ela olha só os atributos com tipos `:br_*` e ignora valores em branco.

### Consultas com texto digitado

Numa consulta, um valor ou data que não pode ser lido vira `nil`: `where(due_on: "2026-12-31")` procura
`due_on IS NULL` ou `= NULL`, sem acusar nada. Quando o texto vem de quem usa o sistema, converta antes com `parse!`:

```ruby
def index
  @orders = Order.all
  return if params[:due_on].blank?

  @orders = @orders.where(due_on: RailsBr::DateFormat.parse!(params[:due_on]))
rescue RailsBr::InvalidValueError => e
  @orders = Order.none
  flash.now[:alert] = e.message
end
```

Para valores, use `RailsBr::Currency.parse!`.

### JSON no padrão brasileiro

Se a API precisa receber de volta o que enviou, formate na saída:

```ruby
class Order < ApplicationRecord
  attribute :price, :br_currency
  attribute :due_on, :br_date

  def as_br_json
    as_json.merge(
      "price" => price && RailsBr::Currency.format(price),
      "due_on" => due_on && RailsBr::DateFormat.format(due_on)
    )
  end
end

order = Order.new(price: "1.234,50", due_on: "05/01/2026")
order.as_br_json.values_at("price", "due_on")  # => ["R$ 1.234,50", "05/01/2026"]
```

Em atributos com `scale:`, passe a mesma escala a `Currency.format`.

### Dados antigos inválidos

Como em qualquer validação do Rails, um CPF inválido já gravado impede atualizar **qualquer** campo do registro. Para
cobrar só o que for alterado:

```ruby
validates :cpf, cpf: true, if: :cpf_changed?
```

Para encontrar e corrigir o que está no banco:

```ruby
Customer.where.not(cpf: [nil, ""]).find_each.reject { |customer| RailsBr::CPF.valid?(customer.cpf) }
```

### Por extenso

```ruby
RailsBr::InWords.number(1_200)                    # => "mil e duzentos"
RailsBr::InWords.number(1_892)                    # => "mil oitocentos e noventa e dois"
RailsBr::InWords.number(-21)                      # => "menos vinte e um"
RailsBr::InWords.number(2_000, gender: :female)   # => "duas mil"

RailsBr::InWords.currency(BigDecimal("1.50"))     # => "um real e cinquenta centavos"
RailsBr::InWords.currency(1_000_000)              # => "um milhão de reais"
RailsBr::InWords.currency(BigDecimal("0.05"))     # => "cinco centavos"

RailsBr::InWords.date(Date.new(2026, 1, 1))
# => "primeiro de janeiro de dois mil e vinte e seis"
```

- `number` aceita só `Integer`; `currency`, `BigDecimal` ou `Integer` com até 2 casas, sem arredondar. O limite é
  999 trilhões; `date`, um `Date` com ano entre 1 e 9999. Outros valores, inclusive `Float`, `Time` e `nil`,
  levantam `RailsBr::InvalidValueError`.
- O texto sai em minúsculas e sem vírgulas; 1000 é "mil".
- A conjunção "e" liga centenas, dezenas e unidades. Entre os grupos de três algarismos, só antes do último,
  quando ele é menor que 100 ou uma centena exata.

### Feriados nacionais

```ruby
RailsBr::Holidays.holiday?(Date.new(2026, 11, 20))  # => true
RailsBr::Holidays.holiday?(Date.new(2026, 2, 17))   # => false (Carnaval não é feriado nacional)

RailsBr::Holidays.of(2026).map { |h| [h.date.strftime("%d/%m"), h.name] }.first(2)
# => [["01/01", "Confraternização Universal"], ["03/04", "Paixão de Cristo"]]

RailsBr::Holidays.easter(2026)  # => #<Date 2026-04-05>
```

A lista segue a legislação federal: 1º/1, 21/4, 1º/5, 7/9, 2/11, 15/11 e 25/12 (Lei 662/1949, redação da Lei
10.607/2002), 12/10 (Lei 6.802/1980) e 20/11 a partir de 2024 (Lei 14.759/2023). A **Sexta-feira Santa** também
entra: a Lei 9.093/1995 a trata como feriado religioso declarado em lei municipal, mas o calendário do governo federal
a lista como feriado nacional e os bancos não abrem.

Os anos aceitos começam em 2003. Anos futuros seguem a lei vigente na versão instalada da gem. Feriados estaduais,
municipais e pontos facultativos não estão incluídos.

### Dias úteis

```ruby
RailsBr::BusinessDays.business_day?(Date.new(2026, 4, 3))    # => false (Sexta-feira Santa)
RailsBr::BusinessDays.roll_forward(Date.new(2026, 11, 28))   # => #<Date 2026-11-30>
RailsBr::BusinessDays.add(Date.new(2026, 4, 2), 1)           # => #<Date 2026-04-06>
RailsBr::BusinessDays.count(Date.new(2026, 11, 30), Date.new(2026, 12, 4))  # => 4

# Calendário bancário e feriados da sua cidade
RailsBr::BusinessDays.add(Date.new(2026, 2, 13), 1, calendar: :banking,
                                                   extra: [Date.new(2026, 2, 18)])
# => #<Date 2026-02-19>
```

| Calendário | Não são dias úteis |
|---|---|
| `:national` (padrão) | Sábados, domingos e [feriados nacionais](#feriados-nacionais) |
| `:banking` | Os mesmos, mais segunda e terça de Carnaval e Corpus Christi |

- `roll_forward` devolve a própria data ou o próximo dia útil, como em um vencimento.
- `add` não conta a data de partida e aceita números negativos. `count` exclui a primeira data e inclui a segunda.
- `extra:` recebe outras datas não úteis, como feriados estaduais e municipais.
- No `:banking`, a Quarta-feira de Cinzas e o último dia útil do ano contam como dias úteis. A resolução apenas
  restringe o atendimento nesses dias, e boletos podem ter regras próprias.

### Boleto

```ruby
boleto = RailsBr::Boleto.new("03399.02827 03356.661243 57800.201014 8 20460000027371")
boleto.valid?       # => true (confere todos os dígitos verificadores)
boleto.type         # => :bank
boleto.bank_code    # => "033"
boleto.amount       # => BigDecimal("273.71")
boleto.barcode      # => "03398204600000273719028203356661245780020101"
boleto.free_field   # => "9028203356661245780020101"

boleto.due_date(reference: Date.new(2003, 5, 1))   # => #<Date 2003-05-15>
boleto.due_date(reference: Date.new(2026, 12, 1))  # => #<Date 2028-01-04>

RailsBr::Boleto.new(boleto.barcode).digitable_line
# => "03399.02827 03356.661243 57800.201014 8 20460000027371"

RailsBr::Boleto.new("123").error  # => "o boleto deve ter 44, 47 ou 48 dígitos"
```

Aceita o código de barras (44 dígitos) ou a linha digitável (47 na cobrança, 48 na arrecadação), com espaços, pontos
e hífens. Os dois formatos do mesmo boleto são iguais (`==`).

| Dado | Cobrança (`:bank`) | Arrecadação (`:collection`) |
|---|---|---|
| `amount` | Valor em reais, ou `nil` se for zero ou em outra moeda | Valor em reais, ou `nil` se for zero ou um valor de referência |
| `bank_code`, `currency_code` | Sim | `nil` |
| `due_date` | Pelo fator de vencimento | `nil` |
| `segment`, `company_id` | `nil` | Sim |
| `free_field` | 25 dígitos do banco | 25 ou 21 dígitos da empresa |

Os segmentos da arrecadação são `:city_hall`, `:sanitation`, `:energy_and_gas`, `:telecom`, `:government`,
`:cnpj_identified` (empresas identificadas pelo CNPJ), `:traffic_fines` e `:bank_use`.

**Sobre o vencimento:** o código guarda um "fator" de 4 dígitos, que chegou a 9999 e voltou a 1000 em 22/02/2025.
Como o mesmo fator indica uma data a cada 9000 dias, `due_date` escolhe a **mais próxima** de `reference:` (por
padrão, `Date.today`; no Rails, prefira `Date.current`). Essa escolha é uma regra da gem. O vencimento não é ajustado
para dias úteis; se precisar, use `RailsBr::BusinessDays.roll_forward(data, calendar: :banking)`.

Um boleto válido só está **bem formado**: a gem não consulta bancos, não confirma que a cobrança existe nem protege
contra boletos adulterados com dígitos recalculados. Ela também não gera boletos nem interpreta o campo livre, que
muda de banco para banco.

## Erros

Todos os erros herdam de `RailsBr::Error`. Os métodos `valid?` nunca levantam exceção, nem com texto em
codificação inválida (que é tratado como valor inválido), e os `parse` de moeda e data devolvem `nil`. Os `parse!`,
o `BRCode.static`, o `Boleto#due_date` (com uma referência que não é `Date`), os `format` de moeda e data e os métodos do `InWords`, do `Holidays` e do `BusinessDays` levantam
`RailsBr::InvalidValueError` com a descrição do problema. Falhas na consulta ao ViaCEP levantam
`RailsBr::ViaCEP::Error`.

Os validadores da gem registram um erro para texto com bytes inválidos. Já o `presence: true` do próprio Rails
levanta `ArgumentError` com esse tipo de texto.

## Compatibilidade

Núcleo testado em Ruby 2.7, 3.0, 3.1, 3.2, 3.3 e 3.4. Com Rails, o CI cobre as combinações oficialmente
compatíveis:

| Ruby | Rails |
|---|---|
| 2.7 | 6.0, 6.1, 7.0, 7.1 |
| 3.0 | 6.1, 7.0 |
| 3.1 | 7.0, 7.1, 7.2 |
| 3.2 | 7.1, 7.2, 8.0, 8.1 |
| 3.3 | 7.2, 8.0, 8.1 |
| 3.4 | 7.2, 8.0, 8.1 |

## Fontes oficiais

- Boleto de cobrança: [Carta-Circular BCB 2.926](https://www.bcb.gov.br/pre/normativos/c_circ/2000/pdf/c_circ_2926_v1_O.pdf);
  reinício do fator de vencimento conforme o
  [manual do Santander](https://cms.santander.com.br/sites/WPS/documentos/arq-cobranca-barras-port-jul22/25-05-06_134319_codigo-de+barras-santander-abril-2025-v36-ptbr.pdf) (v36)
- Boleto de arrecadação: [layout da FEBRABAN](https://cmsarquivos.febraban.org.br/Arquivos/documentos/PDF/Layout%20-%20C%C3%B3digo%20de%20Barras%20-%20Vers%C3%A3o%208%20-%2011_05_2026.pdf) (versão 08)
- Correios: [Tudo sobre CEP](https://www.correios.com.br/enviar/precisa-de-ajuda/tudo-sobre-cep)
- ViaCEP: [documentação do serviço](https://viacep.com.br/)
- Legislação federal sobre feriados: [Lei 662/1949](https://www.planalto.gov.br/ccivil_03/leis/l0662.htm),
  [Lei 6.802/1980](https://www.planalto.gov.br/ccivil_03/leis/l6802.htm),
  [Lei 9.093/1995](https://www.planalto.gov.br/ccivil_03/leis/l9093.htm),
  [Lei 10.607/2002](https://www.planalto.gov.br/ccivil_03/leis/2002/l10607.htm) e
  [Lei 14.759/2023](https://www.planalto.gov.br/ccivil_03/_ato2023-2026/2023/lei/l14759.htm)
- Dias úteis no mercado financeiro: [Resolução CMN 4.880/2020](https://www.bcb.gov.br/estabilidadefinanceira/exibenormativo?tipo=Resolu%C3%A7%C3%A3o%20CMN&numero=4880)
  e, antes de março de 2021, Resolução 2.932/2002
- Receita Federal: [perguntas e respostas sobre o CNPJ alfanumérico](https://www.gov.br/receitafederal/pt-br/centrais-de-conteudo/publicacoes/perguntas-e-respostas/cnpj/cnpj-alfanumerico.pdf)
- Banco Central:
  - [Manual de Padrões para Iniciação do Pix](https://www.bcb.gov.br/content/estabilidadefinanceira/pix/Regulamento_Pix/II_ManualdePadroesparaIniciacaodoPix.pdf) (v2.10.0)
  - [Manual do BR Code](https://www.bcb.gov.br/content/estabilidadefinanceira/spb_docs/ManualBRCode.pdf) (v2.0.1, que em relação à v2.0.0 só atualizou o link da especificação EMV)
  - [Manual Operacional do DICT](https://www.bcb.gov.br/content/estabilidadefinanceira/pix/Regulamento_Pix/X_ManualOperacionaldoDICT.pdf) (v8.5)
  - [API do DICT](https://www.bcb.gov.br/content/estabilidadefinanceira/pix/API-DICT.html) (v2.13.0)

As versões indicadas são as consultadas no desenvolvimento. Os links apontam para a publicação vigente, que pode
ser mais nova.

## Roadmap

| Versão | Conteúdo |
|---|---|
| 0.1.0 | CPF, CNPJ (com alfanumérico), chave Pix, BR Code estático e validadores ActiveModel |
| 0.2.0 | Moeda (`BigDecimal`) e data: leitura e formatação, com tipos e validadores ActiveModel |
| 0.3.0 | Formulários no padrão brasileiro e valores com mais de 2 casas decimais (`scale:`) |
| 0.4.0 | Por extenso (números, valores e datas) |
| 0.5.0 | CEP (formato e consulta no ViaCEP), dias úteis e feriados |
| 0.6.0 | Boleto e linha digitável |
| 0.7.0 | Tipos de documento, checagem antes de gravar em lote e receitas de uso |

Fora do escopo por enquanto: outras APIs externas, Pix dinâmico e integração com PSPs.

## Desenvolvimento

```bash
bundle install
bundle exec rspec                       # testes (cobertura mínima: 95% de linhas)
bundle exec rubocop                     # lint (Ruby 3.3 ou superior)
bundle exec yard stats --list-undoc     # documentação deve ficar em 100%
bundle exec appraisal generate          # regenera os gemfiles por versão do Rails
```

Para testar numa versão específica do Rails:

```bash
BUNDLE_GEMFILE=gemfiles/rails_7_1.gemfile bundle install
BUNDLE_GEMFILE=gemfiles/rails_7_1.gemfile bundle exec rspec
```

O código precisa rodar em Ruby 2.7: nada de pattern matching, endless methods ou `Data.define`. O RuboCop
(`TargetRubyVersion: 2.7`) avisa se isso acontecer.

## Testes em aplicações reais

A gem publicada é testada em apps Rails gerados com `rails new`, com PostgreSQL e MySQL, concorrência e carga de
1 milhão de registros. Veja o [relatório](integration/REPORT.md), que inclui os problemas conhecidos, e
[como reproduzir](integration/README.md).

## Contribuindo

Issues e pull requests são bem-vindos. Prefira PRs pequenos e focados, com testes, e mensagens de commit no
padrão [Conventional Commits](https://www.conventionalcommits.org/pt-br/).

## Licença

[MIT](LICENSE.txt). Inspirada na ideia da Brazilian Rails (Marcos Tapajós e colaboradores); o código é escrito do
zero.
