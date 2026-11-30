# frozen_string_literal: true

require_relative "error"
require_relative "text_input"

module RailsBr
  # Base dos documentos brasileiros ({CPF}, {CNPJ}): value objects imutáveis
  # com entrada tolerante a máscara.
  #
  # Texto que não pode ser lido (bytes inválidos ou codificação incompatível com
  # ASCII, como UTF-16) resulta em um documento inválido, com valor vazio.
  #
  # As subclasses definem a constante `SEPARATORS` (caracteres de máscara a
  # remover) e implementam `#valid?`.
  #
  # @abstract
  class Document
    # @param value [#to_s, nil]
    # @return [Boolean]
    def self.valid?(value)
      new(value).valid?
    end

    # Como {.new}, mas levanta {InvalidValueError} se o documento for inválido.
    #
    # @param value [#to_s, nil]
    # @return [Document]
    # @raise [InvalidValueError]
    def self.parse!(value)
      document = new(value)
      raise InvalidValueError, invalid_message(value) unless document.valid?

      document
    end

    # Mensagem do erro levantado por {.parse!}. As subclasses podem sobrescrever.
    #
    # @param value [#to_s, nil]
    # @return [String]
    def self.invalid_message(value)
      "#{name.split('::').last} inválido: #{value.inspect}"
    end

    # @return [String] o valor sem máscara (e, no CNPJ, em maiúsculas); vazio se a
    #   entrada não puder ser lida
    attr_reader :value

    # @param value [#to_s, nil]
    def initialize(value)
      text = value.to_s
      @readable = TextInput.readable?(text)
      @value = (@readable ? normalize(text) : "").freeze
      prepare
      freeze
    end

    # @return [String]
    def to_s
      value
    end

    # @param other [Object]
    # @return [Boolean] se `other` é do mesmo tipo e tem o mesmo valor
    def ==(other)
      other.is_a?(self.class) && value == other.value
    end
    alias eql? ==

    # @return [Integer] consistente com {#==}, para uso como chave de `Hash`
    def hash
      [self.class, value].hash
    end

    private

    # @return [Boolean] se a entrada pôde ser lida como texto
    def readable?
      @readable
    end

    def normalize(string)
      string.gsub(self.class::SEPARATORS, "")
    end

    # Gancho para as subclasses calcularem dados derivados antes de o objeto
    # ser congelado.
    def prepare; end
  end
end
