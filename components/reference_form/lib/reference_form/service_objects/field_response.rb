# frozen_string_literal: true
module ReferenceForm
  module ServiceObjects
    class FieldResponse
      attr_accessor :success, :field, :error_options_present, :background_operation

      def initialize(success_status, response_object, error_options_present = false, background_operation = false)
        self.success = success_status
        self.field = response_object
        self.error_options_present = error_options_present
        self.background_operation = background_operation
      end
    end
  end
end
