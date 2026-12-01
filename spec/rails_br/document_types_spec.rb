# frozen_string_literal: true

begin
  require "active_model"
  require "rails_br/validators"
  require "rails_br/types"
rescue LoadError
  nil
end

# Roda apenas onde o ActiveModel está presente (gemfiles do Appraisal).
# Comportamento comum aos três tipos, por isso sem uma classe única no describe.
RSpec.describe "Tipos de documento no ActiveModel", if: defined?(ActiveModel) do # rubocop:disable RSpec/DescribeClass
  let(:model) do
    Class.new do
      include ActiveModel::Model
      include ActiveModel::Attributes

      attribute :cpf, :br_cpf
      attribute :cnpj, :br_cnpj
      attribute :cep, :br_cep

      validates :cpf, cpf: true
      validates :cnpj, cnpj: true
      validates :cep, cep: true

      def self.name
        "Person"
      end
    end
  end

  {
    cpf: ["111.444.777-35", "11144477735"],
    cnpj: ["12.abc.345/01de-35", "12ABC34501DE35"],
    cep: [" 01001-000 ", "01001000"]
  }.each do |attribute, (typed, stored)|
    it "guarda o :br_#{attribute} válido sem máscara" do
      record = model.new(attribute => typed)

      expect(record.public_send(attribute)).to eq(stored)
      expect(record).to be_valid
    end
  end

  it "aceita o value object e um Integer" do
    record = model.new(cpf: RailsBr::CPF.new("111.444.777-35"), cnpj: 11_222_333_000_181)

    expect([record.cpf, record.cnpj]).to eq(%w[11144477735 11222333000181])
  end

  ["123.456", "111.111.111-11", "abc", " 12 "].each do |text|
    it "mantém #{text.inspect} como foi digitado, para o validador acusar" do
      record = model.new(cpf: text)

      expect(record.cpf).to eq(text)
      expect(record).not_to be_valid
    end
  end

  it "não troca nil nem texto vazio", :aggregate_failures do
    expect(model.new.cpf).to be_nil
    expect(model.new(cpf: "").cpf).to eq("")
    expect(model.new(cpf: "")).to be_valid
  end

  it "não levanta exceção com texto de codificação inválida" do
    record = model.new(cpf: "111\xFF444".dup.force_encoding(Encoding::UTF_8))

    expect(record).not_to be_valid
  end

  it "exige que a subclasse informe o documento" do
    expect { RailsBr::Types::BrDocument.new.document_class }.to raise_error(NotImplementedError)
  end

  it "se identifica como texto" do
    types = model.attribute_types.values_at("cpf", "cnpj", "cep").map(&:type)

    expect(types).to eq(%i[string string string])
  end

  # Integração com um banco SQLite em memória.
  describe "no ActiveRecord", if: defined?(ActiveRecord) && defined?(SQLite3) do
    let(:record_class) do
      Class.new(ActiveRecord::Base) do
        self.table_name = "people"

        attribute :cpf, :br_cpf

        validates :cpf, cpf: true, uniqueness: { allow_nil: true }

        def self.name
          "Person"
        end
      end
    end

    before do
      ActiveRecord::Base.establish_connection(adapter: "sqlite3", database: ":memory:")
      ActiveRecord::Schema.verbose = false
      ActiveRecord::Schema.define do
        create_table(:people, force: true) do |t|
          t.string :cpf
          t.string :name
        end
      end
    end

    after { ActiveRecord::Base.remove_connection }

    def column
      record_class.connection.select_values("SELECT cpf FROM people ORDER BY id")
    end

    def legacy(value)
      record_class.connection.insert("INSERT INTO people (cpf) VALUES ('#{value}')")
    end

    it "grava sem máscara por save, insert_all e update_all" do
      record_class.create!(cpf: "111.444.777-35")
      record_class.insert_all([{ cpf: "529.982.247-25" }])
      record_class.where(cpf: "52998224725").update_all(cpf: "123.456.789-09")

      expect(column).to eq(%w[11144477735 12345678909])
    end

    it "consulta com ou sem máscara", :aggregate_failures do
      person = record_class.create!(cpf: "11144477735")

      expect(record_class.where(cpf: "111.444.777-35").to_a).to eq([person])
      expect(record_class.find_by(cpf: "11144477735")).to eq(person)
      expect(record_class.where(cpf: ["111.444.777-35", "000"]).to_a).to eq([person])
    end

    it "recusa o mesmo CPF escrito de outro jeito" do
      record_class.create!(cpf: "11144477735")

      expect(record_class.new(cpf: "111.444.777-35")).not_to be_valid
    end

    it "não marca como alterado ao reatribuir com máscara" do
      person = record_class.find(record_class.create!(cpf: "11144477735").id)
      person.cpf = "111.444.777-35"

      expect(person).not_to be_changed
    end

    # Dados antigos aparecem como estão no banco e são convertidos ao serem reatribuídos.
    it "lê um valor antigo com máscara sem alterá-lo" do
      person = record_class.find(legacy("111.444.777-35"))

      expect([person.cpf, person.changed?]).to eq(["111.444.777-35", false])
    end

    it "grava sem máscara quando o valor antigo é reatribuído" do
      person = record_class.find(legacy("111.444.777-35"))
      person.update!(cpf: person.cpf)

      expect(column).to eq(["11144477735"])
    end

    it "não encontra um valor antigo com máscara, que precisa ser convertido" do
      legacy("111.444.777-35")

      expect(record_class.where(cpf: "111.444.777-35")).to be_empty
    end

    it "percebe a alteração do texto no próprio objeto" do
      person = record_class.find(legacy("123"))
      person.cpf << "4"

      expect(person).to be_changed
    end
  end
end
