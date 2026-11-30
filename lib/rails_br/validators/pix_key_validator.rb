# frozen_string_literal: true

module ActiveModel
  module Validations
    # Valida uma chave Pix (CPF, CNPJ, telefone, e-mail ou chave aleatória).
    # A validação é estrita: veja {RailsBr::Pix::Key}. Valores em branco são
    # ignorados; combine com `presence: true` para torná-la obrigatória.
    #
    # @example
    #   validates :pix_key, pix_key: true
    class PixKeyValidator < RailsBr::AttributeValidator
      # @param record [ActiveModel::Validations] o objeto validado
      # @param attribute [Symbol] o atributo
      # @param value [Object] o valor do atributo
      # @return [void]
      def validate_each(record, attribute, value)
        return if blank_value?(value)
        return if RailsBr::Pix::Key.valid?(value)

        record.errors.add(attribute, :invalid_pix_key, **options, value: value)
      end
    end
  end
end
