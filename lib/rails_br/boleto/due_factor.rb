# frozen_string_literal: true

require_relative "../calendar_date"

module RailsBr
  class Boleto
    # Fator de vencimento do boleto de cobrança: dias desde 07/10/1997, que
    # voltou a 1000 em 22/02/2025 (manual "Código de Barras - Cobrança" do
    # Santander, v36). O fator 1000 caiu em 03/07/2000 e, 9000 dias depois, em
    # 22/02/2025.
    #
    # A escolha do ciclo pela data de referência é uma regra desta gem.
    #
    # @api private
    module DueFactor
      # Primeiro fator de cada ciclo.
      FIRST = 1000
      # Data do fator {FIRST} no primeiro ciclo.
      FIRST_DATE = Date.new(2000, 7, 3)
      # Duração de um ciclo, em dias (fatores 1000 a 9999).
      CYCLE = 9000

      # @param factor [String] 4 dígitos
      # @param reference [Date]
      # @return [Date, nil] a data mais próxima da referência (no empate, a mais
      #   nova); `nil` para fatores abaixo de 1000, como `"0000"` (sem fator)
      # @raise [InvalidValueError] se a referência não for um `Date`
      def self.to_date(factor, reference: Date.today)
        reference = CalendarDate.coerce(reference)
        number = factor.to_i
        return if number < FIRST

        earliest = FIRST_DATE + (number - FIRST)
        cycles = ((reference - earliest).to_i + (CYCLE / 2)).div(CYCLE)

        earliest + (CYCLE * [cycles, 0].max)
      end
    end
  end
end
