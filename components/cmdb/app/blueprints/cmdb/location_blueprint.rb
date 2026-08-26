class Cmdb::LocationBlueprint < ApplicationBlueprint
	view :associated_skeleton do
	    fields :name, :ancestry, :ancestry_depth, :parent_id
 	end

  # To be used for pushing central specific payload
  view :central_skeleton do
    include_view :skeleton
    fields :user_id, :contact_name, :email, :phone
    field :workspace_id
    field :workspace_name do |location|
      location.workspace_name
    end
    field :workspace_status do |location|
      location.workspace_status
    end
  end

  view :public_api_index do
    include_view :public_api_show
    field :ancestry, if: ->(_obj, _options) { Current.private_api? } do |location, options|
      options[:ancestors_by_location_id][location.id]
    end
  end

  view :public_api_show do
    include_view :basic
    field :name
    field :parent_id, account_mode: :itsm, name: :parent_location_id
    field :primary_contact_id, account_mode: :itsm do |_location|
      nil
    end
    fields :contact_name, :email, :phone
    include_view :address
    fields :created_at, :updated_at
    field :workspace_id
    field :primary, account_mode: :msp do |loc|
      loc.workspace&.workspace_strategy&.location_id == loc.id
    end
  end

  view :address do
    field :address do |location|
      {
        line1: location.address&.address1,
        line2: location.address&.address2,
        city: location.address&.city,
        state: location.address&.state,
        country: location.address&.country,
        zipcode: location.address&.zip,
      }
    end
  end

  view :parent_location_details do
    fields :id, :name
    field :get_path, name: :location_path
  end

  view :location_hierarchy_api do
    include_view :public_api_show
    field :depth, name: :level
  end

  view :config_export do
    fields :name, :email, :contact_name, :phone
    field :parent_location do |location|
      location.parent&.api_name
    end
    include_view :address
  end

  view :config_dependencies do
    association :parent, blueprint: InstanceManagement::EntityDependencyBlueprint
    transform InstanceManagement::DependencyTransformer
  end

  view :choices do
    field :id
    field :name, name: :value do |loc|
      CGI.unescapeHTML(loc.name)
    end
  end

  view :requester_location_filter do
    fields :id, :name
  end

  view :entity_meta_data do
    fields :id, :name
    field :workspace, if: ->(_location, options) { options[:include_workspace_data] } do |location, _options|
      WorkspaceBlueprint.render_as_hash(location.workspace, view: :autocomplete)
    end
  end

  view :autocomplete do
    field :id
    field :name, name: :value
    field :name
    association :workspace, blueprint: ::WorkspaceBlueprint, view: :autocomplete, if: ->(_field_name, _location, options = {}) { options.fetch(:include_workspace, true) }
  end
end
