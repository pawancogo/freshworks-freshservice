# frozen_string_literal: true

class EmployeeOnboarding::RequestBlueprint < ApplicationBlueprint
  extend ::Ticket::BlueprintHelpers::Ticket
  view :associated_skeleton do
    field :display_id, name: :id
    fields :created_at, :updated_at
  end

  view :skeleton do
    include_view :summary
    excludes :actors, :ticket_id
    transform EmployeeOnboarding::FieldTransformer
  end

  view :summary do
    include_view :associated_skeleton
    fields :status, :requester_id
    field :request_title, name: :subject
    field :onb_tkt_display_id, name: :ticket_id
    field :actors_response_info, name: :actors
    transform EmployeeOnboarding::FieldTransformer
  end

  view :tickets do
    include_view :associated_skeleton
    fields :subject, :responder_email, :status
    field :major_ticket?, name: :parent
    field :predecessor_ticket_id, name: :predecessor_ticket_id
    field :successor_ticket_ids, name: :successor_ticket_ids
    field :workspace_id
    field :onboarding_context, if: -> (obj, _options) { obj.onboarding_data&.field_data.present?  } do |obj|
      onboarding_context(obj)
    end
  end

  view :support do
    fields :created_at, :request_title, :status, :display_id
  end

  # To be used for pushing central specific payload

  view :central_skeleton do
    fields :id, :created_at, :updated_at, :requester_id, :ticket_id, :location_id, :closed_at, :status_id, :closure_time_in_bhrs, :closure_time_in_chrs, :subject
    field :disp_id, name: :display_id
    field :dept_id, name: :department_id
    field :status_name, name: :status
    field :custom_field_hash, name: :custom_fields
  end

  view :central_heavy_fields do
    include_view :central_skeleton
  end
end
