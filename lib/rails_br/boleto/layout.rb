# frozen_string_literal: true

require_relative "../error"
require_relative "check_digit"

module RailsBr
  class Boleto
    # Base dos dois layouts de boleto: guarda o código de barras já conferido.
    # Os dados que um layout não tem são `nil`.
    #
    # @api private
    class Layout
      # Tamanho do código de barras, nos dois layouts.
      BARCODE_LENGTH = 44

      attr_reader :barcode

      # @param barcode [String] os 44 dígitos
      # @raise [InvalidValueError]
      def initialize(barcode)
        @barcode = barcode.dup.freeze
        check!
        freeze
      end

      # Confere o dígito de um campo da linha digitável e devolve o campo.
      def self.checked_field(digits, check_digit, expected, number)
        return digits if check_digit == expected

        raise InvalidValueError, "o dígito verificador do campo #{number} não confere"
      end
      private_class_method :checked_field

      def bank_code; end

      def currency_code; end

      def due_factor; end

      def segment; end

      def company_id; end

      private

      def check_general_digit(found, expected)
        raise InvalidValueError, "o dígito verificador geral não confere" unless found == expected
      end

      # Reais em `BigDecimal`; zero significa que o boleto não traz valor.
      def reais(digits)
        cents = digits.to_i

        BigDecimal(cents) / 100 unless cents.zero?
      end
    end
  end
end
