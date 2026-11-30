# frozen_string_literal: true

require_relative "../text_input"

module RailsBr
  # Base dos validadores da gem. Valores em branco são ignorados por cada
  # validador, e texto com codificação inválida vira um erro de validação: o
  # `blank?` do ActiveSupport, chamado pelo ActiveModel, levantaria exceção.
  #
  # @api private
  class AttributeValidator < ActiveModel::EachValidator
    # Não usa o filtro de `allow_nil` e `allow_blank` do ActiveModel, que chama
    # `blank?`; {#validate_each} já ignora os valores em branco.
    #
    # @param record [ActiveModel::Validations] o objeto validado
    # @return [void]
    def validate(record)
      attributes.each do |attribute|
        validate_each(record, attribute, record.read_attribute_for_validation(attribute))
      end
    end

    private

    def blank_value?(value)
      return false if value.is_a?(String) && !value.empty? && !TextInput.readable?(value)

      value.blank?
    end
  end
end
