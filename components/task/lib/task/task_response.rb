# frozen_string_literal: true
module Task
  class TaskResponse
    attr_accessor :success, :item, :error_options_present, :options

    def initialize(success_status, response_object)
      self.success = success_status
      self.item = response_object
      self.error_options_present = response_object && response_object.errors.present?
      self.options = {}
    end
  end

  class TaskValidationError < StandardError
  end
end
