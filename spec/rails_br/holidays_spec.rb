# frozen_string_literal: true

RSpec.describe RailsBr::Holidays do
  def dates(year)
    described_class.of(year).map { |holiday| holiday.date.strftime("%d/%m") }
  end

  describe ".easter" do
    # US Census Bureau, "Easter Dates from 1600 to 2099":
    # https://www.census.gov/data/software/x13as/genhol/easter-dates.html
    %w[
      2003-04-20 2004-04-11 2005-03-27 2006-04-16 2007-04-08 2008-03-23 2009-04-12 2010-04-04
      2011-04-24 2012-04-08 2013-03-31 2014-04-20 2015-04-05 2016-03-27 2017-04-16 2018-04-01
      2019-04-21 2020-04-12 2021-04-04 2022-04-17 2023-04-09 2024-03-31 2025-04-20 2026-04-05
      2027-03-28 2028-04-16 2029-04-01 2030-04-21 2035-03-25 2038-04-25 2049-04-18 2057-04-22
      2076-04-19 2079-04-23 2099-04-12
    ].each do |iso|
      it "bate com a tabela publicada em #{iso}" do
        expected = Date.iso8601(iso)

        expect(described_class.easter(expected.year)).to eq(expected)
      end
    end

    it "cai sempre num domingo entre 22/3 e 25/4" do
      sundays = (2003..2500).map { |year| described_class.easter(year) }

      in_range = satisfy { |d| d.between?(Date.new(d.year, 3, 22), Date.new(d.year, 4, 25)) }

      expect(sundays).to all(be_sunday.and(in_range))
    end
  end

  describe ".of" do
    # Portaria MGI 11.460/2025: feriados nacionais de 2026.
    it "traz os feriados nacionais de 2026, em ordem" do
      expect(dates(2026)).to eq(%w[01/01 03/04 21/04 01/05 07/09 12/10 02/11 15/11 20/11 25/12])
    end

    it "só inclui 20/11 a partir de 2024 (Lei 14.759/2023)" do
      expect(dates(2023)).not_to include("20/11")
      expect(dates(2024)).to include("20/11")
    end

    it "mantém os dois feriados quando caem no mesmo dia" do
      same_day = described_class.of(2079).select { |h| h.date == Date.new(2079, 4, 21) }

      expect(same_day.map(&:name)).to eq(["Paixão de Cristo", "Tiradentes"])
    end

    it "devolve nomes em português" do
      expect(described_class.of(2026).map(&:name)).to include("Tiradentes", "Paixão de Cristo", "Natal")
    end

    it "devolve uma lista imutável de feriados imutáveis" do
      holidays = described_class.of(2026)

      expect([holidays, *holidays]).to all(be_frozen)
    end

    it "aceita os limites do intervalo de anos" do
      expect([described_class.of(2003).size, described_class.of(9999).size]).to eq([9, 10])
    end

    [2002, 10_000, 0, -2026, nil, "2026", 2026.0].each do |year|
      it "rejeita o ano #{year.inspect}" do
        expect { described_class.of(year) }.to raise_error(RailsBr::InvalidValueError, /ano/)
      end
    end
  end

  describe ".holiday?" do
    it "reconhece feriados fixos e a Sexta-feira Santa" do
      expect(described_class.holiday?(Date.new(2026, 12, 25))).to be(true)
      expect(described_class.holiday?(Date.new(2026, 4, 3))).to be(true)
    end

    [[2026, 2, 17], [2026, 4, 5], [2026, 6, 4], [2026, 12, 24], [2023, 11, 20]].each do |parts|
      it "não considera feriado nacional #{parts.join('-')}" do
        expect(described_class.holiday?(Date.new(*parts))).to be(false)
      end
    end

    it "usa só a data de um DateTime, no deslocamento dele" do
      expect(described_class.holiday?(DateTime.new(2026, 12, 25, 23, 59, 0, "-03:00"))).to be(true)
    end

    [nil, "25/12/2026", 20_261_225, Time.utc(2026, 12, 25)].each do |value|
      it "rejeita #{value.inspect}" do
        expect { described_class.holiday?(value) }.to raise_error(RailsBr::InvalidValueError, /Date/)
      end
    end

    it "rejeita datas anteriores a 2003" do
      expect { described_class.holiday?(Date.new(2002, 12, 25)) }.to raise_error(RailsBr::InvalidValueError)
    end
  end
end
