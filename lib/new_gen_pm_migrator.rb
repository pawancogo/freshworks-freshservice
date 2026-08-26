# frozen_string_literal: true
class NewGenPmMigrator
  # rubocop:disable Metrics/AbcSize, Metrics/MethodLength
  def migrate(account_ids = [])
    account_ids.each do |account_id|
      begin
        Sharding.select_shard_of(account_id) do
          @current_account = Account.fetch_by_id(account_id).make_current
          initialize_admin_user
          Rails.logger.info("Account with id #{@current_account.id} found! checking eligibility to migrate")
          unless new_gen_pm_eligible?
            Rails.logger.info("Account with id #{@current_account.id} is skipped, reason: not eligible for migration")
            next
          end
          Rails.logger.info("Starting migration for account #{@current_account.id}")
          if @current_account.fr_app.present?
            Rails.logger.info("FR app data #{@current_account.fr_app[:configs]}") # printing to have data handy if revert is required
            response = extend(FreshreleaseConfig).make_api(:unlink_account, @current_account.fr_app[:configs][:inputs][:domain], {}, {}) # unlink
            Rails.logger.info("FR unlink response #{response}")
            if response[:error].present?
              Rails.logger.info("Account with id #{@current_account.id} is skipped, reason: FR unlink error")
              next
            end
            @current_account.fr_app.destroy
            Rails.logger.info("FR account destroyed for account #{@current_account.id}")
          end
          @current_account.features.project.destroy!
          Rails.logger.info("project feature destroyed for account #{@current_account.id}")
          # @current_account.set_data_drop_key(:project) # 30 days retention
          begin
            Thread.current["plan_change_#{@current_account.id}"] = true # required for roles and privileges migration
            @current_account.features.fr_project.create
          ensure
            Thread.current["plan_change_#{@current_account.id}"] = nil if @current_account.present?
          end
          Rails.logger.info("FR project feature added to account #{@current_account.id}")
        end
      ensure
        Account.reset_current_account
        User.reset_current
        Rails.logger.info('Migration completed! see logs for more details')
      end
    end
  end

  def revert_migration(account_ids = [])
    account_ids.each do |account_id|
      begin
        Sharding.select_shard_of(account_id) do
          @current_account = Account.fetch_by_id(account_id).make_current
          initialize_admin_user
          Rails.logger.info("Undo migration for account #{@current_account.id}")
          unless @current_account.fr_app.present? && @current_account.freshid_bundle_id.present?
            Rails.logger.info("Undo migration for account #{@current_account.id} is skipped, reason: account is not on new gen pm")
            next
          end
          @current_account.features.fr_project.destroy
          extend(DropFeatureDataMethods).safe_send(:drop_fr_project_data, @current_account)
          @current_account.features.project.create
          revert_roles # will revert the account roles and user privileges to old one
        end
      ensure
        Account.reset_current_account
        User.reset_current
        Rails.logger.info('Undo migration completed! see logs for more details')
      end
    end
  end

  private

  def new_gen_pm_eligible?
    return !@current_account.features_included?(:fr_project) && @current_account.freshid_org_v2_enabled? &&
        SubscriptionPlan::FR_PROJECT_PLANS.key?(@current_account.subscription.subscription_plan_id)
  end

  def initialize_admin_user
    @current_user = @current_account.account_managers.first.make_current
  end

  def revert_roles
    roles_hash = {'Account Admin' => 'ACCOUNT_ADMINISTRATOR', 'Admin' => 'ADMINISTRATOR', 'SD Supervisor' => 'SUPERVISOR',
                  'SD Agent' => 'AGENT', 'Problem Manager' => 'PROBLEM_MANAGER', 'Change Manager' => 'CHANGE_MANAGER',
                  'Release Manager' => 'RELEASE_MANAGER', 'Configuration Manager' => 'CMDB_ADMIN',
                  'Contract Manager' => 'CONTRACT_MANAGER', 'IT Ops Agent' => 'IT_OPS_AGENT',
                  'Project Manager' => 'PROJECT_MANAGER', 'Project Member' => 'PROJECT_MEMBER',
                  'Procurement Manager' => 'PROCUREMENT_MANAGER'}
    @current_account.roles.where('`default` = true and name in (?)', roles_hash.keys).each do |role|
      role_params = {privilege_list: Helpdesk::Roles.const_get(roles_hash[role.name])}
      RoleUpdateService.new({role_params: role_params, role_obj: role}).call
    end
  end
  # rubocop:enable Metrics/AbcSize, Metrics/MethodLength
end

# Please notify customer that, If they have old FreshRelease that will be unlinked.
# Before migration check if freshrelease is installed or not. if yes, then keep a note fr api key for admin user. It would be required for relinking.
# Note: FR data will be printed in logs

# Example of usage
# NewGenPmMigrator.new.migrate([1,2,3]) # params -> [account ids]

# second param is in revert migration is just for linking old fr. If not passed linking will be skipped.
# NewGenPmMigrator.new.revert_migration([1,2],{1 => {subdomain: "val", api_key: "val"}, 2 => {subdomain: "val", api_key: "val"}})
