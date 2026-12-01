# frozen_string_literal: true

require_relative "../error"
require_relative "../text_input"

module RailsBr
  module Types
    # Implementação de {Types.check!}.
    #
    # @api private
    class RowCheck
      # Quantos problemas a mensagem de erro lista.
      LISTED = 10

      def self.call(model, rows)
        new(model).call(rows)
      end

      def initialize(model)
        @types = model.attribute_types
        @aliases = model.respond_to?(:attribute_aliases) ? model.attribute_aliases : {}
      end

      def call(rows)
        list = rows.is_a?(Hash) ? [rows] : rows
        raise ArgumentError, "informe um Hash ou uma lista de Hashes" unless list.is_a?(Array) && list.all?(Hash)

        found = problems(list)
        raise InvalidValueError, message(found) unless found.empty?

        rows
      end

      private

      def problems(list)
        list.each_with_index.flat_map do |row, index|
          row.filter_map { |name, value| "linha #{index + 1}, #{name}: #{value.inspect}" if unreadable?(name, value) }
        end
      end

      def unreadable?(name, value)
        type = @types[@aliases.fetch(name.to_s, name.to_s)]

        type.respond_to?(:unreadable?) && !blank?(value) && type.unreadable?(value)
      end

      # Texto com codificação inválida não está em branco: `strip` levantaria erro.
      def blank?(value)
        value.nil? || (TextInput.readable?(value) && value.strip.empty?)
      end

      def message(found)
        rest = found.length - LISTED
        listed = found.first(LISTED)
        listed << "e mais #{rest}" if rest.positive?

        "valores inválidos: #{listed.join('; ')}"
      end
    end
  end
end
