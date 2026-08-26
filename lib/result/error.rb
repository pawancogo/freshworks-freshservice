# frozen_string_literal: true

class Result
  class Error < StandardError
    attr_reader :code, :details

    def initialize(code:, message: nil, details: nil)
      @code = code
      @details = details || {}
      super(message || self.class.default_message(code))
    end

    def as_json
      { code:, details: }.reject { |_, v| v.blank? }
    end

    def self.default_message(code)
      "code: :#{code}"
    end
  end
end
