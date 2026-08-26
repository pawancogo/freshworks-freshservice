# frozen_string_literal: true
module Freddy
  module FreddyCopilotMetricsConcern
    extend ActiveSupport::Concern

    def log_copilot_metrics(event_type: '', context_type:, ticket_ids: '', extra_params: {})
      params = {
        "context" => {
          "context_type" => context_type,
          "ticket_id" => ticket_ids.presence || ''
        }
      }.merge(extra_params)
      freddy_message_id = params["freddy_message_id"].presence || ""
      submitted_response = params["submitted_response"].presence || ""

      # DEPRECATE: Remove VirtualAgent::Metrics after Copilot migration
      VirtualAgent::Metrics.new(
        type: context_type,
        params: params,
        source: :freshservice,
        event_type: event_type,
        freddy_message_id: freddy_message_id,
        submitted_response: submitted_response
      ).call

      Copilot::Metrics.new(
        type: context_type,
        params: params,
        source: :freshservice,
        event_type: event_type,
        freddy_message_id: freddy_message_id,
        submitted_response: submitted_response
      ).call
    end
  end
end
