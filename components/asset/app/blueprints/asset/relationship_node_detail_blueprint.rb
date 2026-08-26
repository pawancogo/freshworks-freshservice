# frozen_string_literal: true
class Asset::RelationshipNodeDetailBlueprint < ApplicationBlueprint
  view :user_detail do
    fields :name, :email, :avatar_url
    field :time_zone do |user|
      ActiveSupport::TimeZone[user.time_zone]&.to_s
    end
    field :location do |user|
      {
        id: user.location_id,
        name: user.location_name,
      }
    end
    field :reporting_manager do |user|
      {
        id: user.reporting_manager&.id,
        name: user.reporting_manager&.name
      }
    end
  end

  view :agent do
    field :user_id
    include_view :user_detail
    association :groups, blueprint: GroupBlueprint, view: :basic do |agent|
      agent.groups.limit(Asset::RelationshipConstants::MAX_LIST_SIZE_IN_NODE_DETAIL)
    end
  end

  view :requester do
    field :id
    include_view :user_detail
    association :departments, blueprint: Itil::DepartmentBlueprint, view: :basic do |requester|
      requester.departments.limit(Asset::RelationshipConstants::MAX_LIST_SIZE_IN_NODE_DETAIL)
    end
  end

  view :department do
    fields :id, :name, :description
    field :department_head do |department|
      {
        id: department.head_id,
        name: department.head_name
      }
    end
    field :prime_user do |department|
      {
        id: department.prime_user_id,
        name: department.prime_user_name
      }
    end
    association :department_members, blueprint: UserBlueprint, view: :summary do |department|
      department.users.limit(Asset::RelationshipConstants::MAX_LIST_SIZE_IN_NODE_DETAIL)
    end
  end

  view :asset do
    fields :display_id, :name
    field :ci_type_name, name: :asset_type
    field :impact do |asset|
      Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_KEY[asset.impact]
    end
    field :state_name
    field :used_by do |asset|
      {
        id: asset.user_id,
        name: asset.used_by
      }
    end
    field :managed_by do |asset|
      {
        id: asset.agent_id, # This points to agent's user_id.
        name: asset.agent_name
      }
    end
  end
end
