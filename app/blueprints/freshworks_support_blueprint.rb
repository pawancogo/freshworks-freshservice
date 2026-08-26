# frozen_string_literal: true
class FreshworksSupportBlueprint < ApplicationBlueprint
  view :skeleton do
    fields :access_end_date, :active, :account_wide_role_ids, :created_by, :updated_by
    field :workspace_ids, if: -> (_obj, _options) { Workspace.multi_workspace_mode? }
    field :workspace_wide_role_ids, if: -> (_obj, _options) { Workspace.multi_workspace_mode? }
  end

  view :central_skeleton do
    fields :id, :access_end_date, :active, :account_wide_role_ids, :created_by, :updated_by, :created_at, :updated_at
    field :workspace_ids, if: -> (_obj, _options) { Workspace.multi_workspace_mode? }
    field :workspace_wide_role_ids, if: -> (_obj, _options) { Workspace.multi_workspace_mode? }
  end
end
