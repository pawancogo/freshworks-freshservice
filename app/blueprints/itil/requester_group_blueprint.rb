# frozen_string_literal: true
class Itil::RequesterGroupBlueprint < ApplicationBlueprint
  view :basic do
    field :name
  end

  view :public_api do
    excludes :created_at, :updated_at
    fields :name, :description, :workspace_id
    field :manual_addition, name: :type do |obj|
      obj.manual_addition ? RequesterGroupConstants::REQUESTER_GROUP_TYPES[:manual] : RequesterGroupConstants::REQUESTER_GROUP_TYPES[:condition]
    end
    field :members_count, if: ->(_field_name, _options) { _options[:include]&.include?('members_count') } do |requester_group|
      requester_group.members_count_from_cache
    end
  end

  view :config_export do
  	fields :name, :description, :manual_addition
		transform Itil::RequesterGroupFilterTransformer
	end

  view :config_dependencies do
    field :dependencies, if: ->(object, _options) { object.filter_data[:filters].present? } do |requester_group, _options|
      Itil::RequesterGroupFilterTransformer.new.transform_dependency(requester_group.attributes.with_indifferent_access, requester_group)
    end

    transform InstanceManagement::DependencyTransformer
  end

	view :central_skeleton do
		fields :name, :workspace_id
	end

  view :autocomplete do
    field :id
    field :name, name: :value
    association :workspace, blueprint: ::WorkspaceBlueprint, view: :autocomplete, if: ->(_field_name, _requester_group, options = {}) { options.fetch(:include_workspace, true) }
  end

  view :entity_meta_data do
    fields :id, :name, :workspace_id
    field :type, if: ->(_requester_group, options) { options[:type] } do |_requester_group, options|
      options[:type]
    end
    field :email, if: ->(_requester_group, options) { options[:include_requester_email] } do |requester_group, _options|
      requester_group.requesters.collect(&:email)
    end
    field :workspace, if: ->(_req_group, options) { options[:include_workspace_data] } do |requester_group, _options|
      WorkspaceBlueprint.render_as_hash(requester_group.workspace, view: :autocomplete)
    end
  end
end
