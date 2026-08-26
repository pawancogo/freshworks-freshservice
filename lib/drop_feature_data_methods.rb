module DropFeatureDataMethods
  include Itil::OthersRedis
  include Cache::Memcache::Itil::CustomField
  include FreshreleaseConfig
  include ::UtilityConcerns::CentralService
  include AccountConstants

  FILTER_FIELD_TYPE = %w[nested_field custom_dropdown custom_date]

    def drop_customer_slas_data(account)
      begin
        # account.sla_policies.destroy_all(:is_default => false) #wasn't working..
        Helpdesk::SlaPolicy.where({account_id: account.id, is_default: false, policy_type: BaseLevelAgreement::POLICY_TYPE_SLA}).destroy_all
        # account.sla_details.update_all(:override_bhrs => true) #this too didn't work.
        account.default_slas.each { |sla_policy| sla_policy.sla_details.update_all({override_bhrs: true}) }
      rescue => e
        Rails.logger.error "Error while dropping customer sla data - #{account} #{e.message} : #{e.backtrace}"
        NewRelic::Agent.notice_error(e)
      end
    end

    def drop_customer_olas_data(account)
      Helpdesk::OlaPolicy.where({account_id: account.id, is_default: false, policy_type: BaseLevelAgreement::POLICY_TYPE_OLA}).destroy_all
    end

    def drop_multi_timezone_data(account)
      account.all_users.update_all(time_zone: account.time_zone)
    end

    def drop_multi_language_data(account)
      account.all_users.update_all(language: account.language)
      account.account_additional_settings.update(supported_languages: [])
    end

    def drop_business_hours_data(account)
      account.all_users.update_all(time_zone: account.time_zone)
    end

   def drop_multiple_emails_data(account)
    account.global_email_configs.where(primary_role: false).each { |gec| gec.destroy }
   end

   def drop_layout_customization_data(account, delete_forever = false)
    redis_key = sorted_key_exists(Itil::RedisKeys::LAYOUT_CUSTOMIZATION_DATA_DROP, account.id)
    return if redis_key && !delete_forever # retain addon information

    account.portal_pages.destroy_all
    account.portal_templates.each do |template|
      template.update( header: nil, footer: nil, layout: nil, head: nil)
    end
   end

   def drop_css_customization_data(account, delete_forever = false)
      redis_key = sorted_key_exists(Itil::RedisKeys::CSS_CUSTOMIZATION_DATA_DROP, account.id)
      return if redis_key && !delete_forever # retain addon information

      account.portal_templates.update_all( custom_css: nil, updated_at: Time.now)
      drop_layout_customization_data(account)
   end

    def drop_custom_roles_data(account, delete_forever = false)
      if !delete_forever
        account.all_users.where(helpdesk_agent: 1, user_role: nil).each do |user|
          if user.privilege?(:manage_account) && !user.roles.exists?(name: "Account Admin")
            new_role = account.roles.account_admin_role
          elsif !user.roles.exists?(default: true)
            new_role = account.roles.agent_role
          end
          User.transaction do
            custom_roles = user.user_roles.joins(:role).where(default: false)
            custom_roles.each { |user_role| RoleAssignmentService::Delete.new({user_role_obj: user_role, user_obj: user}).call }
            user.user_roles_attributes = [{role_id: new_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"], group_id: nil}] if new_role.present?
            user.save!
            user.agent.save! # user_save done before agent_save to set agent scope with the newly updated roles
          end
        end
      end

      redis_key = sorted_key_exists(Itil::RedisKeys::CUSTOM_ROLES_DATA_DROP, account.id)
      return if redis_key && !delete_forever # retain addon information

      Role.where({account_id: account.id, default: false}).destroy_all
    end

    def drop_dynamic_content_data(account)
      DynamicNotificationTemplate.where(account_id: account.id).delete_all
    end

    def drop_mailbox_data(account)
      account.imap_mailboxes.destroy_all
      account.smtp_mailboxes.destroy_all
    end

    def drop_service_catalog_data(account)
      SidekiqWorker.enqueue(RequestedItemEsUpdate, drop_all_req_items: true)
    end

    def drop_itil_modules_data(account, delete_forever = false)
      redis_key = sorted_key_exists(Itil::RedisKeys::ITIL_MODULES_DATA_DROP, account.id)
      return if redis_key && !delete_forever # retain addon information
      custom_fields = Itil::CustomFormField.where(" account_id = ? AND column_name is not NULL AND "\
                                "field_type in (?) ", account.id, FILTER_FIELD_TYPE).includes(:nested_fields)
                                .select(:id, :name, :column_name, :type).to_a

      account.problems.destroy_all
      account.problem_fields.custom_fields.destroy_all
      account.itil_changes.destroy_all
      account.change_fields.custom_fields.destroy_all
      account.business_rules.where(module_type: BusinessRules::Constants::MODULE_TYPE[:change]).destroy_all
      ActsAsTenant.with_tenant account do
        account.stateflows.destroy_all
      end
      account.releases.destroy_all
      account.release_fields.custom_fields.destroy_all
      clear_cache
      clear_pcr_filters_of_custom_fields(account, custom_fields) if custom_fields.present?
      Dashboard::Features::WidgetDeletionMethods.new(:itil_modules).enqueue_to_make_inactive
    end

    def drop_workload_management_data(account, delete_forever = false)
      redis_key = sorted_key_exists(Itil::RedisKeys::WORKLOAD_MANAGEMENT_DATA_DROP, account.id)
      return if redis_key && !delete_forever
      ResourceCalendar.where(account_id: account.id).delete_all
    end

    def drop_dynamic_sections_data(account)
      account.ticket_fields.each do |field|
        if field.section_field?
          field.rollback_section_in_field_options
        end
        if field.section_dropdown? && field.has_sections?
          field.field_options.delete("section_present")
          field.save
        end
      end
      account.ticket_sections.destroy_all
    end

    def drop_gamification_data(account)
      Dashboard::Features::WidgetDeletionMethods.new(:gamification).enqueue_to_make_inactive if account.custom_dashboard_enabled?
    end

    def drop_round_robin_data(account)
      Dashboard::Features::WidgetDeletionMethods.new(:round_robin).enqueue_to_make_inactive if account.custom_dashboard_enabled?
    end

    def drop_scheduler_data(account)
      account.schedules.destroy_all
    end

    def drop_solution_approvals_data(account, delete_forever = false)
      account.approvals.where("approvable_type = 'Solution::Article'").destroy_all
      folders = account.folders.where("solution_folders.additional_data like '%approval_settings%'")
      folders.each do |folder|
        folder.additional_data.delete(:approval_settings)
        folder.update_columns(additional_data: folder.additional_data)
      end
    end

    def drop_kbase_multilingual_data(account, delete_forever = false)
      account.solution_articles.where.not(language: nil).destroy_all
      account.solution_categories.update_all(additional_data: nil)
      account.folders.find_each do |folder|
        folder.additional_data.delete(:translations)
        folder.update_columns(additional_data: folder.additional_data)
      end
    end

    def drop_contract_data(account, delete_forever = false)
      # clear cache data
      account.clear_cmdb_contract_types_cache
      account.clear_contract_type_by_id_cache
      account.cmdb_contract_types.each do |type|
        type.clear_contract_type_fields_cache( type, account )
      end

      redis_key = sorted_key_exists(Itil::RedisKeys::CONTRACT_DATA_DROP, account.id)
      return if redis_key && !delete_forever # retain addon information

      account.cmdb_contracts.destroy_all
      Cmdb::ContractTypeFieldChoice.where(account_id: account.id).delete_all
      Cmdb::ContractTypeField.where(account_id: account.id).delete_all
      account.cmdb_contract_types.each { |type| type.delete unless type.is_default? }
    end

    def drop_fr_project_data(account)
      # destroy linked freshrelease bundle account
      destroy_fr_account(account)

      # destroy email notification configurations, Will be removed after v2 migration is done
      notification_types = Itil::EmailNotificationConstants::FR_PROJECT_NOTIFICATION.map { |n| n[1] }
      account.email_notifications.where(notification_type: notification_types).destroy_all

      # refresh account cache
      account.clear_cache
    end

    def drop_project_data(account, delete_forever = false)
      redis_key = sorted_key_exists(Itil::RedisKeys::PROJECT_DATA_DROP, account.id)
      return if redis_key && !delete_forever # retain addon information

      prj_tbls = %w[projects project_members task_comments task_dependencies task_watchers]
      prj_tbls.each { |tbl_name| ActiveRecord::Base.execute("DELETE FROM #{tbl_name} WHERE account_id = #{account.id}") }
      account.itil_tasks.select(:id, :taskable_type, :deleted).where(taskable_type: "Project").each do |task|
         task.send_to_esv2_worker("destroy")
         task.delete
      end
      # Note: Only Project Tasks have attachments.
      Itil::Attachment.where("account_id = #{account.id} and attachable_type in ('Project', 'Itil::ItTask')").delete_all
      account.activities.where("notable_type in ('Project','Itil::ItTask')").delete_all
      Cmdb::Request.where(account_id: account.id, requestable_type: "Project").delete_all
      account.itil_tickets.update_all(project_id: nil)
      account.itil_changes.update_all(project_id: nil)
      # clear ES for projects irrespective of addon/feature drop
      clear_project_es(account)
    end

    def clear_project_es(account)
      SearchService::Client.new(account.id).remove_docs_of('project', { timeout: 30 })
    end

    def destroy_fr_account(account)
      params = account.send(:collect_properties_v2)
      params.merge!({
                        account_id: account.id.to_s,
                        full_domain: account.full_domain,
                        central_operation: :destroy,
                        payload_type: 'fr_account_destroy'.freeze,
                        event_uuid: account.event_uuid || account.generate_event_id
                     })
      GlobalSidekiqWorker.enqueue(FreshPipe, {
          params: params,
          version: 2
      })
      account.fr_app.destroy if account.fr_app.present?
    end

    def drop_msp_enable_data(account)
      account.disable_msp
    end

    # TODO: Add methods to drop Okta accounts too or a generic method to handle all integration accounts deletion

    def drop_priority_matrix_data(account)
      account.priority_matrix.update_attribute(:enabled, false)
    end

    def drop_freshvisuals_data(account, d_forever) # analytics
      account.remove_feature(:factory_reports) # remove ETL feature
      Itil::AnalyticReports::ClearAccountData.new({acc_id: account.id, analytics_enabled: true, account_mode: account.mode}).start
    end

    def drop_journeys_data(account, delete_forever)
      Rails.logger.info "Dropping journeys data for account: #{account.id}"
      ::Journeys::ApiHelper.fetch_data(:delete_journey, {})
    end

    def drop_employee_onboarding_data(account, delete_forever = false)
      return if !delete_forever && sorted_key_exists(Itil::RedisKeys::EMPLOYEE_ONBOARDING_DATA_DROP, account.id)    # retain data

      account.employee_onboardings.delete_all
      OnboardingData.where(account_id: account.id, requestable_type: %w(OnboardingRequest OnboardingKit)).delete_all
      account.onboarding_templates.delete_all
      account.employee_onboarding_form.destroy
      account.clear_onboarding_actors_from_cache
      account.clear_onboarding_groups_from_cache
    end

    def drop_offboarding_data(account, delete_forever = false)
      begin
        return if !delete_forever && sorted_key_exists(Itil::RedisKeys::OFFBOARDING_DATA_DROP, account.id)
        account.offboarding_requests.in_batches.delete_all
        Offboarding::OffboardingData.where(account_id: account.id, requestable_type: %w(OffboardingRequest)).delete_all
        account.offboarding_templates.in_batches.delete_all
        delete_offboarding_form(account.employee_offboarding_form, account)
        delete_offboarding_form(account.offboarding_asset_form, account)
        delete_offboarding_form(account.offboarding_software_form, account)
        delete_offboarding_caches(account)
      rescue => e
        Rails.logger.error "Error while dropping offboarding feature, #{e.message} : #{e.backtrace}"
      end
    end

    def drop_freshrelease_data(account)
      return if account.freshid_bundle_id.present?
      begin
        installed_app = account.installed_app_data("freshrelease")
        if installed_app
          domain = installed_app.configs[:inputs][:domain]
          response_data = make_api(:unlink_account, domain, {}, {})
          installed_app.destroy if response_data && !response_data[:error]
        end
      rescue Exception => e
        NewRelic::Agent.notice_error(e, {description: "Freshrelease unlink failed for account: #{account.id}"})
      end
    end

  def drop_purchase_order_data(account, delete_forever = false)
    return if !delete_forever && sorted_key_exists(Itil::RedisKeys::PURCHASE_ORDER_DATA_DROP, account.id)    # retain data

    account.purchase_orders.delete_all
    account.purchase_order_items.delete_all
    account.purchase_order_associations.delete_all
    account.approvals.where("approvable_type = 'Pom::PurchaseOrder'").delete_all
    account.purchase_order_field_data.delete_all
    account.purchase_order_text_field_data.delete_all
    account.purchase_order_form.destroy

    Itil::Attachment.where("account_id = #{account.id} and attachable_type in ('Pom::PurchaseOrder')").destroy_all
    Helpdesk::CloudFile.where("account_id = #{account.id} and droppable_type in ('Pom::PurchaseOrder')").delete_all
    SearchService::Client.new(account.id).remove_docs_of('purchaseorder', { timeout: 30 })
  end

    def drop_cab_meeting_data(account, delete_forever = false)
      return if !delete_forever && sorted_key_exists(Itil::RedisKeys::CAB_MEETING_DATA_DROP, account.id)
      account.change_events.cab_events.destroy_all
    end

    def drop_team_dashboard_data(account)
      account.dashboards.where(is_shared: true).destroy_all
    end

    def drop_business_rules_data(account, delete_forever = false)
      return if !delete_forever && sorted_key_exists(Itil::RedisKeys::BUSINESS_RULES_DATA_DROP, account.id)
      account.business_rules.destroy_all
    end

    def drop_alert_management_data(account, delete_forever = false)
      return if !delete_forever && sorted_key_exists(Itil::RedisKeys::ALERT_MANAGEMENT_DATA_DROP, account.id)
      Ams::AccountDeleter.enqueue
      WorkflowService::AccountDeleter.enqueue
      SidekiqWorker.enqueue(UpdateCitadel, { action: :update_account, extra_domains_action: 'remove_alert_management_domains' })
    end

    def drop_oncall_scheduling_data(account, delete_forever = false)
      return if !delete_forever && sorted_key_exists(Itil::RedisKeys::ONCALL_SCHEDULING_DATA_DROP, account.id)
      Ocs::Worker::AccountDeleter.enqueue(account.id)
    end

    def inactivate_workflows(account, node_type)
      account.workflows.where(status: Workflow::STATES[:active]).find_each(batch_size: 100) do |workflow|
        next unless workflow.nodes.where(wf_node: Workflow::WORKFLOW_CONSTANTS[node_type]).exists?
        workflow.status = Workflow::STATES[:inactive]
        workflow.save!
      end
    end

    def drop_business_object_data(account, delete_forever = false)
      redis_key = sorted_key_exists(Itil::RedisKeys::BUSINESS_OBJECT_DATA_DROP, account.id)
      return unless redis_key && delete_forever
      ActsAsTenant.with_tenant(account) do
        if account.er_subflows?
          inactivate_workflows(account, :reader)
        else
          # destroy workflows that has reader nodes
          account.workflows.joins(:nodes).where( workflow_nodes: { wf_node: Workflow::WORKFLOW_CONSTANTS[:reader] } ).distinct.find_each(batch_size: 100) do |item|
            item.destroy
          end
        end
      end
      account.business_objects.find_each(batch_size: 100) do |item|
        item.destroy
      end
    end

    def drop_loop_blocks_data(account, delete_forever = false)
      redis_key = sorted_key_exists(Itil::RedisKeys::LOOP_BLOCKS_DATA_DROP, account.id)
      return unless redis_key && delete_forever
      ActsAsTenant.with_tenant(account) do
        account.workflows.where(workflow_type: Workflow::TYPES[:loop_block]).destroy_all
        inactivate_workflows(account, :loop_block)
      end
    end

    def drop_subflows_data(account, delete_forever = false)
      redis_key = sorted_key_exists(Itil::RedisKeys::SUBFLOWS_DATA_DROP, account.id)
      return unless redis_key && delete_forever
      ActsAsTenant.with_tenant(account) do
        account.workflows.where(workflow_type: Workflow::TYPES[:subflow]).destroy_all
        inactivate_workflows(account, :subflow)
      end
    end

    def drop_saas_app_management_data(account, delete_forever = false)
      return if !delete_forever && sorted_key_exists(Itil::RedisKeys::SAAS_APP_MANAGEMENT_DATA_DROP, account.id)
      clear_application_insights(account)
      remove_others_redis_key(Redis::RedisKeys.key(:saas_cost_insights, account.id))
    end

    def drop_saas_app_management_trial_data(account, delete_forever = false)
      return if !delete_forever && sorted_key_exists(Itil::RedisKeys::SAAS_APP_MANAGEMENT_TRIAL_DATA_DROP, account.id)
      clear_application_insights(account)
      remove_others_redis_key(Redis::RedisKeys.key(:saas_cost_insights, account.id))
    end

    def drop_service_awareness_data(account, delete_forever = false)
      return if !delete_forever && sorted_key_exists(Itil::RedisKeys::SERVICE_AWARENESS_DATA_DROP, account.id)
      account.asset_candidates.find_each(batch_size: 300, &:destroy)
    end

    def drop_status_page_data(account, delete_forever = false)
      return if !delete_forever && sorted_key_exists(Itil::RedisKeys::STATUS_PAGE_DATA_DROP, account.id)
      return if StatusPage.account_config.blank?
      # Config might not exist for non-status page Workspaces, so we make use of account level config
      # All status page config will have the same account_id
      StatusPage::AccountDeleter.enqueue(StatusPage.account_config.config[:account_id])
      nullify_status_page_ref_id
      ::Config.unscoped_config(:status_page).destroy_all
    end

  def drop_major_incident_data(account, delete_forever = false)
    return if !delete_forever && sorted_key_exists(Itil::RedisKeys::MAJOR_INCIDENT_DATA_DROP, account.id)
    SidekiqWorker.enqueue(Ticket::MajorIncidentCleanupWorker, {})
  end

  def drop_devops_platform_data(account, delete_forever = false)
    return if !delete_forever && sorted_key_exists(Itil::RedisKeys::DEVOPS_PLATFORM_DATA_DROP, account.id)
    DevopsPlatform::Public::AccountService.delete
  end

  def drop_route_iq_data(account, delete_forever = false)
    return if !delete_forever && sorted_key_exists(Itil::RedisKeys::ROUTE_IQ_DATA_DROP, account.id)
    IntelligentAssignment::Public::PolicyDataManageService.execute(operation: 'delete', account: account)
    begin
      IntelligentAssignment::Public::AccountService.execute(operation: 'delete')
    rescue => e
      IntelligentAssignment::Logger.log_error(exception: e, description: "Route-IQ data sync failed delete account", current_account_id: account.id)
      raise e
    end
  end

  private
    def delete_offboarding_form(form, account)
      return unless form
      form.destroy
      account.clear_offboarding_actors_from_cache(form)
    end

    def delete_offboarding_caches(account)
      account.clear_offboarding_groups_from_cache
      account.clear_account_features_cache
    end

    def clear_pcr_filters_of_custom_fields(account, custom_fields)
      field_names = custom_fields.each_with_object([])  do |field, arr|
         field_name = field.type_to_filter
         arr << "#{field_name}.#{field.column_name}"
         arr.concat(field.nested_fields.map { |nf| "#{field_name}.#{nf.column_name}" }) if field.nested_fields.present? end
      filters = Wf::Filter.where("account_id = ? and type in ('Itil::Filters::CustomProblemFilter','Itil::Filters::CustomChangeFilter',"\
                                 "'Itil::Filters::CustomReleaseFilter')", account.id)
      Itil::CustomFormField.delete_from_custom_filter(filters, field_names)
    end

    def clear_cache
      clear_change_fields_cache
      clear_problem_fields_cache
      clear_release_fields_cache
      clear_change_planning_fields_cache
    end

    def clear_application_insights(account)
      Cmdb::ApplicationInsight.where("account_id = #{account.id}").delete_all
    end

    def nullify_status_page_ref_id
      StatusPage::Ticket::CleanupWorker.enqueue
      StatusPage::Maintenance::CleanupWorker.enqueue
    end
end
