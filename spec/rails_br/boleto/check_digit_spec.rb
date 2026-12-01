# frozen_string_literal: true

RSpec.describe RailsBr::Boleto::CheckDigit do
  describe ".mod10" do
    # Exemplo do layout de arrecadação da FEBRABAN (versão 08, seção 7).
    it "confere com o exemplo da FEBRABAN" do
      expect(described_class.mod10("01230067896")).to eq("3")
    end

    # Campos do exemplo do Santander.
    { "033990282" => "7", "0335666124" => "3", "5780020101" => "4" }.each do |field, digit|
      it "calcula #{digit} para o campo #{field}" do
        expect(described_class.mod10(field)).to eq(digit)
      end
    end

    it "devolve 0 quando a soma é múltipla de 10" do
      expect(described_class.mod10("0000000000")).to eq("0")
    end
  end

  describe ".mod11" do
    # Exemplos do layout de arrecadação da FEBRABAN (versão 08, seções 9 e 10).
    it "confere com os exemplos da FEBRABAN" do
      expect(described_class.mod11("01230067896")).to eq("0")
      expect(described_class.mod11("8220000215048200974123220154098290108605940")).to eq("0")
    end

    # Resto 0 ou 1 resulta em 0; resto 10, em 1.
    { "0" => "0", "6" => "0", "5" => "1", "1" => "9" }.each do |digits, digit|
      it "calcula #{digit} para #{digits.inspect}" do
        expect(described_class.mod11(digits)).to eq(digit)
      end
    end
  end

  describe ".mod10 do dígito geral da arrecadação" do
    # Exemplo da seção 8 do mesmo layout.
    it "confere com o exemplo da FEBRABAN" do
      expect(described_class.mod10("8220000215048200974123220154098290108605940")).to eq("1")
    end
  end

  describe ".bank" do
    it "confere com o exemplo do Santander" do
      body = BoletoSamples::SANTANDER_BARCODE.dup.tap { |barcode| barcode.slice!(4) }

      expect(described_class.bank(body)).to eq("8")
    end

    # Carta-Circular 2.926: restos 0, 10 ou 1 resultam no dígito 1.
    { "0" => "1", "6" => "1", "5" => "1", "1" => "9" }.each do |digits, digit|
      it "calcula #{digit} para #{digits.inspect}" do
        expect(described_class.bank(digits)).to eq(digit)
      end
    end
  end
end
