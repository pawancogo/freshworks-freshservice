# frozen_string_literal: true

module Communication
  class CommunicationResponse
    attr_accessor :success, :item, :error_options_present, :status
    alias :success? :success

    def initialize(success_status, response_object, error_options_present = false, http_status = :created)
      self.success = success_status
      self.item = response_object
      self.error_options_present = error_options_present
      self.status = http_status
    end
  end
end
