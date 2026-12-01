# frozen_string_literal: true

require "active_model"
require_relative "../../rails_br"

module RailsBr
  module Types
    # Base dos tipos de documento ({BrCpf}, {BrCnpj} e {BrCep}), sobre colunas de
    # texto. Um documento válido é guardado **sem máscara**, inclusive no que vai
    # para consultas, `insert_all` e `update_all`. Texto inválido fica como foi
    # digitado, para o validador acusar o erro.
    #
    # O valor lido do banco não é alterado: dados antigos com máscara continuam
    # assim até serem reatribuídos, e não são encontrados por consultas.
    #
    # @abstract
    class BrDocument < ActiveModel::Type::String
      # @return [Class] o value object que valida e formata o documento
      def document_class
        raise NotImplementedError
      end

      # Texto de um campo de formulário: o documento válido aparece com máscara.
      #
      # @param value [Object, nil]
      # @return [Object] como `"111.444.777-35"`
      def format_input(value)
        return value if value.nil?

        document_class.new(value).formatted || value
      end

      # Converte o valor lido do banco de dados, sem normalizar.
      #
      # @param value [Object, nil]
      # @return [String, nil]
      def deserialize(value)
        # Uma cópia, para o Rails perceber alterações feitas no próprio texto.
        value&.to_s&.dup
      end

      # Converte o valor a gravar ou a usar em consultas.
      #
      # @param value [Object, nil]
      # @return [String, nil]
      def serialize(value)
        cast(value)
      end

      # @api private
      # @return [Boolean] se um valor preenchido não é um documento válido
      def unreadable?(value)
        !document_class.valid?(value)
      end

      private

      def cast_value(value)
        text = value.to_s
        document = document_class.new(text)

        document.valid? ? document.value.dup : text.dup
      end
    end
  end
end
