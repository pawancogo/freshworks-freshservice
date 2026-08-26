#frozen_string_literal: true
class Asset::RequestBlueprint < ApplicationBlueprint
	view :associated_skeleton do
		field :request_type do |obj|
			obj.requestable_type.demodulize
		end
		field :request_id do |obj|
			obj.requestable.human_display_id
		end
		field :request_details do |obj|
			obj.requestable.subject
		end
		field :request_status do |obj, args|
			args[:ticket_pcr_status][obj.requestable_type][obj.requestable.status]
		end
		field :workspace_id do |obj|
			obj.requestable.workspace_id
		end
	end

  view :associated_request do
    fields :id
  end

  view :associated_cis do
    include_view :associated_request
    field :quantity
    field :ticket_id do |obj|
      obj.requestable_type.eql?("Catalog::RequestedItem") ? (obj.requestable.service_request&.display_id || obj.requestable.archived_service_request&.display_id) : obj.requestable.display_id
    end
    field(:asset_type) { |_obj| 'catalog_item' }
    association :item, blueprint: Asset::ConfigItemBlueprint, view: :associated_config_item, name: :config_item
  end

  view :associated_config_items do
    field :id
    association :item, blueprint: Asset::ConfigItemBlueprint, view: :associated_config_item, name: :config_item
    transform Itil::RequestTransformer
  end

  view :associated_impacted_services do
    field :id
    association :item, blueprint: Asset::ConfigItemBlueprint, view: :impacted_services, name: :service
  end

  view :associated_apps do
    include_view :associated_request
    field :ticket_id do |obj|
      obj.requestable_type.eql?("Catalog::RequestedItem") ? (obj.requestable.service_request&.display_id || obj.requestable.archived_service_request&.display_id) : obj.requestable.display_id
    end
    field(:asset_type) { |_obj| 'cmdb_application' }
    association :item, blueprint: Software::ApplicationBlueprint, view: :associated_asset_item, name: :application
  end

	view :unresolved_tickets do
		fields :id, :subject, :human_display_id, :created_at, :updated_at, :due_by
		field :requester_id do |obj|
			obj.requester.id
		end
		field :requester_name do |obj|
			obj.requester.name
		end
	end

	view :unresolved_problems do
		fields :id, :subject, :human_display_id, :created_at, :updated_at
		field :requester_id do |obj|
			obj.requester.id
		end
		field :requester_name do |obj|
			obj.requester.name
		end
	end

	view :unresolved_changes do
		fields :id, :subject, :human_display_id, :planned_start_date, :planned_end_date, :updated_at
		field :requester_id do |obj|
			obj.requester.id
		end
		field :requester_name do |obj|
			obj.requester.name
		end
		field :change_type do |obj|
			obj.change_type_name
		end
	end

	view :unresolved_releases do
		fields :id, :subject, :human_display_id, :work_start_date, :work_end_date, :updated_at
		field :requester_id do |obj|
			obj.requester.id
		end
		field :requester_name do |obj|
			obj.requester.name
		end
		field :release_type do |obj|
			obj.rel_type_name
		end
	end
end
