# frozen_string_literal: true
class Pom::AssociationBlueprint < ApplicationBlueprint
  view :ticket_public_api_index do
    fields :id, :priority, :responder_id, :responder_name, :source, :status, :subject, :department_id, :ticket_type, :due_by, :frDueBy, :deleted, :display_id
    field :requester do |obj|
      {
          id: obj.requester_id,
          name: obj.requester_name
      }
    end
  end
  view :contract_public_api_index do
    fields :id, :display_id, :contract_id, :contract_type
    field :name, name: :contract_name
    field :status, name: :contract_status
    fields :created_at, :updated_at
  end
  view :asset_public_api_index do
    fields :id, :display_id, :name, :description, :workspace_id
    field :ci_type_id, name: :asset_type_id
    fields :usage_type, :asset_tag, :impact, :deleted
    field :acquisition_date, if: ->(obj, _options) { obj.hardware? }
    field :location do |obj, options|
      obj.location_name unless options[:states].nil? || obj.location.nil?
    end
    field :status do |obj, options|
      obj.hardware? ? options[:states][obj.asset_state] : obj.state if options[:states].present?
    end
  end
  view :device_public_api_index do
    fields :device_id, :name, :type, :first_added
    field :hardware_id, name: :hardware_model_id
  end
  view :part_public_api_index do
    fields :part_id, :serial_no, :count, :first_added
    field :partmodel_id, name: :part_model_id
  end

  view :private_api_assoc_with_po do
    field :display_id, name: :id
    field :name
    field :status do |obj|
      Current.private_api? ? obj.status : obj.status_id
    end
  end

  view :po_association do
    field :display_id, name: :id
    fields :name, :po_number, :workspace_id
    field :status
    field :user_id, name: :created_by
    fields :created_at, :updated_at
  end
end
