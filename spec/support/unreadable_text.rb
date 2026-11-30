# frozen_string_literal: true

# Textos que expressões regulares não conseguem ler. Aparecem na prática em
# parâmetros de requisição, CSVs em outra codificação e dados legados.
module UnreadableText
  # @return [Hash{String => String}] descrição e texto
  def self.samples
    {
      "bytes inválidos em UTF-8" => "111\xFF444".dup.force_encoding(Encoding::UTF_8),
      "UTF-16" => "11144477735".encode(Encoding::UTF_16LE),
      "codificação sem suporte do Ruby (UTF-7)" => "11144477735".dup.force_encoding(Encoding::UTF_7)
    }
  end
end
