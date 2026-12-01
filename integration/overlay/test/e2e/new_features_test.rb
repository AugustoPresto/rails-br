require_relative "support"

# Recursos adicionados depois da 0.3.0, dentro de uma aplicação Rails.
class NewFeaturesTest < ActionDispatch::IntegrationTest
  class Address
    include ActiveModel::Model

    attr_accessor :cep

    validates :cep, cep: true
  end

  class Payment
    include ActiveModel::Model

    attr_accessor :slip, :bank_slip

    validates :slip, boleto: true
    validates :bank_slip, boleto: { type: :bank }
  end

  class TypedCustomer < ApplicationRecord
    self.table_name = "customers"

    attribute :cpf, :br_cpf
    attribute :cnpj, :br_cnpj

    validates :cpf, cpf: true
  end

  # Exemplo do manual do Santander e um boleto de arrecadação calculado fora da gem.
  BANK_LINE = "03399.02827 03356.661243 57800.201014 8 20460000027371"
  COLLECTION_LINE = "836800000017500012345558555555555559555555555559"

  BROKEN = "111\xFF444".dup.force_encoding(Encoding::UTF_8).freeze

  test "o validador de CEP é registrado pelo Railtie, com mensagem em pt-BR" do
    address = Address.new(cep: "1001-000")

    I18n.with_locale(:"pt-BR") do
      refute address.valid?
      assert_equal ["não é um CEP válido"], address.errors[:cep]
    end
    assert Address.new(cep: "01001-000").valid?
  end

  test "o validador de boleto é registrado pelo Railtie, com mensagem em pt-BR" do
    assert Payment.new(slip: COLLECTION_LINE, bank_slip: BANK_LINE).valid?

    I18n.with_locale(:"pt-BR") do
      payment = Payment.new(slip: BANK_LINE.sub("273", "274"), bank_slip: COLLECTION_LINE)

      refute payment.valid?
      assert_equal ["não é um boleto válido"], payment.errors[:slip]
      assert_equal ["não é um boleto válido"], payment.errors[:bank_slip]
    end
  end

  test "o valor do boleto é gravado e relido sem perda, e o vencimento serve aos dias úteis" do
    boleto = RailsBr::Boleto.parse!(BANK_LINE)
    due_on = boleto.due_date(reference: Date.current)
    order = Order.find(Order.create!(amount: boleto.amount, due_on: due_on).id)

    assert_equal BigDecimal("273.71"), order.amount
    assert_equal due_on, order.due_on
    assert RailsBr::BusinessDays.business_day?(RailsBr::BusinessDays.roll_forward(order.due_on, calendar: :banking),
                                               calendar: :banking)
  end

  test "os tipos de documento gravam e consultam sem máscara no banco real" do
    TypedCustomer.create!(name: "a", cpf: "111.444.777-35", cnpj: "12.abc.345/01de-35")
    TypedCustomer.insert_all([{ name: "b", cpf: "529.982.247-25" }])

    stored = TypedCustomer.connection.select_values("SELECT cpf FROM customers WHERE name IN ('a', 'b') ORDER BY name")
    assert_equal %w[11144477735 52998224725], stored
    assert_equal "a", TypedCustomer.find_by!(cpf: "11144477735").name
    assert_equal "a", TypedCustomer.find_by!(cnpj: "12ABC34501DE35").name
    assert_equal 1, TypedCustomer.where(cpf: "529.982.247-25").update_all(cpf: "123.456.789-09")
    assert TypedCustomer.exists?(cpf: "12345678909")
    refute TypedCustomer.new(name: "c", cpf: "123").valid?
  end

  test "a checagem em lote impede gravar NULL no lugar de texto inválido" do
    rows = [{ amount: "10,00", due_on: "31/12/2026" }, { amount: "10.00", due_on: "31/02/2026" }]
    before = Order.count

    error = assert_raises(RailsBr::InvalidValueError) { Order.insert_all(RailsBr::Types.check!(Order, rows)) }
    assert_includes error.message, "linha 2, amount"
    assert_equal before, Order.count

    Order.insert_all(RailsBr::Types.check!(Order, rows.first(1)))
    assert_equal before + 1, Order.count
  end

  test "valores lidos do banco funcionam no extenso e nos dias úteis" do
    id = Order.create!(amount: "R$ 1.234,50", due_on: "02/04/2026").id
    order = Order.find(id)

    assert_equal "mil duzentos e trinta e quatro reais e cinquenta centavos",
                 RailsBr::InWords.currency(order.amount)
    assert_equal Date.new(2026, 4, 6), RailsBr::BusinessDays.add(order.due_on, 1)
    assert_includes RailsBr::Holidays.of(order.due_on.year).map(&:name), "Paixão de Cristo"
  end

  test "texto com bytes inválidos vira erro de validação no model" do
    customer = Customer.new(name: "x", cpf: BROKEN, cnpj: BROKEN, pix_key: BROKEN,
                            birth_on: BROKEN, credit_limit: BROKEN)

    refute customer.valid?
    %i[cpf cnpj pix_key birth_on credit_limit].each do |attribute|
      assert_equal 1, customer.errors[attribute].size, attribute.to_s
    end
    refute Address.new(cep: BROKEN).valid?
    refute Payment.new(slip: BROKEN).valid?
  end

  # O Rails recusa os parâmetros antes de chegar ao model. Até o 7.0, o teste
  # de integração recebe a exceção que em produção vira a resposta 400.
  test "bytes inválidos num formulário HTTP são recusados pelo próprio Rails" do
    status = begin
      post "/customers", params: "customer%5Bname%5D=x&customer%5Bcpf%5D=111%FF444",
                         headers: { "CONTENT_TYPE" => "application/x-www-form-urlencoded" }
      response.status
    rescue ActionController::BadRequest
      400
    end

    assert_includes [400, 422], status
  end
end
