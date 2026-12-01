# frozen_string_literal: true

# Layout de arrecadação da FEBRABAN, versão 08.
RSpec.describe RailsBr::Boleto, "de arrecadação" do # rubocop:disable RSpec/DescribeMethod, RSpec/SpecFilePathFormat
  def build(**fields)
    described_class.new(BoletoSamples.collection_barcode(**fields))
  end

  def changed(digits, position)
    digits.dup.tap { |copy| copy[position] = ((copy[position].to_i + 1) % 10).to_s }
  end

  it "é válido e do tipo :collection" do
    boleto = build

    expect(boleto).to be_valid
    expect([boleto.type, boleto.collection?, boleto.bank?]).to eq([:collection, true, false])
  end

  it "não tem dados de cobrança" do
    boleto = build

    expect([boleto.bank_code, boleto.currency_code, boleto.due_date]).to eq([nil, nil, nil])
  end

  %w[6 7 8 9].each do |identifier|
    it "vai e volta entre código de barras e linha, com o identificador #{identifier}" do
      barcode = BoletoSamples.collection_barcode(identifier: identifier)
      line = BoletoSamples.collection_line(barcode)
      from_line = described_class.new(line)

      expect([from_line.barcode, from_line.digitable_line.delete(" -")]).to eq([barcode, line])
    end
  end

  it "formata a linha em 4 campos com o dígito de cada um" do
    expect(build.digitable_line).to match(/\A\d{11}-\d \d{11}-\d \d{11}-\d \d{11}-\d\z/)
    expect(described_class.new(build.digitable_line)).to eq(build)
  end

  it "vai e volta com dados aleatórios" do
    random = Random.new(2026)

    500.times do
      barcode = BoletoSamples.collection_barcode(
        segment: %w[1 2 3 4 5 6 7 9].sample(random: random), identifier: %w[6 7 8 9].sample(random: random),
        amount: format("%011d", random.rand(10**11)), rest: format("%029d", random.rand(10**29))
      )

      expect(described_class.new(BoletoSamples.collection_line(barcode)).barcode).to eq(barcode)
    end
  end

  describe "valor" do
    %w[6 8].each do |identifier|
      it "é lido em reais com o identificador #{identifier}" do
        amount = build(identifier: identifier, amount: "12345678901").amount

        expect(amount).to be_a(BigDecimal).and eq(BigDecimal("123456789.01"))
      end
    end

    %w[7 9].each do |identifier|
      it "não é informado em reais com o identificador #{identifier}, de referência" do
        expect(build(identifier: identifier).amount).to be_nil
      end
    end

    it "não é informado quando é zero" do
      expect(build(amount: "0" * 11).amount).to be_nil
    end
  end

  describe "segmento e empresa" do
    {
      "1" => :city_hall, "2" => :sanitation, "3" => :energy_and_gas, "4" => :telecom,
      "5" => :government, "7" => :traffic_fines, "9" => :bank_use
    }.each do |code, segment|
      it "o segmento #{code} é #{segment}, com 4 dígitos de empresa" do
        boleto = build(segment: code, rest: "0123#{'4' * 25}")

        expect([boleto.segment, boleto.company_id, boleto.free_field]).to eq([segment, "0123", "4" * 25])
      end
    end

    it "no segmento 6, a empresa são os 8 primeiros dígitos do CNPJ" do
      boleto = build(segment: "6", rest: "11222333#{'4' * 21}")

      expect([boleto.segment, boleto.company_id, boleto.free_field])
        .to eq([:cnpj_identified, "11222333", "4" * 21])
    end

    %w[0 8].each do |code|
      it "rejeita o segmento #{code}, que o layout não define" do
        expect(build(segment: code).error).to eq("o segmento da arrecadação é desconhecido")
      end
    end
  end

  describe "inválido" do
    let(:barcode) { BoletoSamples.collection_barcode }
    let(:line) { BoletoSamples.collection_line(barcode) }

    %w[0 1 2 3 4 5].each do |identifier|
      it "rejeita o identificador de valor #{identifier}" do
        value = "83#{identifier}#{'1' * 41}"

        expect(described_class.new(value).error).to eq("o identificador de valor da arrecadação é desconhecido")
      end
    end

    it "aponta o dígito geral" do
      expect(described_class.new(changed(barcode, 3)).error).to eq("o dígito verificador geral não confere")
    end

    { 1 => 11, 2 => 23, 3 => 35, 4 => 47 }.each do |field, position|
      it "aponta o campo #{field} quando o dígito dele não confere" do
        error = described_class.new(changed(line, position)).error

        expect(error).to eq("o dígito verificador do campo #{field} não confere")
      end
    end

    # No módulo 11, restos 0 e 1 dão o mesmo dígito; por isso, só o módulo 10
    # garante que qualquer troca de um algarismo seja percebida.
    it "rejeita a troca de qualquer dígito, no módulo 10" do
      altered = (0...line.length).map { |i| changed(line, i) } + (1...barcode.length).map { |i| changed(barcode, i) }

      expect(altered.count { |value| described_class.valid?(value) }).to eq(0)
    end
  end
end
