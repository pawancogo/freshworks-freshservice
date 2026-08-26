# frozen_string_literal: true
class LogoutUsersWorker < BaseWorker
  sidekiq_options queue: :logout_users, retry: 2

  def perform(args)
    users = fetch_users(args)
    users.find_each(batch_size: 500) do |user|
      logout_user(user)
    end
  end

  private

  def logout_user(user)
    user.reset_persistence_token!
  end

  def fetch_users(args)
    case args[:event_type]
    when Client::EVENT_TYPE[:email_domains_updated]
      fetch_users_for_email_domain_case(args)
    when Client::EVENT_TYPE[:portal_mapping_updated]
      fetch_users_for_portal_mapping_case(args)
    when Client::EVENT_TYPE[:client_deactivated]
      fetch_users_for_client(args)
    end
  end

  def fetch_users_for_client(args)
    workspace = Account.current.workspaces.find_by(id: args[:workspace_id])

    workspace.associated_users
  end

  def fetch_users_for_email_domain_case(args)
    workspace = Account.current.workspaces.find_by(id: args[:workspace_id])
    domains = workspace.email_domains

    return workspace.associated_users.none if domains.blank?
    # Fetch users whose emails do not match the domains list
    unmatched_conditions = domains.map { |_domain| 'email NOT LIKE ?' }.join(' AND ')
    unmatched_values = domains.map { |domain| "%@#{domain}" }

    workspace.associated_users.where(unmatched_conditions, *unmatched_values)
  end

  def fetch_users_for_portal_mapping_case(args)
    workspace_display_ids = args[:workspace_display_ids] || get_display_ids_from_workspace_ids(args[:workspace_ids])
    Account.current.users.joins(:workspace_users).where(workspace_users: { workspace_id: workspace_display_ids })
  end

  def get_display_ids_from_workspace_ids(workspace_ids)
    return [] if workspace_ids.blank?
    workspaces = Account.current.workspaces_from_cache_by_display_ids

    display_ids = workspaces.select { |_display_id, workspace| workspace_ids.include?(workspace[:id]) }
                            .keys # Fetch display IDs of matching client IDs

    Rails.logger.info("Matching Workspace Display IDs: #{display_ids.inspect}") # Log the matching display IDs
    display_ids
  end
end
