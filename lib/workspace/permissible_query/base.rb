# frozen_string_literal: true
class Workspace::PermissibleQuery::Base
  attr_accessor :query

  def initialize(user, module_name, privilege)
    @user = user
    @module_name = module_name.to_s
    @privilege = privilege.to_sym
  end

  def self.build(user, module_name, privilege)
    new(user, module_name, privilege).build
  end

  def build
    initialize_query
    ws_gp_by_scp = workspaces_groups_by_scope
    ws_gp_by_scp.each do |scp, scpd|
      next if scpd[:ws].blank?

      scp_cond =
        case scp
        when /all/ then account_condition(scpd[:ws])
        when /group/ then group_condition(scpd[:ws], scpd[:gp])
        when /assigned/ then assigned_condition(scpd[:ws])
        when nil then nil_scope_condition(scpd[:ws])
        end

      accumulate_query(scp_cond)
    end
    returnable_query
  end

  private

  def workspaces_groups_by_scope
    raise NotImplementedError
  end

  def initialize_query
    raise NotImplementedError
  end

  def accumulate_query(cond)
    raise NotImplementedError
  end

  def returnable_query
    raise NotImplementedError
  end

  def account_condition(ws_ids)
    raise NotImplementedError
  end

  def group_condition(ws_ids, gp_ids)
    raise NotImplementedError
  end

  def assigned_condition(ws_ids)
    raise NotImplementedError
  end

  def nil_scope_condition(ws_ids)
    raise(StandardError, "nil scope for privilege=#{@privilege} user_id=#{@user.id} module=#{@module_name}")
  end
end
