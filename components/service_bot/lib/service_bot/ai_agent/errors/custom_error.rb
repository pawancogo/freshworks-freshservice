# frozen_string_literal: true

module ServiceBot
  module AiAgent
    module Errors
      class CustomError < StandardError
        attr_reader :code, :status

        def initialize(message, code = nil, status = nil)
          super(message)
          @code = code
          @status = status
        end
      end
    end
  end
end
