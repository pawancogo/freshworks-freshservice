# frozen_string_literal: true
class Admin::CannedResponseBlueprint < ApplicationBlueprint
  view :basic do
    fields :title, :folder_id
    field :workspace_id, account_mode: :itsm
    field :workspace_ids, account_mode: :msp do |obj|
      Array(obj.workspace_id)
    end
    association :workspace, blueprint: WorkspaceBlueprint, view: :autocomplete, name: :workspaces, account_mode: :msp, if: -> (_obj, _options) { Current.private_api? } do |obj|
      Array(obj.workspace)
    end
  end

  view :public_index do
    include_view :basic
    fields :content, :content_html, :created_at, :updated_at
  end

  view :public_show do
    field :id
    include_view :basic
    fields :content, :content_html, :created_at, :updated_at
    association :attachments_sharable, blueprint: Helpdesk::AttachmentBlueprint, view: :association_summary, name: :attachments
  end

  view :insert_to_ticket do
    include_view :basic
    field :validation_errors?, name: :has_validation_errors
  end
end
