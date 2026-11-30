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
end
