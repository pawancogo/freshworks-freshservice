# frozen_string_literal: true

module Channel
  module TimeTracking
    module AssociationsConstants
      PARENT_MAPPING = {
        'Helpdesk::Ticket' => 'tickets',
        'Itil::Changes' => 'itil_changes',
        'Itil::Problem'    => 'problems',
        'Itil::Release'    => 'releases'
      }.freeze

      REQUIRED_WORKABLE_PARAMS = %i[workable_id parent_workable_id parent_workable_type].freeze
      REQUIRED_TCPR_PARAMS = %i[ids].freeze
    end
  end
end
