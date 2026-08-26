# frozen_string_literal: true
module Journeys
  module ErmFlagHelper
    JOURNEY_ERM_FLAGS = {
      esm_journey_attachments: 10,
      esm_jnys_activity_list: 11,
      esm_jr_contextual_fields: 12,
      esm_jr_activity_dashboard: 13,
      esm_service_items_prefill: 14,
      esm_journeys_approvals: 15,
      esm_default_service_items: 16,
      esm_multiple_portals_itsm: 17,
      esm_add_more_templates: 18
    }.freeze

    def self.get_masked_erm_flags(account)
      erm_flags = 0
      JOURNEY_ERM_FLAGS.each do |flag_name, value|
        erm_flags ^= (1 << value) if account.send(flag_name.to_s + '?')
      end
      erm_flags
    end
  end
end
