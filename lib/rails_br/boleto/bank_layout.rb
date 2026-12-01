# frozen_string_literal: true

require "bigdecimal"
require_relative "../error"
require_relative "check_digit"

module RailsBr
  class Boleto
    # Boleto de cobrança, conforme a Carta-Circular BCB 2.926: código de barras
    # com banco (1-3), moeda (4), dígito geral (5), fator de vencimento (6-9),
    # valor (10-19) e campo livre (20-44). A linha digitável reordena esses
    # dados em 5 campos, com um dígito módulo 10 nos 3 primeiros.
    #
    # @api private
    class BankLayout
      BARCODE_LENGTH = 44
      LINE_LENGTH = 47
      # Código da moeda do real.
      REAL = "9"
      # Início e tamanho dos 3 primeiros campos da linha, sem o dígito.
      LINE_FIELDS = [[0, 9], [10, 10], [21, 10]].freeze

      # @param digits [String] o código de barras ou a linha digitável, só com dígitos
      # @return [BankLayout]
      # @raise [InvalidValueError]
      def self.read(digits)
        case digits.length
        when BARCODE_LENGTH then new(digits)
        when LINE_LENGTH then new(barcode_from(digits))
        else raise InvalidValueError, "o boleto deve ter #{BARCODE_LENGTH} ou #{LINE_LENGTH} dígitos"
        end
      end

      def self.barcode_from(line)
        first, second, third = LINE_FIELDS.each_with_index.map do |(start, size), index|
          field(line, start, size, index + 1)
        end

        # banco e moeda, dígito geral, fator e valor, campo livre
        "#{first[0, 4]}#{line[32, 15]}#{first[4, 5]}#{second}#{third}"
      end

      def self.field(line, start, size, number)
        digits = line[start, size]
        return digits if CheckDigit.mod10(digits) == line[start + size]

        raise InvalidValueError, "o dígito verificador do campo #{number} não confere"
      end
      private_class_method :barcode_from, :field

      attr_reader :barcode

      def initialize(barcode)
        expected = CheckDigit.bank("#{barcode[0, 4]}#{barcode[5, 39]}")
        raise InvalidValueError, "o dígito verificador geral não confere" unless barcode[4] == expected

        @barcode = barcode.dup.freeze
        freeze
      end

      def type
        :bank
      end

      def bank_code
        barcode[0, 3]
      end

      def currency_code
        barcode[3]
      end

      def due_factor
        barcode[5, 4]
      end

      def amount
        cents = barcode[9, 10].to_i
        return if cents.zero? || currency_code != REAL

        BigDecimal(cents) / 100
      end

      def free_field
        barcode[19, 25]
      end

      def digitable_line
        parts = [barcode[0, 4] + barcode[19, 5], barcode[24, 10], barcode[34, 10]].map { |part| printed_field(part) }

        "#{parts.join(' ')} #{barcode[4]} #{barcode[5, 14]}"
      end

      private

      # Os 3 primeiros campos levam o dígito e um ponto depois do 5º algarismo.
      def printed_field(part)
        digits = "#{part}#{CheckDigit.mod10(part)}"

        "#{digits[0, 5]}.#{digits[5..]}"
      end
    end
  end
end
