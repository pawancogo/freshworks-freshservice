module FreshdeskCore::Model
  include Subscription::Events::Constants
  include Redis::RedisKeys
  include Redis::OthersRedis
  include Redis::TicketsRedis

  HELPKIT_TABLES = %w(account_additional_settings
    account_configurations
    configs
    addresses
    admin_canned_responses
    admin_data_imports
    article_tickets
    authorizations
    business_calendars
    ca_folders
    conversion_metrics
    contact_forms
    contact_fields
    contact_field_choices
    data_exports
    day_pass_configs
    document_templates
    day_pass_usages
    email_configs
    smtp_mailboxes
    imap_mailboxes
    dkim_configs
    email_notification_agents
    email_notifications
    dynamic_notification_templates
    features
    groups
    agent_groups
    helpdesk_dropboxes
    helpdesk_picklist_values
    helpdesk_reminders
    helpdesk_ticket_statuses
    flexifield_def_entries
    installed_applications
    integrated_resources
    integrations_user_credentials
    google_accounts
    google_contacts
    app_business_rules
    monitorships
    posts
    portals
      portal_pages
      portal_templates
      portal_login_configs

    quests
      achieved_quests

    roles
    user_roles

    scoreboard_levels
    scoreboard_ratings

    sla_policies
      sla_details

    solution_categories
      solution_folders
      portal_solution_categories
      solution_articles

    subscriptions
    password_policies
    surveys
      survey_handles
      survey_remarks

    topics

      admin_user_accesses
      agents

    votes
    va_rules

    wf_filters
      board_columns

    report_filters
    whitelisted_ips
    helpdesk_ticket_fields
    helpdesk_nested_ticket_fields
    helpdesk_shared_attachments

    helpdesk_accesses
      user_accesses
      group_accesses

    helpdesk_permissible_domains
    outgoing_email_domain_categories
    form_templates
    cmdb_ci_type_fields
    cmdb_ci_types
    cmdb_config_items
    cmdb_picklist_values
    cmdb_relationship_types
    itil_ad_users
    itil_backout_plans
    itil_change_bodies
    itil_change_cust_fields
    itil_change_impacts
    itil_change_plans
    itil_change_reasons
    itil_change_reviews
    itil_change_states
    itil_changes
    itil_custom_form_fields
    itil_department_users
    itil_departments
    itil_domains
    itil_nested_fields
    itil_notes
    itil_picklist_values
    itil_probes
    itil_problem_articles
    itil_problem_causes
    itil_problem_impacts
    itil_problem_symptoms
    itil_product_vendors
    itil_products
    itil_release_bodies
    itil_release_cust_fields
    itil_release_additional_data
    itil_release_states
    itil_releases
    itil_subscription_asset_plans
    itil_subscriptions
    itil_test_plans
    itil_vendors
    itil_vendor_field_data
    itil_vendor_text_field_data
    notification_settings
    integration_tasks
    cmdb_locations
    itil_statuses
    cmdb_blacklisted_software
    itil_schedules
    itil_shared_picklist_values
    itil_schedule_periodics
    itil_schedule_handler
    cmdb_ci_type_field_values
    cmdb_finance_depreciations
    cmdb_expenses
    catalog_item_picklist_values
    catalog_nested_fields
    catalog_group_visibilities
    catalog_categories
    catalog_additional_items
    cmdb_contracts
    cmdb_contract_renewals
    cmdb_contract_renewal_items
    cmdb_contract_types
    cmdb_contract_type_fields
    cmdb_contract_type_field_data
    cmdb_contract_type_field_choices
    helpdesk_major_minor_tickets
    cloud_services
    itil_custom_reports
    priority_matrix
    itil_delegations
    projects
    project_members
    task_comments
    task_dependencies
    task_watchers
    helpdesk_sections
    helpdesk_section_fields
    helpdesk_ticket_responders
    section_picklist_value_mappings
    department_form_field_data
    section_picklist_value_mappings
    personalised_columns_views
    workflows
    workflow_events
    workflow_nodes

    cmdb_application_categories
    cmdb_source_mappings
    state_flows
    state_transitions

    dashboards
      dashboard_widgets

    onboarding_requests
    onboarding_data
    offboarding_requests
    offboarding_data
    itil_requester_groups
    itil_field_choices

    itil_change_events
    itil_change_windows
    itil_change_analysis_plans

    purchase_orders
    purchase_order_items
    purchase_order_field_data
    purchase_order_text_field_data
    purchase_order_associations
    business_rules
    itil_credentials
    itil_task_text_field_data
    resource_calendar
    workspace_privileges
    workspaces
    trial_subscriptions
    subscription_trials
    addon_configurations
    asset_candidates
    communications
    communication_channels
    approval_module_mappings
    work_schedules
    post_incident_reports
    itil_module_mappings
    signature_requests
    data_migration_mappings
    catalog_requested_documents
    data_migrations
    itil_task_dependencies
    recurring_jobs_statuses
    requested_document_values
    document_template_forms
  )

  PARTITION_TABLES = [
    "helpdesk_activities", "helpdesk_subscriptions", "helpdesk_notes", "helpdesk_note_bodies", "helpdesk_schema_less_notes", "helpdesk_tickets", "helpdesk_ticket_bodies",
    "helpdesk_ticket_states", "helpdesk_schema_less_tickets", "helpdesk_ticket_ms_values", "flexifields", "helpdesk_tags", "helpdesk_tag_uses", "itil_problem_bodies",
    "itil_problem_states", "itil_problem_cust_fields", 'itil_problems', 'itil_problem_additional_data', "itil_notes", "itil_tasks", "cmdb_ci_level_0_fields", 'contact_field_data', 'survey_results',
    "cmdb_ci_level_1_fields", "cmdb_ci_level_2_fields", "cmdb_ci_level_3_fields", "cmdb_ci_level_4_fields", "cmdb_components", "cmdb_ci_relationships", 'helpdesk_attachments', 'support_scores',
    "cmdb_requests", "cmdb_software", "itil_requester_group_mappings", "catalog_items", "catalog_requested_item_values", "catalog_requested_item_additional_values", "catalog_requested_item_additional_value_exts", "itil_tickets", "catalog_requested_item_ms_values",
    "catalog_requested_items", "catalog_item_fields", "itil_scan_agents", "cmdb_contract_items", "cmdb_applications", "cmdb_application_installations", "cmdb_application_users", "users", "user_emails",
    'cmdb_application_field_data', 'cmdb_application_text_field_data', 'itil_change_ms_values', 'helpdesk_ticket_additional_data', 'itil_task_field_data', 'itil_change_additional_data', 'helpdesk_ticket_text_field_data',
    'helpdesk_time_sheets', 'helpdesk_ticket_field_ws_mapping', 'helpdesk_picklist_ws_mapping', 'itil_custom_form_field_ws_mapping', 'itil_picklist_ws_mapping', 'cmdb_config_items', 'sandbox_mapping',
    'itil_collabs', 'offboarding_requests', 'offboarding_data', 'ticket_archived_data', 'itil_module_mappings', 'itil_watchers', 'outgoing_email_failures', 'itil_collab_meetings', 'helpdesk_resolution_notes', 'asset_assignment_histories', 'itil_probe_data_trends', 'itil_scan_agent_data_trends',
    'signature_requests', 'signature_usage', 'user_field_groups', 'language_mappings', 'translated_field_data', 'flexifield_defs', 'catalog_category_hierarchy', 'user_module_load_configs', 'assignment_policies', 'skills', 'policies', 'policy_details', 'escalations', 'risk_profiles', 'user_portal_mappings', 'portal_accesses', 'xla_details',
    'workspace_entities', 'entities'
  ]

  STATUS = {
    :deleted => 0,
    :scheduled => 1,
    :in_progress => 2,
    :failed => 3
  }            

  def perform_destroy(account)
    RequestStore.store[:skip_inst_config_action] = true
    remove_msteams_integration(account)
    set_shard_mapping_to_not_found(account.id)
    delete_from_fluffy(account.full_domain)
    remove_citadel_mapping(account)
    clear_itil_attachments(account)
    clear_fup_redis_keys(account)
    
    delete_jira_webhooks(account)
    clear_doc_signature_requests(account)
    clear_attachments(account)
    remove_addon_mapping(account)
    remove_remote_integrations(account)
    delete_mailboxes_from_email_platform(account)
    remove_business_hour_timescores_from_redis(account)
    clear_dkim_records_entries(account)
    remove_workflow_schedules(account)
    clear_catalog_items_form(account)
    remove_analytics_reports_data(account) #Both reports & freshvisuals platform
    remove_agent_score_redis(account)
    delete_irp_service_data(account)
    remove_ams_data(account)
    remove_waas_data(account)
    purge_communications_s3_data(account)
    purge_post_incident_reports_s3_data(account)
    remove_status_page_data
    remove_devops_account(account)
    delete_user_from_appcues if !Account.current.analytics_disabled? && Rails.env.production?
    delete_data_from_tables(account)
    clear_ticket_archival_form(account)
    clear_department_form(account)
    clear_service_forms(account)
    clear_vendor_form(account)
    delete_workato_account(account)
    delete_freshsurvey_account(account)
    destroy_business_objects(account)
    destroy_conv_store_account(account)
    destroy_config_sets(account)
    destroy_instance_configurations(account)
    account.reload.destroy
    # to be run post account purge. handled in the worker.
    remove_ocs_data(account)
    clear_redis_keys(account) # Redis keys with no expiry time set will be deleted
  ensure
    RequestStore.delete(:skip_inst_config_action)
  end

  private

    def delete_user_from_appcues
      user_ids = []
      Account.current.users.find_in_batches(batch_size: 100) do |users|
        users.each do |user|
          user_ids << user.id
        end
      end
      GlobalSidekiqWorker.enqueue(Account::AppcuesUserDeleteWorker, { account_id: Account.current.id, user_ids: user_ids }) if user_ids.any?
    end

    def set_shard_mapping_to_not_found(acc_id)
      shard_mapping = ShardMapping.find(acc_id)
      shard_mapping.status = ShardMapping::STATUS_CODE[:not_found]
      shard_mapping.save
    end

    def remove_msteams_integration(account)
      msteams_app = account.installed_app_data(:msteams)
      return if msteams_app.blank?
      ServiceBot::RegistrationWorker.new.perform(action: :uninstall, configs: msteams_app.configs.with_indifferent_access) # deregister_channels_and_freddy
      msteams_app.destroy
      rescue => error
        Rails.logger.info("Error while removing msteams integration: #{error}")
        NewRelic::Agent.notice_error("Error while removing msteams integration: #{error}")
    end

    def remove_agent_score_redis(account)
      account.all_agents.each do |helpdesk_agent|
        helpdesk_agent.remove_agent_score
      end
    end

    def remove_analytics_reports_data(account) 
      analytics_enabled = account.features_included?(:factory_reports)
      Itil::AnalyticReports::ClearAccountData.new({ acc_id: account.id, analytics_enabled: analytics_enabled, action: "destroy", account_mode: account.mode}).start
    end


    def clear_itil_attachments(account)
      delete_itil_files(account)
      delete_info_from_itil_table(account.id)
    end

    def delete_itil_files(account)
      account.itil_attachments.find_in_batches do |attachments|
        attachments.each do |attachment|
          prefix = (Account.current.is_sandbox? && (( Account.current.catalog_item_icon_sb? && attachment.attachable_type.eql?('Catalog::Item')) || attachment.attachable_type.eql?('DocumentTemplate'))) ? "sandbox/#{attachment.reverse_attachment_id}/" : "#{attachment.reverse_attachment_id}/"
          objects = CloudAdapter::Storage.find_with_prefix(prefix, S3_CONFIG[:itil_bucket])
          objects.each do |object| 
            object.delete if object.key.include?(attachment.content_file_name)
          end
        end
      rescue Aws::Xml::Parser::ParsingError => e
        Rails.logger.info("Error while fetching helpdesk_attachment file from s3: #{e.message}, Backtrace: #{e.backtrace}")
      end
    end

    def delete_info_from_itil_table(account_id)
      execute_sql(delete_query("itil_attachments", account_id)) unless account_id.blank?
    end

    def delete_mailboxes_from_email_platform(account)
      account.all_email_configs.includes([:smtp_mailbox, :imap_mailbox]).each do |email_config|
        email_config.push_to_email_service_on_destroy(push_now: true)
      end
    end

    def clear_dkim_records_entries(account)
      account.dkim_configs.each(&:remove_dkim_records)
    end

    def clear_fup_redis_keys(account)
      return unless account.cloned_account?
      delete_redis_others_keys(fup_redis_keys(account.id))
    end

    def clear_redis_keys account
      delete_urgency_impact_key(account.id)
      delete_domain_whitelist_key(account.id)

      delete_redis_others_keys(redis_others_keys(account.id))
    end

    def delete_urgency_impact_key(account_id)
      key = Itil::RedisKeys::URGENCY_IMPACT_KEY % {:account_id => account_id}
      remove_tickets_redis_key key
    end

    def delete_domain_whitelist_key(account_id)
      key = Redis::RedisKeys.key(:account_whitelisted_spam_domains, account_id)
      BaseRedis::SpamWatcher.remove_key(key)
    end

    def delete_redis_others_keys(keys)
      BaseRedis.connection.pipelined do |client|
        keys.each { |key| client.del(key) }
      end
    end

    def redis_others_keys(account_id)
      [].tap do |keys|
        # legacy keys
        keys << Itil::RedisKeys::BASIC_SETUP_SUCCESS % { account_id: account_id }

        %i[
          custom_cc_limit account_data_version deprecation_of_freshplugs migrate_mailbox_to_oauth deprecation_of_httpssl deprecation_of_aws_native_app major_incident_retention_ticket_ids
        ].each do |key|
          keys << Redis::RedisKeys.key(key, account_id)
        end
      end
    end

    def fup_redis_keys(account_id)
      limit_keys = []
      counter_keys = []

      [:helpdesk_ticket, :itil_change, :itil_release, :itil_problem].each do |key|
        limit_keys << Redis::RedisKeys::FUP_LIMIT % { account_id: account_id, model_name: key }

        counter_keys << Redis::RedisKeys::FUP_COUNTER % { account_id: account_id, model_name: key }
      end

      limit_keys + counter_keys
    end

    def jira_enabled?(account)
      app_id = Integrations::Application.find_by(name: 'jira').id
      account.installed_applications.find_by(application_id: app_id)
    end

    def delete_jira_webhooks(account)
      if(app = jira_enabled?(account))
        args = {
          :username => app.configs_username,
          :password => app.configs_password,
          :domain => app.configs_domain,
          :operation => "delete_webhooks"
      }
        SidekiqWorker::enqueue(Integrations::JiraWorker,args)
      end
    end

    def clear_attachments(account)
      delete_files(account)
      delete_approval_content(account.id)
    end

    def delete_approval_content(account_id)
      content_path = "emails/#{account_id}/approvals/"
      CloudAdapter::Storage.batch_delete_with_prefix(content_path, S3_CONFIG[:bucket])
    end

    def delete_files(account)
      account.attachments.find_in_batches do |attachments|
        attachments.each do |attachment|
          prefix = "data/helpdesk/attachments/#{Rails.env}/#{attachment.id}/"
          objects = CloudAdapter::Storage.find_with_prefix(prefix, S3_CONFIG[:bucket])
          
          objects.each do |object| 
            object.delete if object.key.include?(attachment.content_file_name)
          end
        end
      rescue Aws::Xml::Parser::ParsingError => e
        Rails.logger.info("Error while fetching attachments file from s3 : #{e.message}, Backtrace: #{e.backtrace}")
      end
    end

    def remove_addon_mapping(account)
      Subscription::AddonMapping.where(account_id: account.id).destroy_all
    end

    def remove_remote_integrations(account)
      RemoteIntegrationsMapping.where(account_id: account.id).delete_all
    end

    def remove_ams_data(account)
      Ams::AccountDeleter.enqueue if Ams.account_config.present?
    end

    def remove_ocs_data(account)
      Ocs::Worker::AccountDeleter.enqueue(account.id)
    end

    def remove_waas_data(account)
      WorkflowService::AccountDeleter.enqueue
    end

    def remove_status_page_data
      StatusPage::AccountDeleter.enqueue(StatusPage.account_config.config[:account_id]) if StatusPage.account_config.present?
    end

    def delete_workato_account(account)
      Workato::AccountDeleter.enqueue(account.id)
    end

    def delete_irp_service_data(account)
      begin
        IntelligentAssignment::Public::AccountService.execute(operation: 'delete') if account.route_iq_enabled?
      rescue => e
        IntelligentAssignment::Logger.log_error(exception: e, description: "Route-IQ data sync failed delete account", current_account_id: account.id)
        raise e
      end
    end

    def delete_freshsurvey_account(account)
      return unless account.csat_survey_serv?
      delete_survey_triggers(account)
      GlobalSidekiqWorker.enqueue(Csat::TenantWorker, action: :account_delete, account_id: account.id, org_id: account.organisation&.id)
    end

    def delete_survey_triggers(account)
      account.survey_triggers.find_each(batch_size: 100) do |survey_trigger|
        survey_trigger.destroy
      end
    end

    def remove_workflow_schedules(account)
      account.workflows.all_scheduled_workflows.each do |workflow|
        main_event = workflow.main_event
        next if main_event.blank?
        result = main_event.remove_kairos_schedule
        Rails.logger.info("remove_workflow_schedule_result_#{account.id}_#{workflow.id}: #{result}")
      end
    end

    def delete_data_from_tables(account)
      return if account.blank?
      delete_in_batches(account.id)
      HELPKIT_TABLES.each { |table| execute_sql(delete_query(table, account.id)) }
    end
           
    def delete_query(table_name, account_id)
      "DELETE FROM `#{table_name}` WHERE account_id = #{account_id}"
    end 

    def execute_sql(delete_query)
      ActiveRecord::Base.connection.execute(delete_query)
    end

    def delete_in_batches(account_id)
      PARTITION_TABLES.each do |table|
        while true
          ids = []
          ActiveRecord::Base.connection.uncached do
            query = "SELECT id FROM `#{table}` WHERE account_id = #{account_id} LIMIT 100"
            ids = ActiveRecord::Base.connection.select_values(query)
          end
          ids_size = ids.size
          break if ids_size == 0
          delete_batch(account_id, table, ids)
          break if ids_size < 100
        end
      end
    end

    def delete_batch(account_id, table, ids)
      del_query = "DELETE FROM `#{table}` WHERE id IN (#{ids.join(',')}) AND account_id = #{account_id}"
      execute_sql(del_query)
    end

    def clear_catalog_items_form account
      account.catalog_items.find_each(batch_size: 500) do |item|
        item.fserv_form_delete
        NewRelic::Agent.notice_error("Catalog Item Form deletion error : #{item.errors.full_messages}",{item_id: item.id}) if item.errors.any?
      end
    end

    def clear_catalog_items_form_ws(workspace)
      workspace.catalog_items.find_each(batch_size: 500) do |item|
        item.fserv_form_delete
        NewRelic::Agent.notice_error("Catalog Item Form deletion error : #{item.errors.full_messages}", {item_id: item.id}) if item.errors.any?
      end
    end

  def destroy_business_objects(account)
    account.business_objects.find_each(batch_size: 100) do |item|
      item.destroy
    end
  end

  def destroy_conv_store_account(account)
    ConversationStore::Service.call(action: :delete_account)
  end

  def destroy_business_objects_ws(workspace)
    workspace.business_objects.find_each(batch_size: 100) do |item|
      item.destroy
    end
  end

  def destroy_config_sets(account)
    account.config_sets.find_each(batch_size: 100) do |config_set|
      config_set.all_config_set_items.in_batches.delete_all
      config_set.destroy
    end
  end

  def destroy_instance_configurations(account)
    account.instance_configurations.in_batches.delete_all
    account.instance_configuration_dependencies.in_batches.delete_all
  end

    def clear_department_form account
      account.department_forms.destroy_all
    end

    def clear_ticket_archival_form(account)
      return unless account.ticket_archival?
      account.ticket_archival_form&.destroy
    end

    def clear_service_forms(account)
      account.service_forms.each { |form| form.destroy }
    end

    def clear_vendor_form account
      account.vendor_form&.destroy
    end

    def remove_citadel_mapping(account)
      GlobalSidekiqWorker.enqueue(UpdateCitadel, {action: :delete_account, account_id: account.id })
    end

    def delete_from_fluffy domain
      GlobalSidekiqWorker.enqueue(UpdateFluffy, { old_domain: domain, action: "delete_account"})
    end

  def purge_communications_s3_data(account)
    prefix = Communication::Constants.account_prefix(account_id: account.id)
    CloudAdapter::Storage.batch_delete_with_prefix(prefix, S3_CONFIG[:communications_bucket])
  end

  def purge_post_incident_reports_s3_data(account)
    prefix = Ticket::PostIncidentReport::Constants.account_prefix(account_id: account.id)
    CloudAdapter::Storage.batch_delete_with_prefix(prefix, S3_CONFIG[:post_incident_reports_bucket])
  end

  def remove_business_hour_timescores_from_redis(account)
    return unless account.itsm_agent_availability?

    shard_name = ShardMapping.find(account.id).shard_name
    ::BusinessHour::RemoveAccountTimescores.new(account_id: account.id, shard_name: shard_name).call
  end

=begin
  This method performs
  - enqueues the signature canceler with args of  not signed ignature request ids.
=end
  def clear_doc_signature_requests(account)
    sign_request_ids = account.signature_requests.active.awaiting_signature.pluck(:sign_request_id).uniq
    return if sign_request_ids.blank?
    SidekiqWorker.enqueue(ESignature::SignatureDestroyRequester, { sign_request_ids: sign_request_ids, action: :cancel })
  end

  def remove_devops_account(account)
    return if !account.features_included?(:devops_platform) || account.old_sandbox? # devops platform is not supported in old sandbox
    DevopsPlatform::Public::AccountService.delete
  end
end
