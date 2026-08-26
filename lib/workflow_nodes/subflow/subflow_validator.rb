# frozen_string_literal: true
module WorkflowNodes
  module Subflow
    class SubflowValidator
      attr_reader :data

      def initialize(data)
        @data = data
      end

      def validate
        validator = MappingsValidator.new(data)
        return if validator.validate
        error_object = WorkflowNodes::Errors::InvalidDataError.new(validator.errors.messages)
        raise error_object
      end
    end
  end
end
