# frozen_string_literal: true

module ServiceBot
  class Request
    attr_accessor :params

    def initialize(params)
      @params = params
    end

    def process_req
    end
  end
end
