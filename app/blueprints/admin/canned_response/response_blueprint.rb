# frozen_string_literal: true
class Admin::CannedResponse::ResponseBlueprint < ApplicationBlueprint
  view :central_skeleton do
    fields :title, :workspace_id
    field :access_type do |obj|
      obj.helpdesk_accessible.access_type
    end
    field :access_type_hash do |obj|
      {id: obj.helpdesk_accessible.access_type, name: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TYPE[obj.helpdesk_accessible.access_type]}
    end
  end

  view :central_associations do
    association :folder, blueprint: Admin::CannedResponse::FolderBlueprint, view: :associated_skeleton
  end

  view :central_heavy_fields do
    fields :content, :content_html
    field :user_accesses do |obj|
      obj.helpdesk_accessible.user_access_type? ? obj.helpdesk_accessible.user_ids : []
    end
    field :group_accesses do |obj|
      obj.helpdesk_accessible.group_access_type? ? obj.helpdesk_accessible.group_ids : []
    end
  end
end
