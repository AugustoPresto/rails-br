# frozen_string_literal: true

require_relative "br_document"

module RailsBr
  module Types
    # Tipo de atributo para CEP: guarda sem máscara (veja {BrDocument}).
    #
    # @example
    #   attribute :cep, :br_cep
    #   # "01001-000" é guardado como "01001000"
    class BrCep < BrDocument
      # @return [Class] {RailsBr::CEP}
      def document_class
        RailsBr::CEP
      end
    end
  end
end
