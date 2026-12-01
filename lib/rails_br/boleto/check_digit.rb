# frozen_string_literal: true

module RailsBr
  class Boleto
    # Dígitos verificadores do boleto.
    #
    # @api private
    module CheckDigit
      # Módulo 10: pesos 2 e 1 alternados, da direita para a esquerda, somando
      # os algarismos de cada produto (FEBRABAN, layout de arrecadação v08,
      # seção 7).
      #
      # @param digits [String]
      # @return [String]
      def self.mod10(digits)
        sum = digits.reverse.each_char.with_index.sum do |char, index|
          (char.to_i * (index.even? ? 2 : 1)).digits.sum
        end

        ((10 - (sum % 10)) % 10).to_s
      end

      # Dígito geral do boleto de cobrança: módulo 11 com pesos de 2 a 9; os
      # restos 0, 10 e 1 resultam no dígito 1 (Carta-Circular BCB 2.926).
      #
      # @param digits [String] as 43 posições do código de barras, sem o dígito
      # @return [String]
      def self.bank(digits)
        digit = 11 - (weighted_sum(digits) % 11)

        (digit > 9 ? 1 : digit).to_s
      end

      # Módulo 11 da arrecadação: pesos de 2 a 9; os restos 0 e 1 resultam em 0,
      # e o resto 10, em 1 (FEBRABAN, layout v08, seções 9 e 10).
      #
      # @param digits [String]
      # @return [String]
      def self.mod11(digits)
        remainder = weighted_sum(digits) % 11
        return "0" if remainder < 2

        (11 - remainder).to_s
      end

      def self.weighted_sum(digits)
        digits.reverse.each_char.with_index.sum { |char, index| char.to_i * (2 + (index % 8)) }
      end
      private_class_method :weighted_sum
    end
  end
end
