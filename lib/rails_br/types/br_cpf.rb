# frozen_string_literal: true

require_relative "br_document"

module RailsBr
  module Types
    # Tipo de atributo para CPF: guarda sem máscara (veja {BrDocument}).
    #
    # @example
    #   attribute :cpf, :br_cpf
    #   # "111.444.777-35" é guardado como "11144477735"
    class BrCpf < BrDocument
      # @return [Class] {RailsBr::CPF}
      def document_class
        RailsBr::CPF
      end
    end
  end
end
