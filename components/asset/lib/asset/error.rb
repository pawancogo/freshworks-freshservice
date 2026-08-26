# frozen_string_literal: true
module Asset::Error
  class DateFormatError < StandardError
    attr_reader :field, :date_format
    def initialize(field, date_format, message)
      @field = field
      @date_format = date_format
      super(message)
    end
  end

  class ImportError < StandardError
  end
end
