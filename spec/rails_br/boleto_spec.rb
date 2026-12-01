# frozen_string_literal: true

RSpec.describe RailsBr::Boleto do
  let(:barcode) { BoletoSamples::SANTANDER_BARCODE }
  let(:line) { BoletoSamples::SANTANDER_LINE }

  describe "boleto de cobrança do exemplo oficial" do
    subject(:boleto) { described_class.new(line) }

    it "é válido e do tipo :bank" do
      expect(boleto).to be_valid
      expect([boleto.type, boleto.bank?, boleto.error]).to eq([:bank, true, nil])
    end

    it "converte a linha digitável em código de barras" do
      expect(boleto.barcode).to eq(barcode)
    end

    it "converte o código de barras em linha digitável formatada" do
      expect(described_class.new(barcode).digitable_line).to eq(line)
    end

    it "expõe banco, moeda e campo livre" do
      expect([boleto.bank_code, boleto.currency_code]).to eq(%w[033 9])
      expect(boleto.free_field).to eq("9028203356661245780020101")
    end

    it "lê o valor como BigDecimal" do
      expect(boleto.amount).to be_a(BigDecimal).and eq(BigDecimal("273.71"))
    end

    it "calcula o vencimento conforme a referência" do
      expect(boleto.due_date(reference: Date.new(2003, 5, 1))).to eq(Date.new(2003, 5, 15))
      expect(boleto.due_date(reference: Date.new(2026, 12, 1))).to eq(Date.new(2028, 1, 4))
    end
  end

  describe "entrada" do
    [
      "03399028270335666124357800201014820460000027371",
      "  03399.02827 03356.661243 57800.201014 8 20460000027371\n",
      "03399.02827 03356.661243 57800.201014 8 20460000027371",
      "03399.02827-03356.661243-57800.201014-8-20460000027371"
    ].each do |value|
      it "aceita #{value.inspect}" do
        expect(described_class.valid?(value)).to be(true)
      end
    end

    {
      nil => "o boleto está vazio",
      "" => "o boleto está vazio",
      "abc" => "o boleto deve ter apenas dígitos",
      "0339902827O335666124357800201014820460000027371" => "o boleto deve ter apenas dígitos",
      "０３３９９" => "o boleto deve ter apenas dígitos",
      "0339/9028" => "o boleto deve ter apenas dígitos",
      "1" * 43 => "o boleto deve ter 44, 47 ou 48 dígitos",
      "1" * 46 => "o boleto deve ter 44, 47 ou 48 dígitos",
      "1" * 49 => "o boleto deve ter 44, 47 ou 48 dígitos",
      "1" * 48 => "a linha de 48 dígitos é de arrecadação e começa com 8",
      "0" * 44 => "o dígito verificador geral não confere"
    }.each do |value, reason|
      it "rejeita #{value.inspect}: #{reason}" do
        boleto = described_class.new(value)

        expect([boleto.valid?, boleto.error]).to eq([false, reason])
      end
    end

    it "trata texto com codificação inválida como inválido" do
      boleto = described_class.new("033\xFF".dup.force_encoding(Encoding::UTF_8))

      expect([boleto.valid?, boleto.error]).to eq([false, "o boleto tem codificação inválida"])
    end
  end

  describe "dígitos verificadores" do
    { 1 => 9, 2 => 20, 3 => 31 }.each do |field, position|
      it "aponta o campo #{field} quando o dígito dele não confere" do
        broken = line.delete(". ")
        broken[position] = ((broken[position].to_i + 1) % 10).to_s

        expect(described_class.new(broken).error).to eq("o dígito verificador do campo #{field} não confere")
      end
    end

    it "rejeita a troca de qualquer dígito do código de barras" do
      altered = (0...barcode.length).map do |i|
        barcode.dup.tap { |copy| copy[i] = ((copy[i].to_i + 1) % 10).to_s }
      end

      expect(altered.count { |value| described_class.valid?(value) }).to eq(0)
    end

    it "rejeita a troca de qualquer dígito da linha digitável" do
      digits = line.delete(". ")
      altered = (0...digits.length).map do |i|
        digits.dup.tap { |copy| copy[i] = ((copy[i].to_i + 1) % 10).to_s }
      end

      expect(altered.count { |value| described_class.valid?(value) }).to eq(0)
    end
  end

  describe "boletos gerados pelos testes" do
    it "vão e voltam entre código de barras e linha digitável" do
      random = Random.new(2026)

      500.times do
        barcode = BoletoSamples.bank_barcode(
          bank: format("%03d", random.rand(1..756)), factor: format("%04d", random.rand(1000..9999)),
          amount: format("%010d", random.rand(10**10)), free_field: format("%025d", random.rand(10**25))
        )
        from_line = described_class.new(BoletoSamples.bank_line(barcode))

        expect([from_line.barcode, described_class.new(from_line.digitable_line).barcode]).to eq([barcode, barcode])
      end
    end

    it "não tem valor quando ele é zero" do
      boleto = described_class.new(BoletoSamples.bank_barcode(amount: "0" * 10))

      expect([boleto.valid?, boleto.amount]).to eq([true, nil])
    end

    it "lê o maior valor do campo" do
      boleto = described_class.new(BoletoSamples.bank_barcode(amount: "9" * 10))

      expect(boleto.amount).to eq(BigDecimal("99999999.99"))
    end

    it "não informa o valor em outra moeda" do
      boleto = described_class.new(BoletoSamples.bank_barcode(currency: "8"))

      expect([boleto.valid?, boleto.currency_code, boleto.amount]).to eq([true, "8", nil])
    end

    it "não tem vencimento com o fator 0000" do
      boleto = described_class.new(BoletoSamples.bank_barcode(factor: "0000"))

      expect([boleto.valid?, boleto.due_date]).to eq([true, nil])
    end
  end

  describe "inválido" do
    subject(:boleto) { described_class.new("123") }

    it "não devolve dados" do
      readers = %i[type barcode digitable_line bank_code currency_code segment company_id free_field amount due_date]

      expect(readers.map { |reader| boleto.public_send(reader) }).to all(be_nil)
      expect([boleto.bank?, boleto.collection?]).to eq([false, false])
    end

    it "levanta InvalidValueError no parse!, com o motivo" do
      expect { described_class.parse!("123") }
        .to raise_error(RailsBr::InvalidValueError, "Boleto inválido: o boleto deve ter 44, 47 ou 48 dígitos")
    end
  end

  describe "como boleto de cobrança" do
    it "não tem dados de arrecadação" do
      boleto = described_class.new(line)

      expect([boleto.segment, boleto.company_id, boleto.collection?]).to eq([nil, nil, false])
    end
  end

  describe "como value object" do
    it "é igual na linha digitável e no código de barras" do
      expect(described_class.new(line)).to eq(described_class.new(barcode))
      expect([described_class.new(line), described_class.new(barcode)].uniq.size).to eq(1)
    end

    it "diferencia boletos e outros tipos" do
      expect(described_class.new(line)).not_to eq(described_class.new(BoletoSamples.bank_barcode))
      expect(described_class.new("123")).not_to eq(described_class.new("456"))
      expect(described_class.new(line)).not_to eq(barcode)
    end

    it "guarda os dígitos como digitados e é imutável" do
      boleto = described_class.parse!(line)

      expect(boleto.to_s).to eq(line.delete(". "))
      expect(boleto).to be_frozen
    end
  end
end
