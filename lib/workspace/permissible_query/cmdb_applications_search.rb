# frozen_string_literal: true
class Workspace::PermissibleQuery::CmdbApplicationsSearch < Workspace::PermissibleQuery::Base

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
    @query = nil
  end

  def accumulate_query(cond)
    @query ? @query.f_or(cond) : (@query = cond)
  end

  def returnable_query
    @query || Search::Fql.create_from_query('')
  end

  def account_condition(ws_ids)
    Search::Fql.new('workspace_id', ws_ids).parenthesize
  end
end
