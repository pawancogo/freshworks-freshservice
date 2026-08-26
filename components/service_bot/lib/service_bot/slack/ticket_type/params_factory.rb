# frozen_string_literal: true

module ServiceBot::Slack::TicketType::ParamsFactory
  TICKET_TYPE_HANDLER = {
    'INC' => ServiceBot::Slack::TicketType::IncidentTicketParams,
    'SERVICE_REQUEST' => ServiceBot::Slack::TicketType::ServiceRequestParams
  }.with_indifferent_access
end
