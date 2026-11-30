# frozen_string_literal: true

require "bigdecimal"
require "date"
require_relative "date_format"
require_relative "error"

module RailsBr
  # Números, valores em reais e datas por extenso em português do Brasil, em minúsculas.
  #
  # A conjunção "e" liga centenas, dezenas e unidades. Entre os grupos de três
  # algarismos ela só aparece antes do último grupo, quando ele é menor que 100
  # ou uma centena exata: "mil e oitocentos", mas "mil oitocentos e noventa e
  # dois" (Cunha e Cintra, <em>Nova Gramática do Português Contemporâneo</em>).
  # Não há vírgulas, e 1000 é "mil".
  #
  # @example
  #   RailsBr::InWords.number(1_200)                 # => "mil e duzentos"
  #   RailsBr::InWords.number(2, gender: :female)    # => "duas"
  #   RailsBr::InWords.currency(BigDecimal("1.5"))   # => "um real e cinquenta centavos"
  #   RailsBr::InWords.date(Date.new(2026, 1, 1))
  #   # => "primeiro de janeiro de dois mil e vinte e seis"
  module InWords
    # Primeiro valor que não é escrito: mil trilhões.
    LIMIT = 10**15
    # Gêneros aceitos em {.number}.
    GENDERS = %i[male female].freeze

    # @api private
    UNITS = %w[
      zero um dois três quatro cinco seis sete oito nove dez onze doze treze quatorze quinze
      dezesseis dezessete dezoito dezenove
    ].freeze
    # @api private
    TENS = ([nil, nil] + %w[vinte trinta quarenta cinquenta sessenta setenta oitenta noventa]).freeze
    # @api private
    HUNDREDS = (
      [nil] + %w[cento duzentos trezentos quatrocentos quinhentos seiscentos setecentos oitocentos novecentos]
    ).freeze
    # Nomes dos grupos acima de mil, do maior para o menor.
    # @api private
    LARGE_SCALES = {
      10**12 => %w[trilhão trilhões], 10**9 => %w[bilhão bilhões], 10**6 => %w[milhão milhões]
    }.freeze
    # @api private
    MONTHS = %w[
      janeiro fevereiro março abril maio junho julho agosto setembro outubro novembro dezembro
    ].freeze
    private_constant :UNITS, :TENS, :HUNDREDS, :LARGE_SCALES, :MONTHS

    # Escreve um número inteiro por extenso.
    #
    # @param value [Integer] entre `-999_999_999_999_999` e `999_999_999_999_999`
    # @param gender [Symbol] `:male` ou `:female`, o gênero do que é contado
    #   ("duas mil laranjas"). Milhão, bilhão e trilhão são sempre masculinos
    # @return [String] como `"menos mil e duzentos"`
    # @raise [InvalidValueError] para outros tipos (inclusive `Float` e `nil`),
    #   valores fora do limite ou gênero desconhecido
    def self.number(value, gender: :male)
      unless value.is_a?(Integer) && value.abs < LIMIT
        raise InvalidValueError, "o valor deve ser um Integer menor que mil trilhões: #{value.inspect}"
      end
      raise InvalidValueError, "gender deve ser :male ou :female: #{gender.inspect}" unless GENDERS.include?(gender)

      return UNITS.first.dup if value.zero?

      words = join_groups(groups(value.abs, gender == :female))
      value.negative? ? "menos #{words}" : words
    end

    # Escreve um valor em reais por extenso. Não arredonda: arredonde antes,
    # escolhendo a regra adequada ao seu caso.
    #
    # Valores redondos a partir de um milhão levam "de" ("um milhão de reais").
    #
    # @param value [BigDecimal, Integer] com no máximo 2 casas decimais e menor,
    #   em módulo, que mil trilhões
    # @return [String] como `"um real e cinquenta centavos"`
    # @raise [InvalidValueError] para `Float` e outros tipos, valores não
    #   finitos, fora do limite ou com mais de 2 casas decimais
    def self.currency(value)
      reais, cents = reais_and_cents(value)
      parts = []
      parts << reais_words(reais) if reais.positive? || cents.zero?
      parts << "#{number(cents)} #{cents == 1 ? 'centavo' : 'centavos'}" if cents.positive?
      words = parts.join(" e ")

      value.negative? && !value.zero? ? "menos #{words}" : words
    end

    # Escreve uma data por extenso. O dia 1 é "primeiro".
    #
    # @param value [Date] um `Date` (ou `DateTime`, do qual só a data é usada),
    #   com ano entre 1 e 9999. `Time` não é aceito: converta com `to_date`,
    #   escolhendo o fuso antes
    # @return [String] como `"cinco de janeiro de dois mil e vinte e seis"`
    # @raise [InvalidValueError] para outros tipos ou anos fora do intervalo
    def self.date(value)
      unless value.is_a?(Date) && DateFormat::YEARS.cover?(value.year)
        raise InvalidValueError, "o valor deve ser um Date com ano entre 1 e 9999: #{value.inspect}"
      end

      day = value.day == 1 ? "primeiro" : number(value.day)
      "#{day} de #{MONTHS[value.month - 1]} de #{number(value.year)}"
    end

    # Valida o valor e devolve `[reais, centavos]` do seu módulo.
    def self.reais_and_cents(value)
      amount = BigDecimal(value.to_s) if value.is_a?(BigDecimal) || value.is_a?(Integer)
      unless amount&.finite? && amount.abs < LIMIT && amount.round(2) == amount
        raise InvalidValueError,
              "o valor deve ser BigDecimal ou Integer, com até 2 casas e menor que mil trilhões: #{value.inspect}"
      end

      (amount.abs * 100).to_i.divmod(100)
    end

    def self.reais_words(reais)
      of = reais >= 10**6 && (reais % (10**6)).zero? ? "de " : ""

      "#{number(reais)} #{of}#{reais == 1 ? 'real' : 'reais'}"
    end

    # Pares `[valor do grupo, texto]` dos grupos diferentes de zero.
    def self.groups(value, female)
      large = LARGE_SCALES.map do |size, (singular, plural)|
        count = value / size % 1000
        [count, "#{group(count, false)} #{count == 1 ? singular : plural}"]
      end
      thousands = value / 1000 % 1000
      thousands_words = thousands == 1 ? "mil" : "#{group(thousands, female)} mil"
      units = value % 1000

      [*large, [thousands, thousands_words], [units, group(units, female)]].reject { |count, _| count.zero? }
    end

    def self.join_groups(groups)
      *head, (count, last) = groups
      return last.dup if head.empty?

      separator = count < 100 || (count % 100).zero? ? " e " : " "
      "#{head.map { |_, words| words }.join(' ')}#{separator}#{last}"
    end

    # Escreve de 1 a 999.
    def self.group(count, female)
      return "cem" if count == 100

      hundreds, rest = count.divmod(100)
      tens, unit = rest < 20 ? [0, rest] : rest.divmod(10)
      words = [HUNDREDS[hundreds], TENS[tens], (UNITS[unit] unless unit.zero?)].compact

      words.map { |word| female ? feminine(word) : word }.join(" e ")
    end

    def self.feminine(word)
      case word
      when "um" then "uma"
      when "dois" then "duas"
      else word.sub(/entos\z/, "entas")
      end
    end
    private_class_method :reais_and_cents, :reais_words, :groups, :join_groups, :group, :feminine
  end
end
