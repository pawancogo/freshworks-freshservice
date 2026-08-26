# frozen_string_literal: true
class Contract::ContractResponse
  attr_accessor :success, :item, :error_options_present

  def initialize(success_status, response_object, error_options_present = false)
    self.success = success_status
    self.item = response_object
    self.error_options_present = error_options_present
  end
end
