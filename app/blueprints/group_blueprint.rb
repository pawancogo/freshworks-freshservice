class GroupBlueprint < ApplicationBlueprint
  view :basic do
    field :name
    association :business_calendar, blueprint: BusinessCalendarBlueprint, view: :public_api, default: nil, if: ->(_field_name, _options) { _options[:include]&.include?('business_calendar') }
  end

  view :skeleton do
    field :business_calendar_id, name: :business_hours_id
    field :ticket_assign_type?, name: :auto_ticket_assign
    field :business_function
    field :observer_notification, if: ->(_field_name, _user, _options) { Account.current.agent_assignability_enabled? }
    field :restricted
    field :approval_required
    field :workspace_id
  end

  view :central_heavy_fields do
    fields :description, :escalate_to
    field :assign_time, name: :unassigned_for
  end

  view :central_associations do
    association :business_calendar, blueprint: BusinessCalendarBlueprint, view: :associated_skeleton
    association :workspace, blueprint: WorkspaceBlueprint, view: :workspace_association
  end

  view :service_bot do
    fields :id, :name
    field :agent_ids
  end

  view :dropdown do
    field :id
    field :name, name: :text
  end

  view :leader_groups do
    include_view :dropdown
    field(:group_edit_url) { |group| Rails.application.routes.url_helpers.edit_workspaces_agent_group_path(id: group.id, workspace_id: group.workspace_id) }
  end

  view :ember_bootstrap do
    include_view :service_bot
    field :ticket_assign_type?, name: :auto_ticket_assign
    field :ocs_schedule_id, if: ->(_field_name, _user, options) { options[:oncall_enabled] }
    field(:agent_ids) { |obj| obj.agent_groups.map(&:user_id) }
    field :restricted, if: ->(_field_name, _user, _options) { Account.current.secret_groups_enabled? }
    field :workspace_id
  end

  view :api_v2 do
    field :id
    field(:name) { |group| CGI.unescapeHTML(group.name) }
    fields :description, :escalate_to
    field(:unassigned_for) { |group| GroupConstants::UNASSIGNED_FOR_MAP.key(group.assign_time) }
    field :business_calendar_id, name: :business_hours_id
    fields :created_at, :updated_at
    field :ticket_assign_type?, name: :auto_ticket_assign, if: ->(_field_name, _user, _options) { Account.current.features_included?(:round_robin) }
    field :restricted, if: ->(_field_name, _user, _options) { Account.current.secret_groups_enabled? }
    field :approval_required, if: -> (_field_name, _user, _options) { Account.current.secret_groups_enabled? }
    field :ocs_schedule_id, if: ->(_field_name, _user, _options) { Account.current.features_included?(:oncall_scheduling) }
    field :workspace_id
    transform AgentMemberObserverTransformer
    transform PendingApprovalTransformer
    field :workspace_id
  end

  view :group_list do
    field :id
    field(:name) { |group| CGI.unescapeHTML(group.name) }
    field :restricted, if: ->(_field_name, _user, _options) { Account.current.secret_groups_enabled? }
    field :approval_required, if: ->(_field_name, _user, _options) { Account.current.secret_groups_enabled? }

  end

  view :config_export do
    fields :name, :description, :email_on_assign, :assign_time, :ticket_assign_type, :type, :observer_notification, :restricted, :approval_required, :business_function
    field(:escalate_to) { |group| group.escalate&.api_name }
    field(:business_calendar) { |group|  group.business_calendar&.api_name  }
    association :agent_groups, blueprint: AgentGroupBlueprint, view: :export
  end

  view :config_dependencies do
    association :escalate, blueprint: InstanceManagement::EntityDependencyBlueprint do |group, _options|
      group.escalate&.im_dependency_root
    end
    association :agent_groups, blueprint: AgentGroupBlueprint, view: :config_dependencies
    association :business_calendar, blueprint: InstanceManagement::EntityDependencyBlueprint
    transform InstanceManagement::DependencyTransformer
  end

  view :private_api do
    include_view :basic
    field :workspace_id
    field :iris_agent_ids, if: ->(_field_name, _options) { _options[:include]&.include?('iris_agent_ids') }
    field :members_count, if: ->(_field_name, _options) { _options[:include]&.include?('members_count') } do |group|
      group.members_count_from_cache
    end
  end

  view :entity_meta_data do
    fields :id, :name
    field :type, if: ->(_agent_group, options) { options[:type] } do |_agent_group, options|
      options[:type]
    end
  end

  view :workflow_evaluator_view do
    fields :id, :name
  end
end
