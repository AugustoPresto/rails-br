# frozen_string_literal: true

RSpec.describe RailsBr::BusinessDays do
  def date(text)
    Date.iso8601(text)
  end

  describe ".business_day?" do
    it "considera útil um dia de semana sem feriado" do
      expect(described_class.business_day?(date("2026-11-30"))).to be(true)
    end

    %w[2026-11-28 2026-11-29 2026-11-20 2026-04-03 2026-12-25].each do |iso|
      it "não considera útil #{iso} em nenhum calendário" do
        results = described_class::CALENDARS.map { |c| described_class.business_day?(date(iso), calendar: c) }

        expect(results).to eq([false, false])
      end
    end

    # Resolução CMN 4.880/2020, art. 6º.
    %w[2026-02-16 2026-02-17 2026-06-04].each do |iso|
      it "fecha #{iso} só no calendário bancário" do
        expect(described_class.business_day?(date(iso))).to be(true)
        expect(described_class.business_day?(date(iso), calendar: :banking)).to be(false)
      end
    end

    it "conta a Quarta-feira de Cinzas e o último dia do ano como úteis" do
      %w[2026-02-18 2026-12-31].each do |iso|
        expect(described_class.business_day?(date(iso), calendar: :banking)).to be(true)
      end
    end

    it "exclui as datas de extra:, em Array ou Set" do
      anniversary = date("2027-01-25")

      expect(described_class.business_day?(anniversary, extra: [anniversary])).to be(false)
      expect(described_class.business_day?(anniversary, extra: Set[anniversary])).to be(false)
    end

    it "aceita DateTime em date e em extra:" do
      noon = DateTime.new(2026, 11, 30, 12)

      expect(described_class.business_day?(noon)).to be(true)
      expect(described_class.business_day?(date("2026-11-30"), extra: [noon])).to be(false)
    end

    it "rejeita calendário desconhecido" do
      expect { described_class.business_day?(date("2026-11-30"), calendar: "banking") }
        .to raise_error(RailsBr::InvalidValueError, /calendar/)
    end

    [nil, "2026-11-30", [nil], ["25/01/2027"]].each do |extra|
      it "rejeita extra: #{extra.inspect}" do
        expect { described_class.business_day?(date("2026-11-30"), extra: extra) }
          .to raise_error(RailsBr::InvalidValueError)
      end
    end

    [nil, "30/11/2026", Time.utc(2026, 11, 30), Date.new(2002, 12, 28)].each do |value|
      it "rejeita a data #{value.inspect}" do
        expect { described_class.business_day?(value) }.to raise_error(RailsBr::InvalidValueError)
      end
    end
  end

  describe ".roll_forward" do
    it "devolve a própria data quando é útil" do
      expect(described_class.roll_forward(date("2026-11-30"))).to eq(date("2026-11-30"))
    end

    it "pula feriado e fim de semana" do
      expect(described_class.roll_forward(date("2026-04-03"))).to eq(date("2026-04-06"))
    end

    it "atravessa a virada do ano" do
      expect(described_class.roll_forward(date("2027-01-01"))).to eq(date("2027-01-04"))
    end

    it "pula o Carnaval no calendário bancário" do
      expect(described_class.roll_forward(date("2026-02-14"), calendar: :banking)).to eq(date("2026-02-18"))
    end
  end

  describe ".add" do
    {
      ["2026-04-02", 1] => "2026-04-06",
      ["2026-04-06", -1] => "2026-04-02",
      ["2026-11-28", 1] => "2026-11-30",
      ["2026-12-31", 1] => "2027-01-04",
      ["2028-02-28", 1] => "2028-02-29",
      ["2026-11-28", 0] => "2026-11-28"
    }.each do |(from, count), expected|
      it "soma #{count} a #{from}" do
        expect(described_class.add(date(from), count)).to eq(date(expected))
      end
    end

    it "respeita calendar: e extra:" do
      result = described_class.add(date("2026-02-13"), 1, calendar: :banking, extra: [date("2026-02-18")])

      expect(result).to eq(date("2026-02-19"))
    end

    ["1", 1.5, nil].each do |count|
      it "rejeita a quantidade #{count.inspect}" do
        expect { described_class.add(date("2026-11-30"), count) }.to raise_error(RailsBr::InvalidValueError)
      end
    end

    it "levanta erro quando o resultado sairia do intervalo de anos" do
      expect { described_class.add(date("2003-01-02"), -1) }.to raise_error(RailsBr::InvalidValueError, /ano/)
      expect { described_class.add(date("9999-12-31"), 1) }.to raise_error(RailsBr::InvalidValueError, /ano/)
    end
  end

  describe ".count" do
    it "exclui a data inicial e inclui a final" do
      expect(described_class.count(date("2026-11-30"), date("2026-12-04"))).to eq(4)
    end

    it "é zero para a mesma data" do
      expect(described_class.count(date("2026-11-30"), date("2026-11-30"))).to eq(0)
    end

    it "é negativo na ordem inversa" do
      expect(described_class.count(date("2026-12-04"), date("2026-11-30"))).to eq(-4)
    end

    # 2026: 261 dias de semana; 9 dos 10 feriados caem neles (15/11 é domingo).
    it "conta o ano de 2026 nos dois calendários" do
      range = [date("2025-12-31"), date("2026-12-31")]

      expect(described_class.count(*range)).to eq(252)
      expect(described_class.count(*range, calendar: :banking)).to eq(249)
    end

    it "é coerente com add" do
      start = date("2026-01-01")

      expect((1..300).map { |n| described_class.count(start, described_class.add(start, n)) }).to eq((1..300).to_a)
    end

    it "rejeita datas fora do intervalo, mesmo a inicial" do
      expect { described_class.count(date("2002-12-31"), date("2003-01-10")) }
        .to raise_error(RailsBr::InvalidValueError)
    end
  end
end
