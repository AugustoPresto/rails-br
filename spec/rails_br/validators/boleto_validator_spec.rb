# frozen_string_literal: true

begin
  require "active_model"
  require "rails_br/validators"
rescue LoadError
  nil
end

# Roda apenas onde o ActiveModel está presente (gemfiles do Appraisal).
RSpec.describe "ActiveModel::Validations::BoletoValidator", if: defined?(ActiveModel) do
  # Constrói um model com `validates :boleto, **validation`. O nome é necessário
  # para o ActiveModel gerar as mensagens de erro.
  def build_model(validation = { boleto: true })
    Class.new do
      include ActiveModel::Model

      attr_accessor :boleto, :check

      validates :boleto, **validation

      def self.name
        "Payment"
      end
    end
  end

  def errors_for(value, model = build_model)
    record = model.new(boleto: value)
    record.valid?
    record.errors[:boleto]
  end

  let(:bank) { BoletoSamples::SANTANDER_LINE }
  let(:collection) { BoletoSamples.collection_barcode }

  it "aceita os dois tipos, na linha digitável ou no código de barras" do
    values = [bank, BoletoSamples::SANTANDER_BARCODE, collection, BoletoSamples.collection_line(collection)]

    expect(values.flat_map { |value| errors_for(value) }).to be_empty
  end

  it "ignora valores em branco (use presence: true para exigir)" do
    expect(errors_for(nil) + errors_for("")).to be_empty
  end

  it "rejeita um boleto inválido com a mensagem em inglês por padrão" do
    expect(errors_for("123")).to eq(["is not a valid boleto"])
  end

  it "usa a mensagem em português no locale pt-BR" do
    I18n.with_locale(:"pt-BR") do
      expect(errors_for("123")).to eq(["não é um boleto válido"])
    end
  end

  it "aceita uma mensagem customizada" do
    expect(errors_for("123", build_model(boleto: { message: "ruim" }))).to eq(["ruim"])
  end

  it "aceita só cobrança com type: :bank" do
    model = build_model(boleto: { type: :bank })

    expect(errors_for(bank, model)).to be_empty
    expect(errors_for(collection, model)).to eq(["is not a valid boleto"])
  end

  it "aceita só arrecadação com type: :collection" do
    model = build_model(boleto: { type: :collection })

    expect(errors_for(collection, model)).to be_empty
    expect(errors_for(bank, model)).to eq(["is not a valid boleto"])
  end

  it "recusa um type: desconhecido já na definição do model" do
    expect { build_model(boleto: { type: :cobranca }) }
      .to raise_error(ArgumentError, "o type: do validador boleto deve ser :bank ou :collection")
  end

  it "não confunde type: com o tipo do erro" do
    record = build_model(boleto: { type: :bank }).new(boleto: "123")
    record.valid?

    expect(record.errors.added?(:boleto, :invalid_boleto, value: "123")).to be(true)
  end

  it "respeita opções padrão como if:" do
    model = build_model(boleto: true, if: :check)

    expect(model.new(boleto: "123", check: false)).to be_valid
    expect(model.new(boleto: "123", check: true)).not_to be_valid
  end
end
