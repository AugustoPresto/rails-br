# frozen_string_literal: true

require "json"
require "net/http"
require "uri"
require_relative "version"
require_relative "cep"

module RailsBr
  # Consulta de endereço por CEP no serviço gratuito {https://viacep.com.br ViaCEP}.
  #
  # É a única parte da gem que acessa a rede, e só quando {.lookup} é chamado:
  # nenhum validador faz consultas. O serviço é de terceiros, sem garantia de
  # disponibilidade, e avisa que o uso massivo (como validar uma base inteira)
  # pode bloquear o acesso por tempo indeterminado. Guarde os resultados em cache.
  #
  # @example
  #   address = RailsBr::ViaCEP.lookup("01001-000")
  #   address.logradouro  # => "Praça da Sé"
  #   address.uf          # => "SP"
  #
  # @see https://viacep.com.br/ Documentação do ViaCEP
  module ViaCEP
    # Falha na consulta: rede, tempo esgotado, status HTTP diferente de 200 ou
    # resposta inesperada. A exceção original, se houver, fica em `cause`.
    class Error < RailsBr::Error; end

    # Endereço devolvido pelo ViaCEP, com os nomes de campo do serviço. Todos são
    # `String`; os que o serviço não preenche vêm vazios.
    Address = Struct.new(
      :cep, :logradouro, :complemento, :unidade, :bairro, :localidade,
      :uf, :estado, :regiao, :ibge, :gia, :ddd, :siafi,
      keyword_init: true
    )

    # Endereço da consulta; `%s` recebe os 8 dígitos do CEP.
    ENDPOINT = "https://viacep.com.br/ws/%s/json/"
    # Tempo limite padrão, em segundos, de cada etapa (conexão, envio e leitura).
    DEFAULT_TIMEOUT = 5

    # Cliente HTTP padrão, sobre `Net::HTTP`: HTTPS, sem novas tentativas.
    HTTP = lambda do |uri, timeout|
      options = { use_ssl: true, open_timeout: timeout, read_timeout: timeout, write_timeout: timeout,
                  max_retries: 0 }
      response = Net::HTTP.start(uri.host, uri.port, **options) do |http|
        http.get(uri.request_uri, "Accept" => "application/json", "User-Agent" => "rails-br/#{VERSION}")
      end
      [response.code.to_i, response.body]
    end

    # Consulta o endereço de um CEP. O formato é conferido antes de qualquer
    # acesso à rede.
    #
    # @param cep [String, CEP] com ou sem máscara
    # @param timeout [Numeric] segundos por etapa (ignorado por um `http` que não o use)
    # @param http [#call] recebe `(uri, timeout)` e devolve `[status, corpo]`.
    #   Permite usar outro cliente, um cache ou um substituto nos testes
    # @return [Address, nil] o endereço, ou `nil` se o CEP não existir na base do ViaCEP
    # @raise [InvalidValueError] se o CEP ou o timeout forem inválidos
    # @raise [Error] se a consulta falhar
    def self.lookup(cep, timeout: DEFAULT_TIMEOUT, http: HTTP)
      digits = CEP.parse!(cep).digits
      unless timeout.is_a?(Numeric) && timeout.positive?
        raise InvalidValueError, "timeout deve ser um número positivo: #{timeout.inspect}"
      end

      parse(request(URI(format(ENDPOINT, digits)), timeout, http))
    end

    def self.request(uri, timeout, http)
      status, body = http.call(uri, timeout)
    rescue StandardError => e
      raise Error, "falha ao consultar o ViaCEP: #{e.class}: #{e.message}"
    else
      raise Error, "o ViaCEP respondeu com HTTP #{status}" unless status == 200

      body
    end

    # CEP inexistente responde 200 com `{"erro": "true"}`.
    def self.parse(body)
      data = JSON.parse(body.to_s.dup.force_encoding(Encoding::UTF_8))
      return if data.is_a?(Hash) && data["erro"].to_s == "true"
      raise Error, "resposta inesperada do ViaCEP" unless data.is_a?(Hash) && data["cep"].is_a?(String)

      address(data)
    rescue JSON::ParserError, EncodingError
      raise Error, "o ViaCEP não devolveu um JSON válido"
    end

    def self.address(data)
      fields = Address.members.to_h { |name| [name, data[name.to_s].to_s.dup.freeze] }
      Address.new(**fields).freeze
    end
    private_class_method :request, :parse, :address
  end
end
