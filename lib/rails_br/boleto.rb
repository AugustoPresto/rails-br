# frozen_string_literal: true

require "date"
require_relative "document"

module RailsBr
  # Value object imutável para o boleto, de **cobrança** ou de **arrecadação**
  # (contas de consumo e tributos). Lê o **código de barras** (44 dígitos) ou a
  # **linha digitável** (47 na cobrança, 48 na arrecadação), confere os dígitos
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
  #   boleto.type       # => :bank (ou :collection)
  class Boleto < Document
    autoload :CheckDigit, "rails_br/boleto/check_digit"
    autoload :Layout, "rails_br/boleto/layout"
    autoload :BankLayout, "rails_br/boleto/bank_layout"
    autoload :CollectionLayout, "rails_br/boleto/collection_layout"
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

    # @return [Symbol, nil] `:bank` (cobrança) ou `:collection` (arrecadação);
    #   `nil` se for inválido
    def type
      layout&.type
    end

    # @return [Boolean] se é um boleto de cobrança válido
    def bank?
      type == :bank
    end

    # @return [Boolean] se é um boleto de arrecadação válido
    def collection?
      type == :collection
    end

    # @return [String, nil] os 44 dígitos do código de barras
    def barcode
      layout&.barcode
    end

    # @return [String, nil] a linha digitável formatada, como impressa no boleto
    def digitable_line
      layout&.digitable_line
    end

    # @return [String, nil] o código de compensação do banco (3 dígitos), na cobrança
    def bank_code
      layout&.bank_code
    end

    # @return [String, nil] o código da moeda (`"9"` é o real), na cobrança
    def currency_code
      layout&.currency_code
    end

    # @return [Symbol, nil] o segmento da arrecadação: `:city_hall`,
    #   `:sanitation`, `:energy_and_gas`, `:telecom`, `:government`,
    #   `:cnpj_identified` (empresas identificadas pelo CNPJ), `:traffic_fines`
    #   ou `:bank_use`
    def segment
      layout&.segment
    end

    # @return [String, nil] na arrecadação, a empresa ou o órgão: código de 4
    #   dígitos ou, no segmento `:cnpj_identified`, os 8 primeiros do CNPJ
    def company_id
      layout&.company_id
    end

    # @return [String, nil] os dígitos de uso do banco (cobrança, 25) ou da
    #   empresa (arrecadação, 25 ou 21)
    def free_field
      layout&.free_field
    end

    # @return [BigDecimal, nil] o valor em reais; `nil` quando o boleto não traz
    #   valor, usa outra moeda ou, na arrecadação, um valor de referência
    def amount
      layout&.amount
    end

    # Só a cobrança tem o vencimento num campo definido.
    #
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

      layout_class.read(value)
    end

    def layout_class
      case value.length
      when Layout::BARCODE_LENGTH
        value.start_with?(CollectionLayout::PRODUCT) ? CollectionLayout : BankLayout
      when BankLayout::LINE_LENGTH then BankLayout
      when CollectionLayout::LINE_LENGTH then CollectionLayout
      else raise InvalidValueError, "o boleto deve ter 44, 47 ou 48 dígitos"
      end
    end
  end
end
