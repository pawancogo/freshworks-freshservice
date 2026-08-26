# frozen_string_literal: true
class ScenarioAutomationBlueprint < ApplicationBlueprint
  view :skeleton do
    fields :name, :rule_type, :active, :workspace_id, :description
  end

  # To be used for pushing central specific payload
  view :central_heavy_fields do
    field :access_type do |obj|
      obj.helpdesk_accessible.access_type
    end
    field :user_accesses do |obj|
      obj.helpdesk_accessible.user_access_type? ? obj.helpdesk_accessible.user_ids : []
    end
    field :group_accesses do |obj|
      obj.helpdesk_accessible.group_access_type? ? obj.helpdesk_accessible.group_ids : []
    end
  end
end
