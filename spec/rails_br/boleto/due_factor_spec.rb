# frozen_string_literal: true

RSpec.describe RailsBr::Boleto::DueFactor do
  def date(factor, reference)
    described_class.to_date(factor, reference: reference)
  end

  let(:today) { Date.new(2026, 12, 1) }

  # Exemplos do manual do Santander (v36).
  {
    "1156" => Date.new(2000, 12, 6), "1165" => Date.new(2000, 12, 15), "1180" => Date.new(2000, 12, 30)
  }.each do |factor, expected|
    it "no primeiro ciclo, #{factor} é #{expected}" do
      expect(date(factor, Date.new(2000, 12, 1))).to eq(expected)
    end
  end

  { "1000" => Date.new(2025, 2, 22), "1001" => Date.new(2025, 2, 23), "1002" => Date.new(2025, 2, 24) }
    .each do |factor, expected|
      it "depois do reinício, #{factor} é #{expected}" do
        expect(date(factor, today)).to eq(expected)
      end
    end

  it "mantém o último fator do primeiro ciclo perto da virada" do
    expect(date("9999", today)).to eq(Date.new(2025, 2, 21))
  end

  it "usa a referência para escolher entre os ciclos" do
    expect(date("2046", Date.new(2003, 5, 1))).to eq(Date.new(2003, 5, 15))
    expect(date("2046", today)).to eq(Date.new(2028, 1, 4))
  end

  it "continua nos ciclos seguintes, a cada 9000 dias" do
    expect(date("1000", Date.new(2049, 12, 1))).to eq(Date.new(2049, 10, 14))
  end

  # 4500 dias separam essa referência de cada um dos dois ciclos.
  it "no empate, prefere a data mais nova" do
    middle = Date.new(2000, 7, 3) + 4500

    expect(date("1000", middle)).to eq(Date.new(2025, 2, 22))
    expect(date("1000", middle - 1)).to eq(Date.new(2000, 7, 3))
  end

  %w[0000 0001 0999].each do |factor|
    it "não tem data para o fator #{factor}" do
      expect(date(factor, today)).to be_nil
    end
  end

  it "recusa uma referência que não é Date" do
    expect { date("1000", "01/12/2026") }.to raise_error(RailsBr::InvalidValueError)
  end

  it "usa a data de hoje por padrão" do
    expect(described_class.to_date("1000")).to eq(date("1000", Date.today))
  end
end
