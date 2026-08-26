# frozen_string_literal: true
module BaseLevelAgreement
  module NotifyHelper
    def calculate_agents_to_be_notified(escalation, escalatable)
      agents_id = calculate_agents_from_groups(escalation)
      agents_id += calculate_agents_from_agent_list(escalation, escalatable)
      agents_id.uniq
    end

    def calculate_agents_from_groups(escalation)
      agents_id = []
      return agents_id unless escalation.try(:[], :ag_list).is_a?(Array)
      notified_agents_from_groups = Current.agent_group_list # notifying observers from groups only if observer notification is set true
      escalation[:ag_list].each do |group_id|
        agents_id.concat(notified_agents_from_groups[group_id]) if notified_agents_from_groups[group_id].present?
      end
      agents_id
    end

    def calculate_agents_from_agent_list(escalation, escalatable)
      agents_id = []
      return agents_id unless escalation.try(:[], :agents_id).is_a?(Array)
      responder_id = escalatable.responder&.id
      reporting_manager_id = escalatable.responder&.reporting_manager_id
      escalation[:agents_id].each do |agent_id|
        case agent_id
        when BaseLevelAgreement::USER_PLACE_HOLDER[:agent_assigned]
          agents_id << responder_id if responder_id
        when BaseLevelAgreement::USER_PLACE_HOLDER[:reporting_manager]
          agents_id << reporting_manager_id if reporting_manager_id
        else
          agents_id << agent_id
        end
      end
      agents_id
    end

    def calculate_escalation_time(escalation)
      n_arr = Helpdesk::SlaPolicy.escalation_time_names_by_key[escalation[:time]].downcase.split(' ', 2) # "Before 1 Hour" --> ["before", "1 hour"]
      if escalation[:time] == 0
        'just expired'
      else
        (escalation[:time] < 0) ? "in #{n_arr[1]}" : "#{n_arr[1]} ago"
      end
    end
  end
end
