# frozen_string_literal: true

require "rails_br/via_cep"

# Nenhum teste acessa a rede.
RSpec.describe RailsBr::ViaCEP do
  # Resposta do exemplo da documentação do ViaCEP (https://viacep.com.br/).
  let(:fields) do
    {
      "cep" => "01001-000", "logradouro" => "Praça da Sé", "complemento" => "lado ímpar", "unidade" => "",
      "bairro" => "Sé", "localidade" => "São Paulo", "uf" => "SP", "estado" => "São Paulo",
      "regiao" => "Sudeste", "ibge" => "3550308", "gia" => "1004", "ddd" => "11", "siafi" => "7107"
    }
  end
  let(:requests) { [] }

  def client(status, body)
    lambda do |uri, timeout|
      requests << [uri.to_s, timeout]
      [status, body]
    end
  end

  def lookup(body, status: 200, cep: "01001-000")
    described_class.lookup(cep, http: client(status, body))
  end

  describe ".lookup" do
    it "devolve o endereço com todos os campos" do
      address = lookup(JSON.generate(fields))

      expect(address.to_h).to eq(fields.transform_keys(&:to_sym))
    end

    it "consulta por HTTPS, só com os dígitos, com o timeout padrão" do
      lookup(JSON.generate(fields), cep: " 01.001-000 ")

      expect(requests).to eq([["https://viacep.com.br/ws/01001000/json/", 5]])
    end

    it "aceita um RailsBr::CEP e outro timeout" do
      described_class.lookup(RailsBr::CEP.new("01001000"), timeout: 0.5, http: client(200, JSON.generate(fields)))

      expect(requests.first.last).to eq(0.5)
    end

    it "lê o corpo em bytes, como o Net::HTTP entrega" do
      expect(lookup(JSON.generate(fields).b).logradouro).to eq("Praça da Sé")
    end

    it "não altera o corpo recebido, mesmo congelado" do
      body = JSON.generate(fields).b.freeze

      expect { lookup(body) }.not_to raise_error
    end

    it "preenche com texto vazio os campos ausentes ou nulos e ignora os desconhecidos" do
      address = lookup(JSON.generate("cep" => "01001-000", "gia" => nil, "novo" => "x"))

      expect([address.gia, address.logradouro]).to eq(["", ""])
    end

    it "devolve um endereço imutável" do
      address = lookup(JSON.generate(fields))

      expect([address, address.logradouro]).to all(be_frozen)
    end

    ['{"erro": "true"}', '{"erro": true}'].each do |body|
      it "devolve nil para CEP inexistente: #{body}" do
        expect(lookup(body, cep: "99999999")).to be_nil
      end
    end

    [nil, "", "123", "0100100a", "01001000/../x", "01001000?x=1"].each do |cep|
      it "rejeita #{cep.inspect} sem acessar a rede" do
        expect { lookup("{}", cep: cep) }.to raise_error(RailsBr::InvalidValueError)
        expect(requests).to be_empty
      end
    end

    [0, -1, nil, "5"].each do |timeout|
      it "rejeita o timeout #{timeout.inspect}" do
        expect { described_class.lookup("01001000", timeout: timeout, http: client(200, "{}")) }
          .to raise_error(RailsBr::InvalidValueError, /timeout/)
      end
    end

    [301, 400, 429, 500, 503].each do |status|
      it "levanta Error para HTTP #{status}" do
        expect { lookup("", status: status) }.to raise_error(described_class::Error, /HTTP #{status}/)
      end
    end

    [nil, "", "<html></html>", "{", "\xff\xfe"].each do |body|
      it "levanta Error para o corpo #{body.inspect}" do
        expect { lookup(body) }.to raise_error(described_class::Error, /JSON|inesperada/)
      end
    end

    ["[]", "{}", '"texto"', "null", '{"cep": 1001000}'].each do |body|
      it "levanta Error para a resposta inesperada #{body}" do
        expect { lookup(body) }.to raise_error(described_class::Error, /inesperada/)
      end
    end

    [SocketError, Net::OpenTimeout, Net::ReadTimeout, Errno::ECONNREFUSED, OpenSSL::SSL::SSLError].each do |failure|
      it "transforma #{failure} em Error, guardando a causa" do
        http = ->(*) { raise failure }

        expect { described_class.lookup("01001000", http: http) }.to raise_error(described_class::Error) do |error|
          expect(error.cause).to be_a(failure)
        end
      end
    end

    it "usa um Error que herda de RailsBr::Error" do
      expect(described_class::Error.ancestors).to include(RailsBr::Error)
    end
  end

  describe "cliente HTTP padrão" do
    let(:connection) { instance_double(Net::HTTP) }
    let(:response) { instance_double(Net::HTTPOK, code: "200", body: JSON.generate(fields)) }

    before do
      allow(Net::HTTP).to receive(:start).and_yield(connection).and_return(response)
      allow(connection).to receive(:get).and_return(response)
    end

    it "conecta por HTTPS, com tempo limite e sem repetir a requisição" do
      described_class.lookup("01001000", timeout: 2)

      expect(Net::HTTP).to have_received(:start).with(
        "viacep.com.br", 443,
        use_ssl: true, open_timeout: 2, read_timeout: 2, write_timeout: 2, max_retries: 0
      )
    end

    it "identifica a gem na requisição" do
      described_class.lookup("01001000")

      expect(connection).to have_received(:get).with(
        "/ws/01001000/json/", "Accept" => "application/json", "User-Agent" => "rails-br/#{RailsBr::VERSION}"
      )
    end

    it "devolve o endereço da resposta" do
      expect(described_class.lookup("01001000").localidade).to eq("São Paulo")
    end
  end
end
