# frozen_string_literal: true

require_relative "calendar_date"

module RailsBr
  # Feriados nacionais brasileiros, a partir de 2003.
  #
  # A lista tem os feriados fixos declarados em lei federal e a Sexta-feira
  # Santa (Paixão de Cristo). Esta última é tratada pela Lei 9.093/1995 como
  # feriado religioso declarado em lei municipal, mas é incluída aqui porque o
  # calendário do governo federal (Portaria MGI 11.460/2025, para 2026) a lista
  # como feriado nacional e os bancos não abrem.
  #
  # Feriados estaduais, municipais e pontos facultativos não fazem parte da
  # lista. Anos futuros seguem a legislação vigente nesta versão da gem.
  #
  # @example
  #   RailsBr::Holidays.holiday?(Date.new(2026, 11, 20))  # => true
  #   RailsBr::Holidays.of(2026).first.name               # => "Confraternização Universal"
  #
  # @see https://www.planalto.gov.br/ccivil_03/leis/l0662.htm Lei 662/1949
  # @see https://www.planalto.gov.br/ccivil_03/leis/2002/l10607.htm Lei 10.607/2002
  # @see https://www.planalto.gov.br/ccivil_03/leis/l6802.htm Lei 6.802/1980
  # @see https://www.planalto.gov.br/ccivil_03/_ato2023-2026/2023/lei/l14759.htm Lei 14.759/2023
  module Holidays
    # Um feriado: data (`Date`) e nome (`String`).
    Holiday = Struct.new(:date, :name)

    # Anos aceitos. Começam em 2003, quando passa a valer a redação atual da Lei
    # 662/1949 (dada pela Lei 10.607, de 19/12/2002).
    YEARS = (2003..9999).freeze

    # Mês, dia, nome e primeiro ano de cada feriado de data fixa.
    FIXED = [
      [1, 1, "Confraternização Universal", 2003],
      [4, 21, "Tiradentes", 2003],
      [5, 1, "Dia do Trabalho", 2003],
      [9, 7, "Independência do Brasil", 2003],
      [10, 12, "Nossa Senhora Aparecida", 2003],
      [11, 2, "Finados", 2003],
      [11, 15, "Proclamação da República", 2003],
      [11, 20, "Dia Nacional de Zumbi e da Consciência Negra", 2024],
      [12, 25, "Natal", 2003]
    ].map(&:freeze).freeze
    private_constant :FIXED

    # @param year [Integer] ano dentro de {YEARS}
    # @return [Array<Holiday>] os feriados do ano, em ordem de data. Em alguns
    #   anos (como 2079) dois feriados caem no mesmo dia
    # @raise [InvalidValueError]
    def self.of(year)
      check_year(year)

      holidays = FIXED.select { |*, since| year >= since }
                      .map { |month, day, name, _| holiday(Date.new(year, month, day), name) }
      holidays << holiday(easter(year) - 2, "Paixão de Cristo")
      holidays.sort_by { |item| [item.date, item.name] }.freeze
    end

    # @param date [Date] um `Date` (ou `DateTime`); o ano deve estar em {YEARS}
    # @return [Boolean] se a data é feriado nacional
    # @raise [InvalidValueError]
    def self.holiday?(date)
      day = CalendarDate.coerce(date)
      of(day.year).any? { |item| item.date == day }
    end

    # Domingo de Páscoa no calendário gregoriano, base das datas móveis (Sexta-feira
    # Santa, Carnaval e Corpus Christi). Usa o algoritmo gregoriano anônimo, também
    # chamado de Meeus/Jones/Butcher.
    #
    # @param year [Integer] ano dentro de {YEARS}
    # @return [Date]
    # @raise [InvalidValueError]
    # @see https://www.census.gov/data/software/x13as/genhol/easter-dates.html Tabela usada nos testes
    def self.easter(year) # rubocop:disable Metrics/AbcSize -- fórmula única, mantida junta
      check_year(year)

      golden = year % 19
      century, rest = year.divmod(100)
      epact = epact(golden, century)
      weekday = (32 + (2 * (century % 4)) + (2 * (rest / 4)) - epact - (rest % 4)) % 7
      correction = (golden + (11 * epact) + (22 * weekday)) / 451
      month, day = (epact + weekday - (7 * correction) + 114).divmod(31)
      Date.new(year, month, day + 1)
    end

    def self.epact(golden, century)
      lunar = (century - ((century + 8) / 25) + 1) / 3
      ((19 * golden) + century - (century / 4) - lunar + 15) % 30
    end

    def self.holiday(date, name)
      Holiday.new(date, name).freeze
    end

    def self.check_year(year)
      return if year.is_a?(Integer) && YEARS.cover?(year)

      raise InvalidValueError, "o ano deve ser um Integer entre #{YEARS.first} e #{YEARS.last}: #{year.inspect}"
    end
    private_class_method :epact, :holiday, :check_year
  end
end
