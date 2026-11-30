# frozen_string_literal: true

begin
  require "active_model"
  require "rails_br/validators"
rescue LoadError
  nil
end

# Roda apenas onde o ActiveModel está presente (gemfiles do Appraisal).
RSpec.describe "ActiveModel::Validations::CepValidator", if: defined?(ActiveModel) do
  # Constrói um model com `validates :cep, **validation`. O nome é necessário
  # para o ActiveModel gerar as mensagens de erro.
  def build_model(validation = { cep: true })
    Class.new do
      include ActiveModel::Model

      attr_accessor :cep, :check

      validates :cep, **validation

      def self.name
        "Address"
      end
    end
  end

  def errors_for(value, model = build_model)
    record = model.new(cep: value)
    record.valid?
    record.errors[:cep]
  end

  it "aceita um CEP em formato válido, com ou sem máscara" do
    expect(errors_for("01001-000")).to be_empty
    expect(errors_for("01001000")).to be_empty
  end

  it "ignora valores em branco (use presence: true para exigir)" do
    expect(errors_for(nil)).to be_empty
    expect(errors_for("")).to be_empty
  end

  it "rejeita um formato inválido com a mensagem em inglês por padrão" do
    expect(errors_for("0100-000")).to eq(["is not a valid ZIP code (CEP)"])
  end

  it "usa a mensagem em português no locale pt-BR" do
    I18n.with_locale(:"pt-BR") do
      expect(errors_for("abc")).to eq(["não é um CEP válido"])
    end
  end

  it "aceita uma mensagem customizada" do
    model = build_model(cep: { message: "ruim" })

    expect(errors_for("123", model)).to eq(["ruim"])
  end

  it "respeita opções padrão como if:" do
    model = build_model(cep: true, if: :check)

    expect(model.new(cep: "123", check: false)).to be_valid
    expect(model.new(cep: "123", check: true)).not_to be_valid
  end
end
