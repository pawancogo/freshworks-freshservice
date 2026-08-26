# frozen_string_literal: true
module Ticket
  module AuditLog
    module Transformers
      class AssignmentPolicyTransformer < Ticket::AuditLog::Transformers::SlaTransformer
        def t(key, options = {})
          options[:module_name] = I18n.t("audit_log.assignment_policy.module_name.ticket")
          I18n.t("audit_log.assignment_policy.#{key}", **options)
        end

        def object_type
          'ticket_assignment_policy'.freeze
        end
      end
    end
  end
end
