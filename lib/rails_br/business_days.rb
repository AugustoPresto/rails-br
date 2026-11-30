# frozen_string_literal: true

require "set"
require_relative "calendar_date"
require_relative "holidays"

module RailsBr
  # Dias úteis nacionais, a partir de 2003, em dois calendários:
  #
  # - `:national` (padrão): exclui sábados, domingos e os feriados de {Holidays}.
  # - `:banking`: exclui também a segunda e a terça-feira de Carnaval e Corpus
  #   Christi, como definem a Resolução CMN 4.880/2020 (art. 6º) e, antes de
  #   março de 2021, a Resolução 2.932/2002 (art. 5º). A Quarta-feira de Cinzas e
  #   o último dia útil do ano contam como dias úteis.
  #
  # Todos os métodos aceitam `calendar:` e `extra:`, uma coleção de datas que
  # também não são úteis (feriados estaduais, municipais ou da empresa).
  #
  # @example
  #   RailsBr::BusinessDays.add(Date.new(2026, 4, 2), 1)  # => #<Date 2026-04-06>
  #
  # @see https://www.bcb.gov.br/estabilidadefinanceira/exibenormativo?tipo=Resolu%C3%A7%C3%A3o%20CMN&numero=4880
  #   Resolução CMN 4.880/2020
  module BusinessDays
    # Calendários aceitos.
    CALENDARS = %i[national banking].freeze

    # Distância, em dias a partir da Páscoa, das datas que só fecham os bancos:
    # segunda e terça de Carnaval e Corpus Christi.
    BANKING_OFFSETS = [-48, -47, 60].freeze
    private_constant :BANKING_OFFSETS

    # Dias fechados de uma consulta; guarda cada ano já calculado.
    class Calendar
      def initialize(calendar, extra)
        unless CALENDARS.include?(calendar)
          raise InvalidValueError, "calendar deve ser :national ou :banking: #{calendar.inspect}"
        end
        raise InvalidValueError, "extra deve ser uma coleção de datas: #{extra.inspect}" unless extra.is_a?(Enumerable)

        @banking = calendar == :banking
        @extra = extra.to_set { |date| CalendarDate.coerce(date) }
        @years = {}
      end

      # @raise [InvalidValueError] se o ano estiver fora de {Holidays::YEARS}
      def business?(day)
        closed = @years[day.year] ||= closed_dates(day.year)

        !(day.saturday? || day.sunday? || closed.include?(day) || @extra.include?(day))
      end

      # Converte a data recebida e confere o ano dela.
      def day(value)
        CalendarDate.coerce(value).tap { |date| business?(date) }
      end

      # Primeiro dia útil depois de `day` (`step` 1) ou antes dele (`step` -1).
      def following(day, step)
        loop do
          day += step
          return day if business?(day)
        end
      end

      private

      def closed_dates(year)
        dates = Holidays.of(year).map(&:date)
        if @banking
          easter = Holidays.easter(year)
          dates += BANKING_OFFSETS.map { |offset| easter + offset }
        end
        dates.to_set
      end
    end
    private_constant :Calendar

    # @param date [Date] um `Date` (ou `DateTime`, do qual só a data é usada)
    # @param calendar [Symbol] um de {CALENDARS}
    # @param extra [Enumerable<Date>] outras datas não úteis
    # @return [Boolean]
    # @raise [InvalidValueError]
    def self.business_day?(date, calendar: :national, extra: [])
      days = Calendar.new(calendar, extra)
      days.business?(days.day(date))
    end

    # A própria data, se for útil, ou o próximo dia útil. É a regra usual para
    # vencimentos.
    #
    # @param date [Date]
    # @param calendar [Symbol]
    # @param extra [Enumerable<Date>]
    # @return [Date]
    # @raise [InvalidValueError]
    def self.roll_forward(date, calendar: :national, extra: [])
      days = Calendar.new(calendar, extra)
      day = days.day(date)
      days.business?(day) ? day : days.following(day, 1)
    end

    # Avança (ou volta, com número negativo) a quantidade de dias úteis. A data
    # de partida não é contada; com zero, ela é devolvida mesmo que não seja útil.
    #
    # @param date [Date]
    # @param count [Integer] quantidade de dias úteis
    # @param calendar [Symbol]
    # @param extra [Enumerable<Date>]
    # @return [Date]
    # @raise [InvalidValueError] também se o resultado sair de {Holidays::YEARS}
    def self.add(date, count, calendar: :national, extra: [])
      raise InvalidValueError, "a quantidade de dias deve ser um Integer: #{count.inspect}" unless count.is_a?(Integer)

      days = Calendar.new(calendar, extra)
      step = count.negative? ? -1 : 1
      count.abs.times.reduce(days.day(date)) { |day, _| days.following(day, step) }
    end

    # Dias úteis depois de `from` até `to`, inclusive. Com `to` anterior a
    # `from`, o resultado é o negativo de `count(to, from)`.
    #
    # @param from [Date] não é contada
    # @param to [Date] é contada
    # @param calendar [Symbol]
    # @param extra [Enumerable<Date>]
    # @return [Integer]
    # @raise [InvalidValueError]
    def self.count(from, to, calendar: :national, extra: [])
      days = Calendar.new(calendar, extra)
      start = days.day(from)
      finish = days.day(to)
      first, last = [start, finish].minmax
      total = (first + 1).upto(last).count { |day| days.business?(day) }
      start > finish ? -total : total
    end
  end
end
