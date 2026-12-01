# frozen_string_literal: true

begin
  require "active_record"
  require "sqlite3"
  require "rails_br/validators"
  require "rails_br/types"
rescue LoadError
  nil
end

# As receitas do README para situações em que a gem não age sozinha.
RSpec.describe "Receitas do README", if: defined?(ActiveRecord) && defined?(SQLite3) do # rubocop:disable RSpec/DescribeClass
  let(:model) do
    Class.new(ActiveRecord::Base) do
      self.table_name = "orders"

      attribute :price, :br_currency
      attribute :due_on, :br_date

      validates :price, br_currency: true
      validates :cpf, cpf: true, if: :cpf_changed?

      def as_br_json
        as_json.merge(
          "price" => price && RailsBr::Currency.format(price),
          "due_on" => due_on && RailsBr::DateFormat.format(due_on)
        )
      end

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
        t.date :due_on
        t.string :cpf
        t.string :note
      end
    end
  end

  after { ActiveRecord::Base.remove_connection }

  describe "consulta com texto digitado" do
    it "encontra o registro depois do parse!" do
      order = model.create!(due_on: "31/12/2026")

      expect(model.where(due_on: RailsBr::DateFormat.parse!("31/12/2026")).to_a).to eq([order])
    end

    it "levanta InvalidValueError em vez de consultar NULL" do
      expect { RailsBr::DateFormat.parse!("2026-12-31") }.to raise_error(RailsBr::InvalidValueError)
      expect { RailsBr::Currency.parse!("10.00") }.to raise_error(RailsBr::InvalidValueError)
    end
  end

  describe "JSON no padrão brasileiro" do
    it "é aceito de volta pelo model" do
      order = model.create!(price: "1.234,50", due_on: "05/01/2026")
      json = order.as_br_json

      expect(json.values_at("price", "due_on")).to eq(["R$ 1.234,50", "05/01/2026"])
      order.assign_attributes(json)
      expect(order).not_to be_changed
    end

    it "mantém nil" do
      expect(model.new.as_br_json.values_at("price", "due_on")).to eq([nil, nil])
    end
  end

  describe "CPF inválido já gravado, com if: :cpf_changed?" do
    let(:legacy) do
      id = model.connection.insert("INSERT INTO orders (cpf) VALUES ('000.000.000-00')")
      model.find(id)
    end

    it "não impede atualizar outros campos" do
      expect(legacy.update(note: "x")).to be(true)
    end

    it "continua recusando um CPF novo inválido" do
      expect(legacy.update(cpf: "123")).to be(false)
    end
  end
end
