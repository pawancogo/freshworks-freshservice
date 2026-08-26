# frozen_string_literal: true

class RoleUpdate < BaseWorker
  include Cache::Memcache::User
  # Moving it to a different queue since export_agents queue is already used in other workers which causes frequent pile up
  sidekiq_options queue: :role_update, retry: 3
  attr_reader :account, :args

  def perform(args)
    @args = args.symbolize_keys!
    @account = Account.current
    update_user_privileges_and_scopes
  end

  private

  def update_user_privileges_and_scopes
    role = account.roles.find(args[:role_id])
    return unless role
    role.users_with_agents.find_in_batches(batch_size: 300) do |user_batch|
      user_batch.each do |user|
        update_role_for_user(user, role)
        user.clear_privilege_group_cache
      end
    end
  ensure
    role.clear_agent_list_cache
  end

  # rubocop:disable Metrics/AbcSize
  def update_role_for_user(user, role)
    begin
      ActiveRecord::Base.transaction do
        if args[:privileges_changed]
          if user.agent?
            agent_scope_changes = user.agent.matching_scopes_adv
            user.instance_variable_set('@agent_scope_changes', agent_scope_changes)
            agent_groups = user.agent_groups
            role_group_ids = user.user_roles.select { |user_role| user_role.role_id == role.id }.map(&:group_id)
            agent_groups.each do |agent_group|
              next unless role_group_ids.include?(agent_group.group_id)
              group_roles = user.user_roles.select { |user_role| user_role.group_id == agent_group.group_id }.map(&:role)
              priv = user.union_privileges(group_roles)
              agent_group.update_column(:privileges, priv.to_s) if agent_group.privileges != priv.to_s
            end
          end
          role_workspace_ids = user.user_roles.select { |user_role| user_role.role_id == role.id }.map(&:workspace_id)
          is_user_update = false
          user.workspace_privileges.where(workspace_id: role_workspace_ids).each do |workspace_priv|
            old_workspace_priv = workspace_priv.abilities
            workspace_priv.save
            is_user_update = check_workspace_privilege(workspace_priv.abilities, old_workspace_priv, [:manage_account]) unless is_user_update
          end
          if is_user_update
            Rails.logger.info "[FV-USER-UPDATE]: Analytics :manage_account privilege update for user_id: #{user.id} and role_id: #{role.id}"
            SidekiqWorker.enqueue(Itil::AnalyticReports::UserUpdate, { updated_user: user.id })
          end
        end
      end
    rescue => e
      Rails.logger.info "ROLE_UPDATE failed for account_id #{Account.current.id} user_id #{user.id} due to : #{e.message}"
      NewRelic::Agent.notice_error(e)
    end
  end
  # rubocop:enable Metrics/AbcSize

  def check_workspace_privilege(workspace_priv, old_workspace_priv, privilege_array)
    priv_add = workspace_priv - old_workspace_priv
    priv_remove = old_workspace_priv - workspace_priv
    (priv_add & privilege_array).present? || (priv_remove & privilege_array).present?
  end
end
