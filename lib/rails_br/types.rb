# frozen_string_literal: true

require "active_model"
require_relative "../rails_br"
require_relative "types/br_currency"
require_relative "types/br_date"
require_relative "types/br_cpf"
require_relative "types/br_cnpj"
require_relative "types/br_cep"
require_relative "types/row_check"

module RailsBr
  # Tipos de atributo do ActiveModel e do ActiveRecord.
  #
  # `require "rails_br/types"` registra `:br_currency`, `:br_date`, `:br_cpf`,
  # `:br_cnpj` e `:br_cep`. No Rails, o Railtie faz isso automaticamente.
  module Types
    # Nomes com que os tipos são registrados.
    REGISTRY = {
      br_currency: BrCurrency, br_date: BrDate, br_cpf: BrCpf, br_cnpj: BrCnpj, br_cep: BrCep
    }.freeze

    # Confere, **antes de gravar em lote**, os valores dos atributos que usam os
    # tipos da gem. `insert_all`, `upsert_all`, `update_all` e `update_column`
    # pulam as validações e gravam `NULL` no lugar de um valor ou data que não
    # pode ser lido. Valores em branco e os demais atributos são ignorados.
    #
    # @example
    #   Order.insert_all(RailsBr::Types.check!(Order, rows))
    #   Order.where(paid: false).update_all(RailsBr::Types.check!(Order, due_on: params[:due_on]))
    #
    # @param model [Class] o model do ActiveRecord ou com `ActiveModel::Attributes`
    # @param rows [Hash, Array<Hash>] os atributos de uma ou de várias linhas
    # @return [Hash, Array<Hash>] o próprio `rows`
    # @raise [InvalidValueError] com a linha e o atributo de cada valor inválido
    # @raise [ArgumentError] se `rows` não for um Hash nem uma lista de Hashes
    def self.check!(model, rows)
      RowCheck.call(model, rows)
    end

    REGISTRY.each { |name, type| ActiveModel::Type.register(name, type) }

    # O ActiveRecord tem um registro próprio; o hook roda quando ele é carregado.
    ActiveSupport.on_load(:active_record) do
      RailsBr::Types::REGISTRY.each { |name, type| ActiveRecord::Type.register(name, type) }
    end
  end
end
