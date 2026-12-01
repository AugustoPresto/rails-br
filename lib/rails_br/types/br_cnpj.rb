# frozen_string_literal: true

require_relative "br_document"

module RailsBr
  module Types
    # Tipo de atributo para CNPJ: guarda sem máscara (veja {BrDocument}).
    #
    # @example
    #   attribute :cnpj, :br_cnpj
    #   # "12.abc.345/01de-35" é guardado como "12ABC34501DE35"
    class BrCnpj < BrDocument
      # @return [Class] {RailsBr::CNPJ}
      def document_class
        RailsBr::CNPJ
      end
    end
  end
end
