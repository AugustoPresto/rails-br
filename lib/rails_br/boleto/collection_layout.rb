# frozen_string_literal: true

require "bigdecimal"
require_relative "layout"

module RailsBr
  class Boleto
    # Boleto de arrecadação (contas de consumo e tributos), conforme o layout da
    # FEBRABAN, versão 08: produto "8" (1), segmento (2), identificador de valor
    # (3), dígito geral (4), valor (5-15) e empresa e campo livre (16-44). A
    # linha digitável são 4 campos de 11 posições, cada um com seu dígito.
    #
    # @api private
    class CollectionLayout < Layout
      LINE_LENGTH = 48
      # Primeiro dígito, que identifica a arrecadação.
      PRODUCT = "8"
      FIELD_LENGTH = 11
      SEGMENTS = {
        "1" => :city_hall, "2" => :sanitation, "3" => :energy_and_gas, "4" => :telecom, "5" => :government,
        "6" => :cnpj_identified, "7" => :traffic_fines, "9" => :bank_use
      }.freeze
      # Identificador de valor => cálculo dos dígitos verificadores.
      CHECK_DIGITS = { "6" => :mod10, "7" => :mod10, "8" => :mod11, "9" => :mod11 }.freeze
      # Identificadores em que o valor é cobrado em reais; nos demais, é uma
      # quantidade de moeda ou um valor a reajustar.
      IN_REAIS = %w[6 8].freeze

      # @param digits [String] o código de barras ou a linha digitável, só com dígitos
      # @return [CollectionLayout]
      # @raise [InvalidValueError]
      def self.read(digits)
        new(digits.length == LINE_LENGTH ? barcode_from(digits) : digits)
      end

      # @return [String] o dígito de `digits`, no módulo indicado pelo identificador
      # @raise [InvalidValueError] se o identificador for desconhecido
      def self.check_digit(identifier, digits)
        method = CHECK_DIGITS.fetch(identifier) do
          raise InvalidValueError, "o identificador de valor da arrecadação é desconhecido"
        end

        CheckDigit.public_send(method, digits)
      end

      def self.barcode_from(line)
        raise InvalidValueError, "a linha de 48 dígitos é de arrecadação e começa com 8" unless line[0] == PRODUCT

        line.scan(/\d{12}/).each_with_index.map do |part, index|
          field = part[0, FIELD_LENGTH]
          checked_field(field, part[FIELD_LENGTH], check_digit(line[2], field), index + 1)
        end.join
      end
      private_class_method :barcode_from

      def type
        :collection
      end

      def segment
        SEGMENTS[barcode[1]]
      end

      def amount
        reais(barcode[4, 11]) if IN_REAIS.include?(barcode[2])
      end

      # Código de 4 dígitos da FEBRABAN ou, no segmento 6, os 8 primeiros do CNPJ.
      def company_id
        barcode[15, company_length]
      end

      def free_field
        barcode[(15 + company_length)..]
      end

      def digitable_line
        barcode.scan(/\d{11}/).map { |field| "#{field}-#{self.class.check_digit(barcode[2], field)}" }.join(" ")
      end

      private

      def check!
        expected = self.class.check_digit(barcode[2], "#{barcode[0, 3]}#{barcode[4, 40]}")
        check_general_digit(barcode[3], expected)
        raise InvalidValueError, "o segmento da arrecadação é desconhecido" unless segment
      end

      def company_length
        segment == :cnpj_identified ? 8 : 4
      end
    end
  end
end
