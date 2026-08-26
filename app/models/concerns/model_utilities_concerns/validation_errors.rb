# frozen_string_literal: true
module ModelUtilitiesConcerns
  module ValidationErrors
	extend ActiveSupport::Concern

	included do
		after_rollback :log_exception
	end

	private

		def log_exception
			errors = self.errors.full_messages
			Rails.logger.info "Model validation errors: #{errors.inspect} Model_name: #{self.class.name}"
			# NewRelic::Agent.notice_error("Model Validation Failure", {account_id: Account.current.id, errors: errors.inspect, model_name: self.model_name.to_s}) 
		end
  end
end