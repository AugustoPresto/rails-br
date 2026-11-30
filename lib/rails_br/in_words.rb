# frozen_string_literal: true

require_relative "error"

module RailsBr
  # Números por extenso em português do Brasil, em minúsculas.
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
    private_constant :UNITS, :TENS, :HUNDREDS, :LARGE_SCALES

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
    private_class_method :groups, :join_groups, :group, :feminine
  end
end
