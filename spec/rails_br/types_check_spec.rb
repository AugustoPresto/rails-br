# frozen_string_literal: true

begin
  require "active_record"
  require "sqlite3"
  require "rails_br/types"
rescue LoadError
  nil
end

# Integração com um banco SQLite em memória (gemfiles do Appraisal).
RSpec.describe "RailsBr::Types.check!", if: defined?(ActiveRecord) && defined?(SQLite3) do # rubocop:disable RSpec/DescribeClass
  let(:model) do
    Class.new(ActiveRecord::Base) do
      self.table_name = "orders"

      attribute :price, :br_currency
      attribute :unit_price, :br_currency, scale: 4
      attribute :due_on, :br_date
      attribute :cpf, :br_cpf

      alias_attribute :amount, :price

      def self.name
        "Order"
      end
    end
  end

  before do
    ActiveRecord::Base.establish_connection(adapter: "sqlite3", database: ":memory:")
    ActiveRecord::Schema.verbose = false
    ActiveRecord::Schema.define do
      create_table :orders, force: true do |t|
        t.decimal :price, precision: 10, scale: 2
        t.decimal :unit_price, precision: 16, scale: 4
        t.date :due_on
        t.string :cpf
        t.string :note
      end
    end
  end

  after { ActiveRecord::Base.remove_connection }

  def check(rows)
    RailsBr::Types.check!(model, rows)
  end

  def message_for(rows)
    check(rows)
    nil
  rescue RailsBr::InvalidValueError => e
    e.message
  end

  it "devolve as próprias linhas quando tudo pode ser lido" do
    rows = [{ price: "R$ 1,50", unit_price: "10,1234", due_on: "31/12/2026", cpf: "111.444.777-35" },
            { "price" => BigDecimal("2"), "due_on" => Date.new(2026, 1, 1), "cpf" => "11144477735", "note" => "x" }]

    expect(check(rows)).to equal(rows)
  end

  it "aceita um único Hash, como o do update_all" do
    attributes = { price: "1,00" }

    expect(check(attributes)).to equal(attributes)
  end

  it "ignora valores em branco" do
    expect(message_for([{ price: nil, due_on: "", cpf: "   ", unit_price: nil }])).to be_nil
  end

  it "ignora atributos que não usam os tipos da gem e nomes desconhecidos" do
    expect(message_for([{ note: "abc", id: "abc", other: "abc" }])).to be_nil
  end

  {
    price: ["abc", "1.50", "1,005", 1.5],
    unit_price: ["1,00001"],
    due_on: ["31/02/2026", "2026-12-31", 20_261_231],
    cpf: ["123", "111.111.111-11"]
  }.each do |attribute, values|
    values.each do |value|
      it "acusa #{value.inspect} em #{attribute}" do
        expect(message_for([{ attribute => value }]))
          .to eq("valores inválidos: linha 1, #{attribute}: #{value.inspect}")
      end
    end
  end

  it "acusa texto com codificação inválida" do
    broken = "1\xFF".dup.force_encoding(Encoding::UTF_8)

    expect(message_for([{ price: broken, cpf: broken }])).to include("linha 1, price", "linha 1, cpf")
  end

  it "aponta a linha e o atributo de cada problema" do
    rows = [{ price: "1,00" }, { price: "abc", due_on: "x" }, { "cpf" => "9" }]

    expect(message_for(rows))
      .to eq('valores inválidos: linha 2, price: "abc"; linha 2, due_on: "x"; linha 3, cpf: "9"')
  end

  it "mostra só os 10 primeiros problemas e quantos faltam" do
    message = message_for(Array.new(12) { { price: "abc" } })

    expect(message).to include("linha 10, price").and end_with("; e mais 2")
    expect(message).not_to include("linha 11")
  end

  it "reconhece um atributo pelo apelido" do
    expect(message_for([{ amount: "abc" }])).to eq('valores inválidos: linha 1, amount: "abc"')
  end

  [nil, "price = 1", [%w[price 1]], [nil]].each do |rows|
    it "recusa #{rows.inspect}, que não é um Hash nem uma lista de Hashes" do
      expect { check(rows) }.to raise_error(ArgumentError, "informe um Hash ou uma lista de Hashes")
    end
  end

  it "impede a gravação silenciosa de NULL no insert_all" do
    rows = [{ price: "10.00", due_on: "31/12/2026" }]

    expect { model.insert_all(check(rows)) }.to raise_error(RailsBr::InvalidValueError)
    expect(model.count).to eq(0)
  end

  it "grava normalmente o que passou" do
    model.insert_all(check([{ price: "R$ 10,00", cpf: "111.444.777-35" }]))
    model.where(cpf: "11144477735").update_all(check({ price: "12,50" }))

    expect(model.pluck(:price, :cpf)).to eq([[BigDecimal("12.5"), "11144477735"]])
  end
end
