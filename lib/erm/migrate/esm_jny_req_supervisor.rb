# frozen_string_literal: true

module Erm
  module Migrate
    class EsmJnyReqSupervisor
      include RolesConcern

      def self.post_execute!(args = {})
        new.post_execute!(args)
      end

      def post_execute!(args = {})
        Rails.logger.info("Starting Journey Request Supervisor ERM migration for account #{Account.current.id}")

        begin
          # Ensure the account has journeys feature enabled
          unless Account.current.features_included?(:journeys)
            Rails.logger.info("Account #{Account.current.id} does not have journeys feature enabled, skipping migration")
            return true
          end

          # Create Journey Request Supervisor role if it doesn't exist
          journey_supervisor_role = ensure_journey_supervisor_role_exists

          if journey_supervisor_role
            # Replace Journey Request Owner with Journey Request Supervisor for Account Admins
            # Track which users got role replacements for sandbox sync
            tracked_role_replacements = replace_journey_owner_with_supervisor(journey_supervisor_role)

            # Also migrate sandbox account if it exists
            migrate_sandbox_account(journey_supervisor_role, tracked_role_replacements)

            # Update privileges for all users added to this role in analytics
            journey_supervisor_role.send(:analytics_role_update)

            Rails.logger.info("Successfully completed Journey Request Supervisor migration for account #{Account.current.id}")
          else
            Rails.logger.error("Failed to create Journey Request Supervisor role for account #{Account.current.id}")
          end

          true
        rescue => e
          Rails.logger.error("Journey Request Supervisor ERM migration failed for account #{Account.current.id}: #{e.message}")
          Rails.logger.error(e.backtrace.join("\n"))
          false
        end
      end

      private

      def ensure_journey_supervisor_role_exists
        journey_supervisor_role = Role.find_by(name: Itil::RolesConstants::JOURNEY_REQ_SUPERVISOR)

        if journey_supervisor_role.nil?
          Rails.logger.info("Creating Journey Request Supervisor role for account #{Account.current.id}")

          # Find the role configuration from JOURNEY_ROLES
          supervisor_role_config = Helpdesk::Roles::JOURNEY_ROLES.find { |role| role[0] == Itil::RolesConstants::JOURNEY_REQ_SUPERVISOR }

          raise "Journey Request Supervisor role configuration not found" unless supervisor_role_config

          journey_supervisor_role = create_role_with_report_privileges(supervisor_role_config, true)
          Rails.logger.info("Successfully created Journey Request Supervisor role for account #{Account.current.id}")
        else
          Rails.logger.info("Journey Request Supervisor role already exists for account #{Account.current.id}")
        end

        journey_supervisor_role
      end

      def replace_journey_owner_with_supervisor(journey_supervisor_role)
        # Fetch required roles in single query
        roles = Role.where(name: ['Account Admin', Itil::RolesConstants::JOURNEY_REQ_OWNER]).index_by(&:name)
        account_admin_role = roles['Account Admin']
        journey_owner_role = roles[Itil::RolesConstants::JOURNEY_REQ_OWNER]

        unless account_admin_role && journey_owner_role
          Rails.logger.warn("Required roles not found in account #{Account.current.id}")
          return {}
        end

        # Get Account Admin users
        account_admin_users = User.joins(:user_roles)
                                  .where(user_roles: { role_id: account_admin_role.id })
                                  .where(account_id: Account.current.id)
                                  .where(active: true, deleted: false)

        if account_admin_users.count == 0
          Rails.logger.info("No Account Admin users found for account #{Account.current.id}")
          return {}
        end

        account_admin_users.first.make_current if User.current.blank?

        # Bulk fetch: Get all user IDs and their Journey Owner workspaces
        account_admin_user_ids = account_admin_users.ids

        # Fetch all users who have Journey Owner role among Account Admins
        users_with_journey_owner = User.joins(:user_roles)
                                       .where(id: account_admin_user_ids)
                                       .where(user_roles: { role_id: journey_owner_role.id })
                                       .distinct
                                       .ids

        # Bulk fetch: Get all workspace mappings for users with Journey Owner role (include api_name for sandbox sync)
        user_workspace_mappings = UserRole.joins("INNER JOIN workspaces ON user_roles.workspace_id = workspaces.display_id AND workspaces.account_id = user_roles.account_id")
                                          .where(user_id: users_with_journey_owner, role_id: journey_owner_role.id)
                                          .where("workspaces.created_by = user_roles.user_id")
                                          .pluck(:user_id, :workspace_id, "workspaces.api_name")
                                          .group_by(&:first) # user_id_1 => [[user_id_1, workspace_id_1, api_name_1], [user_id_1, workspace_id_2, api_name_2]]
                                          .transform_values { |values| values.map { |v| { id: v[1], api_name: v[2] } } } # user_id_1 => [{id: workspace_id_1, api_name: api_name_1}, {id: workspace_id_2, api_name: api_name_2}]

        users_processed, roles_replaced, tracked_replacements = process_users(account_admin_users, users_with_journey_owner, user_workspace_mappings, journey_owner_role, journey_supervisor_role)

        Rails.logger.info("Migration completed for account #{Account.current.id}: #{users_processed} users processed, #{roles_replaced} roles replaced")

        # Return tracking data for sandbox sync
        tracked_replacements
      end

      def process_users(account_admin_users, users_with_journey_owner, user_workspace_mappings, journey_owner_role, journey_supervisor_role)
        users_processed = 0
        roles_replaced = 0
        tracked_replacements = {} # Track user_id => [workspace_ids] for sandbox sync

        account_admin_users.each do |user|
          # Check if user has Journey Owner role (from bulk fetch)
          has_journey_owner = users_with_journey_owner.include?(user.id)

          if has_journey_owner
            # Get workspaces where user has Journey Owner role AND created the workspace
            journey_owner_workspaces = user_workspace_mappings[user.id] || []

            if journey_owner_workspaces.any?
              workspace_ids = journey_owner_workspaces.map { |ws| ws[:id] }
              workspace_api_names = journey_owner_workspaces.map { |ws| ws[:api_name] }

              Rails.logger.info("Upgrading user #{user.id}: Journey Owner → Journey Supervisor in created workspaces (#{workspace_ids.join(', ')})")

              # Add Journey Request Supervisor role to SAME created workspaces FIRST (safer)
              workspace_ids.each do |workspace_id|
                UserRole.find_or_create_by!(
                  user_id: user.id,
                  role_id: journey_supervisor_role.id,
                  account_id: Account.current.id,
                  workspace_id: workspace_id
                )
              end

              # Remove Journey Request Owner role ONLY from workspaces the user created (after adding new role)
              user.user_roles.where(role_id: journey_owner_role.id, workspace_id: workspace_ids).destroy_all

              # Reload workspace privileges to reflect the role changes
              user.workspace_privileges.reload

              user.workspace_privileges.each do |workspace_privilege|
                # Capture old state before recalculating
                workspace_privilege.populate_matching_scopes
                # Recalculate privileges and scopes based on new roles
                workspace_privilege.save
              end

              # Explicitly trigger analytics update to publish workspace privileges to central
              SidekiqWorker.enqueue(Itil::AnalyticReports::UserUpdate, { updated_user: user.id, user_id: User.current.id, user_email: User.current.email })

              # Track this replacement for sandbox sync (use api_name for both user and workspaces)
              tracked_replacements[user.api_name] = workspace_api_names

              roles_replaced += workspace_ids.size
              users_processed += 1
            else
              Rails.logger.info("User #{user.id} has Journey Owner role but didn't create any workspaces - no upgrade needed")
            end
          end
        end

        [users_processed, roles_replaced, tracked_replacements]
      end

      def migrate_sandbox_account(journey_supervisor_role, tracked_role_replacements)
        return unless Account.current.instance_management_enabled?

        cloned_account_list = Account.current.cloned_instances.other_active_instances.pluck(:cloned_account_id)
        Rails.logger.info('No sandbox accounts found for migration') and return if cloned_account_list.blank?

        Rails.logger.info("Found #{cloned_account_list.count} sandbox account(s) to migrate")
        Rails.logger.info("Tracked role replacements from production: #{tracked_role_replacements}")

        cloned_account_list.each do |sandbox_account_id|
          Rails.logger.info("Migrating sandbox account #{sandbox_account_id}")

          begin
            ::InstanceManagement::Helper::SwitchAccount.switch_account_and_run(sandbox_account_id) do
              # Set system user as current user for sandbox operations
              system_user = Account.current.system_user_from_cache
              system_user.make_current if system_user

              # Run the same migration logic as production account
              sb_supervisor_role = ensure_journey_supervisor_role_exists
              if sb_supervisor_role
                # Ensure the sandbox role has the same api_name as production role
                if sb_supervisor_role.api_name != journey_supervisor_role.api_name
                  sb_supervisor_role.update!(api_name: journey_supervisor_role.api_name)
                  Rails.logger.info("Updated sandbox role api_name to match production: #{journey_supervisor_role.api_name}")
                end

                # Skip general migration logic in sandbox (workspace creators are different)
                # Only sync specific role replacements tracked from production
                sync_tracked_role_replacements(sb_supervisor_role, tracked_role_replacements)

                Rails.logger.info("Successfully migrated sandbox account #{sandbox_account_id}")
              else
                Rails.logger.error("Failed to create Journey Request Supervisor role in sandbox account #{sandbox_account_id}")
              end
            end
          rescue => e
            Rails.logger.error("Failed to migrate sandbox account #{sandbox_account_id}: #{e.message}")
            Rails.logger.error("Backtrace:\n#{e.backtrace.join("\n")}")
          end
        end
      end

      def sync_tracked_role_replacements(sb_supervisor_role, tracked_role_replacements)
        return if tracked_role_replacements.empty?

        Rails.logger.info("Syncing tracked role replacements from production to sandbox")

        # Get Journey Owner role in sandbox
        sb_owner_role = Role.find_by(name: Itil::RolesConstants::JOURNEY_REQ_OWNER)
        unless sb_owner_role
          Rails.logger.warn("Journey Request Owner role not found in sandbox - skipping tracked sync")
          return
        end

        synced_users = 0
        synced_roles = 0

        tracked_role_replacements.each do |user_api_name, workspace_api_names|
          # Check if user exists in sandbox (by api_name)
          sb_user = User.find_by(api_name: user_api_name, account_id: Account.current.id)
          unless sb_user
            Rails.logger.debug("User with api_name #{user_api_name} not found in sandbox - skipping")
            next
          end

          Rails.logger.info("Syncing tracked replacements for user #{sb_user.id} (api_name: #{user_api_name}) in workspaces (#{workspace_api_names.join(', ')})")

          workspace_api_names.each do |workspace_api_name|
            # Check if workspace exists in sandbox (by api_name)
            sb_workspace = Workspace.find_by(api_name: workspace_api_name, account_id: Account.current.id)
            unless sb_workspace
              Rails.logger.debug("Workspace with api_name #{workspace_api_name} not found in sandbox - skipping")
              next
            end

            # Add Journey Request Supervisor role if not already present
            UserRole.find_or_create_by!(
              user_id: sb_user.id,
              role_id: sb_supervisor_role.id,
              account_id: Account.current.id,
              workspace_id: sb_workspace.display_id
            )

            # Remove Journey Request Owner role if present
            existing_owner_role = UserRole.find_by(
              user_id: sb_user.id,
              role_id: sb_owner_role.id,
              account_id: Account.current.id,
              workspace_id: sb_workspace.display_id
            )

            if existing_owner_role
              existing_owner_role.destroy
              synced_roles += 1
            end
          end

          synced_users += 1
        end

        Rails.logger.info("Synced tracked replacements: #{synced_users} users, #{synced_roles} roles replaced")
      end
    end
  end
end
