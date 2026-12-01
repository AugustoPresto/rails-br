# frozen_string_literal: true

# Comportamento comum a toda a API, por isso sem uma classe única no describe.
RSpec.describe "texto com codificação inválida" do # rubocop:disable RSpec/DescribeClass
  def static(overrides)
    fields = { key: PixPayloads::EVP_KEY, name: "Fulano", city: "Brasilia" }.merge(overrides)
    RailsBr::Pix::BRCode.static(**fields)
  end

  UnreadableText.samples.each do |description, text|
    describe description do
      [RailsBr::CPF, RailsBr::CNPJ, RailsBr::CEP, RailsBr::Pix::Key, RailsBr::Pix::BRCode].each do |type|
        it "#{type} é inválido, sem levantar exceção" do
          expect(type.valid?(text)).to be(false)
          expect(type.new(text).to_s).to eq("")
        end

        it "#{type}.parse! levanta InvalidValueError" do
          expect { type.parse!(text) }.to raise_error(RailsBr::InvalidValueError)
        end
      end

      it "os value objects continuam utilizáveis" do
        expect(RailsBr::CPF.new(text).formatted).to be_nil
        expect(RailsBr::CNPJ.new(text).alphanumeric?).to be(false)
        expect(RailsBr::Pix::Key.type_of(text)).to be_nil
      end

      it "o boleto é inválido, sem levantar exceção" do
        expect(RailsBr::Boleto.valid?(text)).to be(false)
        expect { RailsBr::Boleto.parse!(text) }.to raise_error(RailsBr::InvalidValueError, /codificação inválida/)
      end

      it "o BR Code explica o motivo" do
        code = RailsBr::Pix::BRCode.new(text)

        expect(code.error).to eq("o payload tem codificação inválida")
        expect(code.static?).to be(false)
        expect(code.key).to be_nil
      end

      %i[key name city amount txid info].each do |field|
        it "BRCode.static levanta InvalidValueError em #{field}" do
          expect { static(field => text) }.to raise_error(RailsBr::InvalidValueError)
        end
      end

      it "TLV.parse levanta InvalidValueError" do
        expect { RailsBr::Pix::TLV.parse(text) }.to raise_error(RailsBr::InvalidValueError, /codificação/)
      end

      it "ViaCEP.lookup levanta InvalidValueError antes de acessar a rede" do
        http = ->(*) { raise "não deveria acessar a rede" }

        expect { RailsBr::ViaCEP.lookup(text, http: http) }.to raise_error(RailsBr::InvalidValueError)
      end
    end
  end

  describe "BRCode.static com texto em outra codificação" do
    it "converte para UTF-8 um nome válido" do
      name = "João".encode(Encoding::ISO_8859_1)

      expect(static(name: name).name).to eq("Joao")
    end

    it "aceita texto binário que só tem ASCII" do
      expect(static(name: "Fulano".b, city: "Brasilia".b, info: "Pedido 1".b).name).to eq("Fulano")
    end

    it "rejeita texto binário com outros bytes" do
      expect { static(name: "Jo\xC3\xA3o".b) }.to raise_error(RailsBr::InvalidValueError, /nome do recebedor/)
    end
  end

  describe "validadores ActiveModel", if: defined?(ActiveModel) do
    def build_model(validation)
      Class.new do
        include ActiveModel::Model

        attr_accessor :field

        validates :field, **validation

        def self.name
          "Person"
        end
      end
    end

    before { require "rails_br/validators" }

    let(:text) { UnreadableText.samples.fetch("bytes inválidos em UTF-8") }

    %i[cpf cnpj cep boleto pix_key br_currency br_date].each do |validator|
      it "#{validator} adiciona um erro em vez de levantar exceção" do
        record = build_model(validator => true).new(field: text)

        expect(record).not_to be_valid
        expect(record.errors[:field].size).to eq(1)
      end

      it "#{validator} também com allow_blank" do
        expect(build_model(validator => true, :allow_blank => true).new(field: text)).not_to be_valid
      end
    end
  end
end
