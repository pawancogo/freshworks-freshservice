# frozen_string_literal: true

module ApprovalsService
  module Constants
    APPROVAL_SERVICE_SUPPORTED_MODULES = {
      'ticket' => 'Helpdesk::Ticket',
      'change' => 'Itil::Change',
      'archived_ticket' => 'Helpdesk::ArchivedDB::Ticket',
      'post_incident_report' => 'Helpdesk::PostIncidentReport',
      'journey_request_activity' => 'JourneyRequestActivity'
    }.freeze

    APPROVAL_SERVICE_SUPPORTED_MODULES_KEY_BY_TYPE = APPROVAL_SERVICE_SUPPORTED_MODULES.invert.freeze
  end
end
