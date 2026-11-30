# frozen_string_literal: true

RSpec.describe RailsBr::CEP do
  describe ".valid?" do
    ["01001000", "01001-000", "01.001-000", " 01001-000 ", "99999-999", "00000-000"].each do |value|
      it "aceita o formato de #{value.inspect}" do
        expect(described_class.valid?(value)).to be(true)
      end
    end

    [nil, "", "   ", "0100100", "010010000", "01001-00a", "01001_000", "01001/000",
     "０１００１０００", "01001\u2013000", "01001000\n1", 1_001_000].each do |value|
      it "rejeita #{value.inspect}" do
        expect(described_class.valid?(value)).to be(false)
      end
    end

    it "aceita um Integer com 8 dígitos" do
      expect(described_class.valid?(13_010_000)).to be(true)
    end
  end

  describe "#formatted" do
    it "aplica a máscara, preservando o zero à esquerda" do
      expect(described_class.new("01001000").formatted).to eq("01001-000")
    end

    it "devolve nil para um formato inválido" do
      expect(described_class.new("123").formatted).to be_nil
    end
  end

  describe "como value object" do
    it "expõe os dígitos e é imutável" do
      cep = described_class.new("01001-000")

      expect([cep.digits, cep.to_s]).to eq(%w[01001000 01001000])
      expect(cep).to be_frozen
    end

    it "compara pelo valor sem máscara e serve de chave de Hash" do
      expect({ described_class.new("01001-000") => 1 }[described_class.new("01001000")]).to eq(1)
    end

    it "não é igual a um CPF com o mesmo texto" do
      expect(described_class.new("01001000")).not_to eq(RailsBr::CPF.new("01001000"))
    end
  end

  describe ".parse!" do
    it "devolve o CEP válido" do
      expect(described_class.parse!("01001-000").digits).to eq("01001000")
    end

    it "levanta InvalidValueError com a mensagem" do
      expect { described_class.parse!("123") }.to raise_error(RailsBr::InvalidValueError, 'CEP inválido: "123"')
    end
  end
end
