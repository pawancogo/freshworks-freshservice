# frozen_string_literal: true
class Admin::CrFolderBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    field :display_name, name: :name
    field :type do |obj|
      Admin::CannedResponses::Folder::FOLDER_NAMES_BY_TYPE[obj.folder_type]
    end
    field :responses_count do |obj|
      obj.visible_responses_count
    end
    field :workspace_id, account_mode: :itsm
    field :workspace_ids, account_mode: :msp do |obj|
      Array(obj.workspace_id)
    end
  end

  view :public_index do
    include_view :associated_skeleton
  end

  view :public_show do
    include_view :associated_skeleton
  end
end
