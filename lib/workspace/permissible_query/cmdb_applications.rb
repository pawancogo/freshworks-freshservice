# frozen_string_literal: true
class Workspace::PermissibleQuery::CmdbApplications < Workspace::PermissibleQuery::Base

  def initialize(user)
    super(user, :software, :view_ci)
  end

  def self.build(user)
    new(user).build
  end

  private

  def workspaces_groups_by_scope
    {
      all: {
        ws: @user.privileged_workspace_from_cache[@privilege] || []
      }
    }
  end

  def initialize_query
    @query = []
  end

  def accumulate_query(cond)
    @query.push(ActiveRecord::Base.send(:sanitize_sql_array, cond))
  end

  def returnable_query
    @query.join(' OR ')
  end

  def account_condition(ws_ids)
    query = '(workspace_id in (?))'
    [query, ws_ids]
  end
end
