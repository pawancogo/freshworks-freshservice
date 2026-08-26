# frozen_string_literal: true

module WorkflowNodes
  module Errors
    class InvalidDataError < StandardError
      attr_reader :errors

      def initialize(errors = nil)
        @errors = errors
        super(errors.to_json)
      end
    end
  end
end
