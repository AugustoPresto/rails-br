# frozen_string_literal: true

RSpec.describe RailsBr::InWords do
  describe ".number" do
    {
      0 => "zero",
      1 => "um",
      14 => "quatorze",
      16 => "dezesseis",
      20 => "vinte",
      21 => "vinte e um",
      99 => "noventa e nove",
      100 => "cem",
      101 => "cento e um",
      200 => "duzentos",
      375 => "trezentos e setenta e cinco",
      1_000 => "mil",
      1_001 => "mil e um",
      1_030 => "mil e trinta",
      1_099 => "mil e noventa e nove",
      1_100 => "mil e cem",
      1_101 => "mil cento e um",
      1_400 => "mil e quatrocentos",
      1_800 => "mil e oitocentos",
      1_892 => "mil oitocentos e noventa e dois",
      2_026 => "dois mil e vinte e seis",
      21_000 => "vinte e um mil",
      100_000 => "cem mil",
      100_100 => "cem mil e cem",
      1_000_000 => "um milhão",
      1_000_001 => "um milhão e um",
      1_001_000 => "um milhão e mil",
      1_000_200 => "um milhão e duzentos",
      1_500_000 => "um milhão e quinhentos mil",
      1_025_000 => "um milhão e vinte e cinco mil",
      1_250_000 => "um milhão duzentos e cinquenta mil",
      2_236_321 => "dois milhões duzentos e trinta e seis mil trezentos e vinte e um",
      1_000_000_000 => "um bilhão",
      2_000_000_000_000 => "dois trilhões",
      1_000_000_000_001 => "um trilhão e um",
      -1 => "menos um",
      -1_200 => "menos mil e duzentos"
    }.each do |value, words|
      it "escreve #{value} como #{words.inspect}" do
        expect(described_class.number(value)).to eq(words)
      end
    end

    it "escreve o maior valor aceito", :aggregate_failures do
      words = described_class.number(999_999_999_999_999)

      expect(words).to start_with("novecentos e noventa e nove trilhões")
      expect(WordsReader.read(words)).to eq(999_999_999_999_999)
    end

    describe "no feminino" do
      {
        1 => "uma",
        2 => "duas",
        22 => "vinte e duas",
        100 => "cem",
        101 => "cento e uma",
        200 => "duzentas",
        1_000 => "mil",
        2_000 => "duas mil",
        200_200 => "duzentas mil e duzentas",
        2_000_000 => "dois milhões",
        2_000_002 => "dois milhões e duas",
        200_000_000 => "duzentos milhões"
      }.each do |value, words|
        it "escreve #{value} como #{words.inspect}" do
          expect(described_class.number(value, gender: :female)).to eq(words)
        end
      end
    end

    {
      "nil" => nil,
      "String" => "1",
      "Float" => 1.0,
      "BigDecimal" => BigDecimal("1"),
      "acima do limite" => 1_000_000_000_000_000,
      "abaixo do limite" => -1_000_000_000_000_000
    }.each do |description, value|
      it "levanta InvalidValueError para #{description}" do
        expect { described_class.number(value) }.to raise_error(RailsBr::InvalidValueError)
      end
    end

    it "levanta InvalidValueError para um gênero desconhecido" do
      expect { described_class.number(1, gender: :f) }.to raise_error(RailsBr::InvalidValueError, /gender/)
    end

    it "escreve de 0 a 999.999 sem repetir, sem sobras de espaço e com o valor correto", :aggregate_failures do
      seen = {}
      wrong = (0..999_999).reject do |value|
        words = described_class.number(value)
        unique = !seen.key?(words)
        seen[words] = true
        unique && words == words.squeeze(" ").strip && WordsReader.read(words) == value
      end

      expect(wrong.first(10)).to eq([])
    end

    it "é lido de volta em valores grandes aleatórios, nos dois gêneros" do
      random = Random.new(2026)
      values = Array.new(5_000) { random.rand(0...1_000_000_000_000_000) }

      wrong = values.reject do |value|
        %i[male female].all? { |gender| WordsReader.read(described_class.number(value, gender: gender)) == value }
      end

      expect(wrong.first(10)).to eq([])
    end

    it "devolve uma String que pode ser alterada sem afetar a próxima" do
      described_class.number(1) << " real"

      expect(described_class.number(1)).to eq("um")
    end
  end

  describe ".currency" do
    {
      "0" => "zero reais",
      "0.01" => "um centavo",
      "0.02" => "dois centavos",
      "0.5" => "cinquenta centavos",
      "1" => "um real",
      "1.01" => "um real e um centavo",
      "1.50" => "um real e cinquenta centavos",
      "2" => "dois reais",
      "101.99" => "cento e um reais e noventa e nove centavos",
      "1000" => "mil reais",
      "1234.56" => "mil duzentos e trinta e quatro reais e cinquenta e seis centavos",
      "1000000" => "um milhão de reais",
      "2000000.10" => "dois milhões de reais e dez centavos",
      "1000001" => "um milhão e um reais",
      "1500000" => "um milhão e quinhentos mil reais",
      "3000000000" => "três bilhões de reais",
      "1002000000" => "um bilhão e dois milhões de reais",
      "-1.50" => "menos um real e cinquenta centavos",
      "-0.05" => "menos cinco centavos",
      "-0" => "zero reais"
    }.each do |value, words|
      it "escreve #{value} como #{words.inspect}" do
        expect(described_class.currency(BigDecimal(value))).to eq(words)
      end
    end

    it "aceita Integer" do
      expect(described_class.currency(2)).to eq("dois reais")
    end

    it "escreve o maior valor aceito", :aggregate_failures do
      words = described_class.currency(BigDecimal("999999999999999.99"))

      expect(words).to start_with("novecentos e noventa e nove trilhões")
      expect(words).to end_with("reais e noventa e nove centavos")
    end

    it "separa corretamente reais e centavos em valores aleatórios" do
      random = Random.new(2026)

      wrong = Array.new(2_000) { random.rand(101..99_999_999_999) }.reject do |total|
        reais, cents = total.divmod(100)
        words = described_class.currency(BigDecimal(total) / 100)
        words.start_with?(described_class.number(reais)) &&
          (cents.zero? || words.include?("e #{described_class.number(cents)} centavo"))
      end

      expect(wrong.first(10)).to eq([])
    end

    {
      "nil" => nil,
      "String" => "1,50",
      "Float" => 1.5,
      "Rational" => Rational(3, 2),
      "3 casas decimais" => BigDecimal("1.005"),
      "NaN" => BigDecimal("NaN"),
      "infinito" => BigDecimal("Infinity"),
      "acima do limite" => BigDecimal("1000000000000000"),
      "abaixo do limite" => -1_000_000_000_000_000
    }.each do |description, value|
      it "levanta InvalidValueError para #{description}" do
        expect { described_class.currency(value) }.to raise_error(RailsBr::InvalidValueError)
      end
    end
  end

  describe ".date" do
    {
      Date.new(2026, 1, 1) => "primeiro de janeiro de dois mil e vinte e seis",
      Date.new(2026, 1, 5) => "cinco de janeiro de dois mil e vinte e seis",
      Date.new(2000, 2, 29) => "vinte e nove de fevereiro de dois mil",
      Date.new(1985, 3, 2) => "dois de março de mil novecentos e oitenta e cinco",
      Date.new(1900, 12, 31) => "trinta e um de dezembro de mil e novecentos",
      Date.new(1, 5, 21) => "vinte e um de maio de um",
      Date.new(9999, 6, 11) => "onze de junho de nove mil novecentos e noventa e nove"
    }.each do |date, words|
      it "escreve #{date.iso8601} como #{words.inspect}" do
        expect(described_class.date(date)).to eq(words)
      end
    end

    it "escreve os doze meses" do
      months = (1..12).map { |month| described_class.date(Date.new(2026, month, 2)).split[2] }

      expect(months).to eq(%w[janeiro fevereiro março abril maio junho julho agosto setembro outubro novembro
                              dezembro])
    end

    it "usa só a data de um DateTime" do
      expect(described_class.date(DateTime.new(2026, 1, 1, 23, 59))).to start_with("primeiro de janeiro")
    end

    {
      "nil" => nil,
      "String" => "01/01/2026",
      "Time" => Time.utc(2026, 1, 1),
      "Integer" => 2026,
      "ano zero" => Date.new(0, 1, 1),
      "ano negativo" => Date.new(-1, 1, 1),
      "ano com 5 dígitos" => Date.new(10_000, 1, 1)
    }.each do |description, value|
      it "levanta InvalidValueError para #{description}" do
        expect { described_class.date(value) }.to raise_error(RailsBr::InvalidValueError)
      end
    end
  end
end
