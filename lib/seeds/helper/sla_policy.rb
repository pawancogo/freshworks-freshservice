# frozen_string_literal: true
module Seeds
  module Helper
    module  SlaPolicy
      def seed_ticket_sla_detail(policy)
        # seed default sla detail
        sla_details = sla_details_data.each_with_object([]) do |f, sla_fields|
          field = Helpdesk::SlaDetail.new(
            name:f[:name],
            priority: f[:priority],
            response_time: f[:response_time],
            resolution_time: f[:resolution_time],
            override_bhrs: f[:override_bhrs],
            response_time_unit: f[:response_time_unit],
            resolution_time_unit: f[:resolution_time_unit],
            escalation_enabled: f[:escalation_enabled] || true
          )
          field.sla_policy_id = policy.id
          field.account_id = current_account.id
          sla_fields << field
        end
        Helpdesk::SlaDetail.import!(sla_details, validate: false, on_duplicate_key_update: [:sla_policy_id, :priority])
      end

      def sla_details_data
        [
          { name: 'Sla for low priority', priority: 1, response_time: 86400, resolution_time: 259200, override_bhrs: false,
            response_time_unit: 2, # hours
            resolution_time_unit: 2 # hours
          },
          {
            name: 'Sla for medium priority', priority: 2, response_time: 28800, resolution_time: 86400, override_bhrs: false,
            response_time_unit: 2, # hours
            resolution_time_unit: 2 # hours
          },
          {
            name: 'Sla for high priority', priority: 3, response_time: 14400, resolution_time: 43200, override_bhrs: false,
            response_time_unit: 2, # hours
            resolution_time_unit: 2 # hours
          },
          {
            name: 'Sla for urgent priority', priority: 4, response_time: 3600, resolution_time: 14400, override_bhrs: false,
            response_time_unit: 2, # hours
            resolution_time_unit: 2 # hours
          }
        ]
      end
    end
  end
end
