# frozen_string_literal: true

module AccountSignup
  module FixturesHelper

    MODEL_CLASSES = ['Itil::ChangeField', 'Itil::ProblemField', 'Itil::ReleaseField', 'Itil::ChangeAnalysisField', 'Helpdesk::TicketField', 'Helpdesk::TicketStatus'].freeze

    def self.push_to_central(type, field)
      model_properties = field.collect_properties_v2
      model_properties[:payload_type] = "#{type}_create"
      model_properties[:central_operation] = :create
      field.send(:push_to_central_v2, model_properties)
    end

    def self.log_push_error(type, field, error)
      Rails.logger.info("Form Fields Central Push Error: #{error.message} - Account ID : #{Account.current.id} Default Type : #{type}  Field : #{field}")
    end
  end
end
