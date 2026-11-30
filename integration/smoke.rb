# Uso sem Rails: carrega a gem instalada num Ruby puro e exercita cada módulo.
require "bigdecimal"
require "date"
require "rails-br"

def check(label, condition)
  abort "FALHOU: #{label}" unless condition
end

check "Rails ausente", !defined?(Rails)
check "CPF", RailsBr::CPF.valid?("111.444.777-35") && !RailsBr::CPF.valid?("111.111.111-11")
check "CNPJ", RailsBr::CNPJ.valid?("12.ABC.345/01DE-35")
check "chave Pix", RailsBr::Pix::Key.type_of("+5561912345678") == :phone
code = RailsBr::Pix::BRCode.static(key: "pix@example.com", name: "São João", city: "Goiânia",
                                   amount: BigDecimal("10.5"))
check "BR Code", code.valid? && code.name == "Sao Joao"
check "moeda", RailsBr::Currency.parse(RailsBr::Currency.format(BigDecimal("1234.56"))) == BigDecimal("1234.56")
check "data", RailsBr::DateFormat.parse("31/12/2026") == Date.new(2026, 12, 31)

check "extenso", RailsBr::InWords.currency(BigDecimal("1234.5")) ==
                 "mil duzentos e trinta e quatro reais e cinquenta centavos"
check "CEP", RailsBr::CEP.new("01001000").formatted == "01001-000" && !RailsBr::CEP.valid?("1001-000")
check "feriados", RailsBr::Holidays.holiday?(Date.new(2026, 4, 3)) && RailsBr::Holidays.of(2026).size == 10
check "dias úteis", RailsBr::BusinessDays.add(Date.new(2026, 4, 2), 1) == Date.new(2026, 4, 6)

broken = "111\xFF444".dup.force_encoding(Encoding::UTF_8)
check "codificação inválida", [RailsBr::CPF, RailsBr::CNPJ, RailsBr::CEP, RailsBr::Pix::Key,
                               RailsBr::Pix::BRCode].none? { |type| type.valid?(broken) }

# Única consulta externa da suíte, com um CEP público (Praça da Sé).
address = RailsBr::ViaCEP.lookup("01001-000", timeout: 15)
check "ViaCEP", address && address.uf == "SP" && address.localidade == "São Paulo"

# Primeiro uso simultâneo, em várias threads, de módulos carregados sob demanda.
script = 'require "rails-br"; require "date"; 32.times.map { Thread.new { RailsBr::Pix::BRCode.valid?("x") || ' \
         '(RailsBr::CNPJ.valid?("11222333000181") && RailsBr::CEP.valid?("01001000") && ' \
         'RailsBr::BusinessDays.business_day?(Date.new(2026, 4, 6))) } }.each { |t| abort "thread" unless t.value }'
check "autoload concorrente", 20.times.all? { system(RbConfig.ruby, "-e", script) }

puts "OK ruby #{RUBY_VERSION} rails-br #{RailsBr::VERSION}"
