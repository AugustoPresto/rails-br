# frozen_string_literal: true

require "date"
require_relative "error"

module RailsBr
  # Checagem das datas recebidas por {Holidays} e {BusinessDays}.
  #
  # @api private
  module CalendarDate
    # @param value [Date] um `Date` (ou `DateTime`, do qual só a data é usada)
    # @return [Date] a data, sem hora
    # @raise [InvalidValueError] para outros tipos (inclusive `Time`)
    def self.coerce(value)
      return Date.new(value.year, value.month, value.day) if value.is_a?(Date)

      raise InvalidValueError, "o valor deve ser um Date: #{value.inspect}"
    end
  end
end
