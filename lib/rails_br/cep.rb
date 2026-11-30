# frozen_string_literal: true

require_relative "document"

module RailsBr
  # Value object imutável para o CEP (Código de Endereçamento Postal).
  #
  # Valida apenas o **formato**: 8 dígitos, como definem os Correios. Um CEP em
  # formato válido pode não existir; para consultar o endereço, use {ViaCEP}.
  # Apenas `.`, `-` e espaços são removidos da entrada.
  #
  # @example
  #   cep = RailsBr::CEP.new("01001000")
  #   cep.valid?     # => true
  #   cep.formatted  # => "01001-000"
  #   RailsBr::CEP.valid?("1001-000") # => false
  #
  # @see https://www.correios.com.br/enviar/precisa-de-ajuda/tudo-sobre-cep Correios: Tudo sobre CEP
  class CEP < Document
    # Caracteres de máscara removidos na entrada.
    SEPARATORS = /[.\-\s]/.freeze
    # Formato aceito depois de remover a máscara: exatamente 8 dígitos.
    DIGITS_ONLY = /\A\d{8}\z/.freeze

    # @return [String] os dígitos, sem máscara
    alias digits value

    # Os Correios não publicam faixas inválidas nem dígito verificador, então só
    # o formato é conferido.
    #
    # @return [Boolean]
    def valid?
      digits.match?(DIGITS_ONLY)
    end

    # @return [String, nil] `"01001-000"`, ou `nil` se o formato for inválido
    def formatted
      return unless valid?

      "#{digits[0, 5]}-#{digits[5, 3]}"
    end
  end
end
