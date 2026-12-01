# frozen_string_literal: true

module ActiveModel
  module Validations
    # Valida um boleto de cobrança ou de arrecadação, pela linha digitável ou
    # pelo código de barras (veja {RailsBr::Boleto}). A cobrança em si não é
    # consultada. Valores em branco são ignorados; combine com `presence: true`
    # para torná-lo obrigatório.
    #
    # @example
    #   validates :payment_slip, boleto: true
    #   validates :payment_slip, boleto: { type: :bank }
    #   validates :payment_slip, boleto: { type: :collection, message: "inválido" }
    class BoletoValidator < RailsBr::AttributeValidator
      # Valores aceitos na opção `type:`.
      TYPES = %i[bank collection].freeze

      # @return [void]
      # @raise [ArgumentError] se `type:` for desconhecido
      def check_validity!
        return if !options.key?(:type) || TYPES.include?(options[:type])

        raise ArgumentError, "o type: do validador boleto deve ser :bank ou :collection"
      end

      # @param record [ActiveModel::Validations] o objeto validado
      # @param attribute [Symbol] o atributo
      # @param value [Object] o valor do atributo
      # @return [void]
      def validate_each(record, attribute, value)
        return if blank_value?(value)
        return if acceptable?(RailsBr::Boleto.new(value))

        record.errors.add(attribute, :invalid_boleto, **options.except(:type), value: value)
      end

      private

      def acceptable?(boleto)
        boleto.valid? && (!options.key?(:type) || boleto.type == options[:type])
      end
    end
  end
end
