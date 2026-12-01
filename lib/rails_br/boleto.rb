# frozen_string_literal: true

require "date"
require_relative "document"

module RailsBr
  # Value object imutável para o boleto de cobrança. Lê o **código de barras**
  # (44 dígitos) ou a **linha digitável** (47), confere os dígitos
  # verificadores e converte um no outro.
  #
  # A entrada aceita espaços (inclusive o não separável), pontos e hífens.
  # A gem não gera boletos e não interpreta o campo livre, que é definido por
  # cada banco.
  #
  # @example
  #   boleto = RailsBr::Boleto.new("03399.02827 03356.661243 57800.201014 8 20460000027371")
  #   boleto.valid?     # => true
  #   boleto.bank_code  # => "033"
  #   boleto.amount     # => BigDecimal("273.71")
  #   boleto.barcode    # => "03398204600000273719028203356661245780020101"
  class Boleto < Document
    autoload :CheckDigit, "rails_br/boleto/check_digit"
    autoload :BankLayout, "rails_br/boleto/bank_layout"
    autoload :DueFactor, "rails_br/boleto/due_factor"

    # Caracteres de máscara removidos na entrada.
    SEPARATORS = /[.\-[:space:]]/.freeze
    # Entrada aceita depois de remover a máscara.
    DIGITS_ONLY = /\A\d+\z/.freeze

    # Como {.new}, mas levanta {InvalidValueError}, com o motivo, se for inválido.
    #
    # @param value [#to_s, nil]
    # @return [Boleto]
    # @raise [InvalidValueError]
    def self.parse!(value)
      boleto = new(value)
      raise InvalidValueError, "Boleto inválido: #{boleto.error}" unless boleto.valid?

      boleto
    end

    # @return [String, nil] o motivo de o boleto ser inválido, ou `nil` se for válido
    attr_reader :error

    # @return [Boolean]
    def valid?
      error.nil?
    end

    # @return [Symbol, nil] `:bank` (cobrança), ou `nil` se for inválido
    def type
      layout&.type
    end

    # @return [Boolean] se é um boleto de cobrança válido
    def bank?
      type == :bank
    end

    # @return [String, nil] os 44 dígitos do código de barras
    def barcode
      layout&.barcode
    end

    # @return [String, nil] a linha digitável formatada, como impressa no boleto
    def digitable_line
      layout&.digitable_line
    end

    # @return [String, nil] o código de compensação do banco (3 dígitos)
    def bank_code
      layout&.bank_code
    end

    # @return [String, nil] o código da moeda (`"9"` é o real)
    def currency_code
      layout&.currency_code
    end

    # @return [String, nil] os 25 dígitos de uso do banco
    def free_field
      layout&.free_field
    end

    # @return [BigDecimal, nil] o valor em reais; `nil` quando o boleto não traz
    #   valor ou usa outra moeda
    def amount
      layout&.amount
    end

    # O código de barras guarda o vencimento num "fator" de 4 dígitos, que
    # volta a 1000 a cada 9000 dias (a primeira volta foi em 22/02/2025). Como
    # o mesmo fator indica várias datas, é escolhida a **mais próxima** da data
    # de referência.
    #
    # @param reference [Date] por padrão, hoje; no Rails, prefira `Date.current`
    # @return [Date, nil] o vencimento; `nil` se o boleto não tiver fator
    # @raise [InvalidValueError] se a referência não for um `Date`
    def due_date(reference: Date.today)
      DueFactor.to_date(layout.due_factor, reference: reference) if layout
    end

    # @param other [Object]
    # @return [Boolean] se é o mesmo boleto, em qualquer das duas representações
    def ==(other)
      other.is_a?(self.class) && identity == other.identity
    end
    alias eql? ==

    # @return [Integer] consistente com {#==}
    def hash
      [self.class, identity].hash
    end

    protected

    # @return [String] o que identifica o boleto, nas duas representações
    def identity
      barcode || value
    end

    private

    attr_reader :layout

    def prepare
      @layout = read_layout
    rescue InvalidValueError => e
      @error = e.message.freeze
    end

    def read_layout
      raise InvalidValueError, "o boleto tem codificação inválida" unless readable?
      raise InvalidValueError, "o boleto está vazio" if value.empty?
      raise InvalidValueError, "o boleto deve ter apenas dígitos" unless value.match?(DIGITS_ONLY)

      BankLayout.read(value)
    end
  end
end
