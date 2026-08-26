# frozen_string_literal: true
class Export::Project::NewGenProjectDataMigrator
  include Export::Project::Constants
  include Export::Project::CsvUtil
  include Export::Project::S3Util

  def initialize(migration_version = nil, skip_fs_pm_data_export = false)
    @migration_version = migration_version&.to_f
    @skip_fs_pm_data_export = skip_fs_pm_data_export.to_s.to_bool
    @fr_synced_user_emails = []
    @role_id_map = {}
  end

  # rubocop:disable Metrics/AbcSize
  def migrate(account_ids)
    return unless account_ids.present? || account_ids.is_a?(Array)
    account_ids.each do |account_id|
      begin
        Sharding.select_shard_of(account_id) do
          set_migration_flag
          DevNotification.publish(SNS_TOPIC, "Migration started for #{Account.current.full_domain}",
                                  "Migration for account, with below details, has been started:\nAccount id: #{Account.current.id}\nDomain: #{Account.current.full_domain}\nPOD: #{PodConfig['CURRENT_POD']}")
          account = Account.fetch_by_id(account_id)
          sleep_time_val = BaseRedis.get_key('PROJECT_MIGRATION_SLEEP_TIME')
          sleep_time = (sleep_time_val && sleep_time_val.to_i > 0) ? sleep_time_val.to_i : 10
          if @migration_version.blank? || @migration_version == 2
            NewGenPmMigrator.new.migrate([account_id])
            sleep(sleep_time.seconds) # wait for new_gen_pm to be added
            account.make_current
          else
            account.make_current
            account.remove_feature(:project)
            account.add_feature(:fr_project)
            sleep(sleep_time.seconds)
          end
          account.clear_cache
          account.reload
          export_metadata = export_account_project_data if old_gen_pm_data_exists? && !@skip_fs_pm_data_export
          notify_fr(export_metadata)
        end
      rescue => e
        Account.fetch_by_id(account_id).make_current if Account.current.blank?
        Rails.logger.error("There are some errors during project data export, reason: #{e.inspect}")
        DevNotification.publish(SNS_TOPIC, "Migration for #{Account.current.full_domain} failed",
                                "There are some errors during export,\n reason:\n #{e.inspect}")
        rescue_clean_up(true)
      ensure
        export_clean_up
      end
    end
  end

  def perform_post_migration(account_ids, params)
    return unless account_ids.present? || account_ids.is_a?(Array)
    raise StandardError.new('Migration at freshrelease was unsuccessful') unless params[:was_fr_migration_success] || params[:projects].present?
    association_params = params[:projects]
    account_ids.each do |account_id|
      Sharding.select_shard_of(account_id) do
        begin
          Account.fetch_by_id(account_id).make_current
          update_fr_account_info(params[:fr_account_id]) if Account.current.fr_app.present? && Account.current.fr_app.configs&.dig(:inputs)&.dig(:fr_account_id).blank?
          if params[:s3_fr_users_path].present?
            seed_project_roles
            update_fs_roles_and_privileges
            fr_user_list = fr_user_list(params[:s3_fr_users_path])
            sync_fr_users(fr_user_list)
          end
          unset_migration_flag if update_associations(association_params)
          DevNotification.publish(SNS_TOPIC, "#{Account.current.full_domain} has been migrated",
                                  "Account with below details has been migrated\nAccount id: #{Account.current.id}\nDomain: #{Account.current.full_domain}\nPOD: #{PodConfig['CURRENT_POD']}\nNew users synced: #{@fr_synced_user_emails}")
        rescue => e
          Account.fetch_by_id(account_id).make_current if Account.current.blank?
          Rails.logger.error("Unable to update integrated resources, acc: #{Account.current.id} params: #{params} ,error: #{e.inspect}")
          DevNotification.publish(SNS_TOPIC, "Attention required!! Migration for #{Account.current.full_domain}",
                                  "Unable to update integrated resources\nparams: #{params}\nfr details: #{Account.current.fr_app&.inspect}\nerror #{e.inspect}\n")
          rescue_clean_up(false)
        ensure
          Account.reset_current
        end
      end
    end
  rescue => e
    Rails.logger.error("Post migration failed, got error from freshrelease, acc: #{Account.current.id} params: #{params} ,error: #{e.inspect}")
    DevNotification.publish(SNS_TOPIC, "Attention required!! Migration for #{Account.current.full_domain}",
                            "Post migration failed, got error from freshrelease\nparams: #{params}\nfr details: #{Account.current.fr_app&.inspect}\nerror #{e.inspect}\n")
    rescue_clean_up
  end

  private

  def generate_csv_path(file_name)
    @temp_account_folder ||= "#{Rails.root}/tmp/export/#{SecureRandom.uuid}"
    unless Dir.exist?(@temp_account_folder)
      FileUtils.mkdir_p(@temp_account_folder)
    end
    "#{@temp_account_folder}/#{file_name}.csv"
  end

  def export_account_project_data
    export_metadata = {}
    acc_id = Account.current.id
    base_s3_key = S3_ACCOUNT_PM_FOLDER % { account_id: acc_id }
    export_metadata[ENTITY_S3_URLS_PARENT_KEY] = base_s3_key
    export_metadata[ENTITY_ROW_COUNT_PARENT_KEY] = {}
    EXPORT_ENTITIES_AND_QUERY_WITH_PARAM_MAP.each do |entity_name, query|
      query = ACCOUNT_HIGH_USERS_QUERY if entity_name == :account_users && account_in_high_users_list?(acc_id)
      file_path = generate_csv_path(entity_name)
      key = "#{base_s3_key}/#{entity_name}.csv"
      result = ActiveRecord::Base.connection.exec_query(ActiveRecord::Base.send(:sanitize_sql_array, query_with_bindings_arr(query))) # TODO handle error due this
      Export::Project::DataTransformationHandler.new(entity_name, result).apply_transformation()
      total_rows = serialize_active_record(file_path, result)
      export(key, file_path)
      export_metadata[ENTITY_ROW_COUNT_PARENT_KEY].merge!({ entity_name => total_rows })
    end
    Rails.logger.info("All projects data exported for dmn=#{Account.current.full_domain} acc_id=#{Account.current.id}")
    export_metadata
  end

  def account_in_high_users_list?(account_id)
    high_count_user_list = JSON.parse(BaseRedis.get_key('HIGH_USERS_ACCOUNT_LIST')) rescue []
    high_count_user_list.include?(account_id)
  end

  def export_clean_up
    FileUtils.rm_rf(@temp_account_folder) if @temp_account_folder.present?
    Account.reset_current
  end

  def rescue_clean_up(full_cleanup = false)
    skippable = @migration_version.present? && @migration_version != 2
    NewGenPmMigrator.new.revert_migration([Account.current.id]) && return if full_cleanup && !skippable
    Account.current.remove_feature(:fr_project)
    Account.current.fr_app.destroy if Account.current.fr_app.present? && !skippable
    Account.current.add_feature(:project)
  rescue => e
    Rails.logger.error("There are some errors during rescue cleanup, reason: #{e.inspect}")
    DevNotification.publish(SNS_TOPIC, "Revert Migration for #{Account.current.full_domain} failed",
                            "There are some errors during reverting migration,\n reason:\n #{e.inspect}")
  ensure
    unset_migration_flag
  end

  def notify_fr(export_metadata)
    params = {}
    params[:action] = 'migrate_fs_pm_data'
    current_account = Account.current
    current_user = current_account.account_managers { |usr| usr.abilities.include?(:view_projects) }.first
    export_params = {
      "email": current_user.email,
      "product_full_domain": current_account.full_domain,
      "id": current_account.id,
      "plan": current_account.subscription.subscription_plan.name,
      "pod_info": PodConfig['CURRENT_REGION'],
      "bundle_id": current_account.freshid_bundle_id,
      "organisation_domain": current_account.organisation_domain,
      "time_zone": current_account.time_zone,
      "time_format": current_account.time_format,
      "date_format": AccountConstants::DATEFORMATS[current_account.date_format],
      "product_cname": current_account.main_portal_from_cache&.portal_url
    }
    export_params['migration_version'] = @migration_version.to_s if @migration_version
    export_params.merge!(export_metadata) if export_metadata.present?
    params['setting'] = export_params
    payload = { "product_api_key": current_user.single_access_token }
    fr_domain = current_account.fr_app&.configs&.dig(:inputs, :domain)
    raise StandardError.new('No installed freshrelease application found') if fr_domain.blank?
    response = extend(FreshreleaseConfig).make_api(:migrate_fs_pm_data, fr_domain, params, payload)
    Rails.logger.info("response from freshrelease ::: #{response.inspect}")
    if response.blank? || response.dig(:body, 'error').present?
      raise StandardError.new("Unable to notify freshrelease, response #{response.inspect}")
    end
    Rails.logger.info("Notified Freshrelease to migrate project data for dmn=#{current_account.full_domain} acc_id=#{current_account.id}")
  end

  def set_migration_flag(migration_in_progress = true)
    migration_flag = MIGRATION_FLAG % { account_id: Account.current.id }
    BaseRedis.set_key(migration_flag, migration_in_progress)
    BaseRedis.remove_key(migration_flag) unless migration_in_progress
    Rails.logger.info("Project data migration banner #{migration_in_progress ? 'enabled' : 'disabled'} for dmn=#{Account.current.full_domain} acc_id=#{Account.current.id}")
  end

  def unset_migration_flag
    set_migration_flag(false)
  end

  def update_associations(association_params)
    return true if !old_gen_pm_data_exists? || @migration_version != 2
    @installed_app = Account.current.fr_app # needed for add_fr_resource
    Rails.logger.info("Post migration activities started for acc=#{Account.current.id}, dmn=#{Account.current.full_domain}")
    ActiveRecord::Base.transaction do
      [PROJECT_TICKET_ASSOCIATION_QUERY, PROJECT_CHANGE_ASSOCIATION_QUERY, PROJECT_ASSET_ASSOCIATION_QUERY].each do |query|
        result = ActiveRecord::Base.connection.exec_query(ActiveRecord::Base.send(:sanitize_sql_array, query_with_bindings_arr(query)))
        res_col_index = result.columns.index('remote_resource_id')
        res_type_col_index = result.columns.index('remote_resource_type')
        proj_col_index = result.columns.index('project_id')
        fr_data = { 'Project' => {} }
        fs_data = {}
        result.rows.each do |row|
          fr_data['Project']['key'] = association_params[row[proj_col_index].to_s]
          unless fr_data['Project']['key'].present?
            raise ActiveRecord::Rollback, 'Issue found in incoming payload'
          end
          fs_data['remote_resource_id'] = row[res_col_index]
          asset_type = row[res_type_col_index].eql?('Asset') ? 'Asset' : FreshreleaseConfig::INTEGRATABLE_TYPE_MAP[row[res_type_col_index]]
          fs_data['remote_resource_type'] = asset_type
          extend(FreshreleaseConfig).add_fr_resource(fr_data, fs_data, 'Project')
        end
      end
    end
    Rails.logger.info("Post migration activities completed for acc=#{Account.current.id}, dmn=#{Account.current.full_domain}")
    true
  end

  def old_gen_pm_data_exists?
    Account.current.safe_send(:non_default_projects_exists?)
  end

  def fr_user_list(users_s3_path)
    user_csv = import(users_s3_path)
    raise StandardError.new('Data not present in CSV') unless user_csv.present?
    users_list = parse_csv_users(user_csv)
    raise StandardError.new('Error while parsing user csv') unless user_csv.present?
    users_list
  end

  def sync_fr_users(user_list)
    return if !user_list.is_a?(Array) && user_list.blank?
    current_account = Account.current
    @subscription = current_account.subscription
    @fr_migrated_user_count = 0
    user_list.each do |user_hash|
      fr_access_type = user_hash.delete(:fr_user_access)
      if current_account.all_users.exists?(email: user_hash[:user][:email])
        grant_pm_access_to_existing_users(user_hash[:user], fr_access_type)
      else
        user = current_account.users.new
        deactivated_user = !user_hash[:user].delete(:active)
        deactivated_user ? user.deleted = true : user.deleted = false
        user_hash[:user][:privileges] = '0' if deactivated_user
        @subscription.requester_pm_total_licenses = @subscription.requester_pm_total_licenses.to_i + 1 unless deactivated_user
        user = UserCreateService.new({user_params: user_hash[:user]}).call
        if user
          @fr_migrated_user_count += 1
          @fr_synced_user_emails << ((!deactivated_user) ? user.email : "deactivated_fr_user #{user.email}")
        end
      end
      @subscription.update_columns(requester_pm_total_licenses: @subscription.requester_pm_total_licenses)
    end
    Rails.logger.info("Synced Users for acc_id=#{current_account.id}: count: #{@fr_migrated_user_count}, emails: #{@fr_synced_user_emails}")
  rescue => e
    Rails.logger.error "Rolling back synced user due to error : #{e.message}"
    @fr_synced_user_emails.each do |email|
      begin
        current_account.users.find_by(email: email).destroy!
      rescue => e
        Rails.logger.warn "Error while removing user with email #{email} during rollback ::: #{e.message}"
      end
    end
    @subscription.requester_pm_total_licenses = @subscription.requester_pm_total_licenses.to_i - @fr_migrated_user_count;
    @subscription.update_columns(requester_pm_total_licenses: @subscription.requester_pm_total_licenses)
  end

  def update_fs_roles_and_privileges
    bundle_handler = Freshid::V2::FrAccountCreateByBundle.new
    bundle_handler.safe_send(:migrate_to_new_gen_pm_roles, Account.current.roles)
    bundle_handler.safe_send(:migrate_agent_privs_to_new_gen_privs, Account.current.agents)
  end

  def update_fr_account_info(fr_account_id)
    raise StandardError.new('fr account id should be a valid value') if fr_account_id.blank?
    fr_app = Account.current.fr_app
    fr_current_id = fr_app.configs[:inputs][:fr_account_id]
    return true if fr_current_id.present?
    fr_app.configs[:inputs][:fr_account_id] = fr_account_id if fr_current_id.blank?
    fr_app.save!
  end

  def seed_project_roles
    account = Account.current
    AGENTS_ROLE_MAP.each do |key, params|
      role = RoleCreateService.new({role_params: params.merge(default: false)}).call
      @role_id_map[key] = role.id if role.present?
    end
  end

  def grant_pm_access_to_existing_users(user_hash, access_type)
    return if user_hash.blank?
    account = Account.current
    deactivated_user = !user_hash.delete(:active)
    user = account.all_users.find_by(email: user_hash[:email])
    if user.agent?
      role_hash = {role_id: @role_id_map[access_type&.to_sym]}
      RoleAssignmentService::Create.new({role_hash: role_hash, user_obj: user}).call
    else
      priv_params = deactivated_user ? { department_head: user.department_head? } :
                      { department_head: user.department_head?, privileges: USER_PRIVS_BY_FR_ACCESS_TYPE[access_type] }
      user.safe_send(:generate_customer_privileges, priv_params)
      user.update!( privileges_adv: user.privileges_adv)
      @subscription.requester_pm_total_licenses = @subscription.requester_pm_total_licenses.to_i + 1
      @fr_synced_user_emails << user.email
    end
  end

  # rubocop:enable Metrics/AbcSize

  def query_with_bindings_arr(query)
    query_param_arr = [query]
    no_of_params = query.scan('?').length
    (1..no_of_params).each do
      query_param_arr << Account.current.id
    end
    query_param_arr
  end
end
