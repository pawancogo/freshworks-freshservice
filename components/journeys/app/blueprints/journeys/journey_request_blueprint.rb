# frozen_string_literal: true
module Journeys
  class JourneyRequestBlueprint < ApplicationBlueprint
    view :support_search do
      fields :id, :display_id, :title, :status, :assigned_activities, :created_at, :human_display_id,
              :journey_id, :version, :journey_type_id, :group_id, :status,
              :owner_id, :requester_id, :workspace_id
    end

    view :ticket_assoc_response do
      fields :id, :display_id, :title, :status, :created_at, :human_display_id, :status, :requester_id, :workspace_id,
             :account_id, :updated_at
    end

    view :support_approvals do
      field :journey_display_name, name: :human_display_id

      field :title
      field :subject

      field(:type) { 'journey_request_activity' }
      field :source_name
    end
  end
end
