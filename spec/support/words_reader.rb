# frozen_string_literal: true

# Leitor independente de números por extenso, usado como oráculo nos testes:
# soma o valor de cada palavra e aplica os multiplicadores.
module WordsReader
  SMALL = %w[
    zero um dois três quatro cinco seis sete oito nove dez onze doze treze quatorze quinze
    dezesseis dezessete dezoito dezenove
  ].each_with_index.to_h
  TENS = %w[vinte trinta quarenta cinquenta sessenta setenta oitenta noventa]
         .each_with_index.to_h { |word, i| [word, (i + 2) * 10] }
  HUNDREDS = %w[cento duzent trezent quatrocent quinhent seiscent setecent oitocent novecent]
             .each_with_index.flat_map do |stem, i|
    words = i.zero? ? [stem, "cem"] : ["#{stem}os", "#{stem}as"]
    words.map { |word| [word, (i + 1) * 100] }
  end.to_h
  VALUES = SMALL.merge(TENS, HUNDREDS, "uma" => 1, "duas" => 2).freeze
  SCALES = {
    "mil" => 10**3, "milhão" => 10**6, "milhões" => 10**6, "bilhão" => 10**9, "bilhões" => 10**9,
    "trilhão" => 10**12, "trilhões" => 10**12
  }.freeze

  def self.read(text)
    total, group = (text.split - ["e"]).reduce([0, 0]) do |(sum, current), word|
      scale = SCALES[word]
      scale ? [sum + ([current, 1].max * scale), 0] : [sum, current + VALUES.fetch(word)]
    end
    total + group
  end
end
