# frozen_string_literal: true

# Extensões do ActiveModel fornecidas pela gem rails-br.
module ActiveModel
  # Validadores: `cpf`, `cnpj`, `cep`, `boleto` e `pix_key`.
  module Validations
    # Valida o formato de um CEP, sem consultar se ele existe. Valores em branco
    # são ignorados; combine com `presence: true` para torná-lo obrigatório.
    #
    # @example
    #   validates :zip_code, cep: true
    #   validates :zip_code, cep: { message: "inválido" }
    class CepValidator < RailsBr::AttributeValidator
      # @param record [ActiveModel::Validations] o objeto validado
      # @param attribute [Symbol] o atributo
      # @param value [Object] o valor do atributo
      # @return [void]
      def validate_each(record, attribute, value)
        return if blank_value?(value)
        return if RailsBr::CEP.valid?(value)

        record.errors.add(attribute, :invalid_cep, **options, value: value)
      end
    end
  end
end
