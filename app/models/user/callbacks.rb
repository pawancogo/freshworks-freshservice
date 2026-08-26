class User
  module Callbacks
    extend ActiveSupport::Concern
  included do
    before_validation :discard_blank_email, :unless => :email_available?
    before_validation :downcase_email
    before_validation :set_business_calendar, if: -> { agent_or_pm_requester? }
    before_validation :set_work_schedule,  if: -> { agent_or_pm_requester? }
    before_create :set_workspace_users
    # commented below as now we need prevent agent roles 
    #before_update :destroy_user_roles, :if => :deleted?
    # before_update :relink_freshid_user, if: -> { email_changed? && !forgot? && !deleted? && freshid_v2_silent_migration_in_progress? && !freshid_org_v2_enabled_account? }

    before_create :populate_workspace_privileges
    before_update :backup_user_changes
    before_save :update_user_related_changes # TODO: Move to sobj and Need to handle as part of FS-209965

    # before_save :set_customer_privilege, :if => :customer?
    before_destroy :backup_freshid_uuid, prepend: true, if: -> { freshid_v2_silent_migration_in_progress? || freshid_user_exists? }

    validate :validate_spam_email, on: [:create, :update], if: :email_changed?, unless: [:current_user_verified?, :forgotten?]
    # after_commit :save_freshid_attributes!, on: :update, if: :freshid_v2_silent_migration_in_progress? # TODO: Need to handle as part of FS-209965
    after_destroy :remove_freshid_user, if: -> { freshid_v2_silent_migration_in_progress? || freshid_user_exists? } # remove below 2 lines - FRESHID V1 DEPRECATE.
    after_destroy :remove_fr_pm_license, if: :requester_with_pm_access?
    before_save :capture_emails_status # TODO: Move to sobj and Need to handle as part of FS-209965
    after_rollback :remove_freshid_user, if: :remove_freshid_user? # TODO: Need to handle as part of FS-209965

    after_commit :handle_journey_guest_user_email_update, on: [:update]
    after_commit :property_change_notify_agent, on: [:update, :destroy]
    after_commit :clear_user_acl_properties_cache, on: :update, if: :helpdesk_agent_updated?
    after_commit :update_dependency_im_configuration, if: :compute_dependency?
    after_commit :remove_user_portal_mappings, on: :update, if: -> { ::Account.current&.multiple_portals_itsm_enabled? && deleted? }
    after_commit :resync_requested_documents, on: :update, if: -> { should_resync_requested_documents? }

    # Maintain counter
    after_commit :decrease_user_counter, on: :destroy
    after_commit :destroy_ticket_responders, on: [:destroy], if: -> { agent? && ocs_in_sync? }
    after_commit :update_agent_availability, on: [:create, :update], if: :update_agent_availability?
    handle_sandbox_operation
    populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.email || instance.mobile || instance.phone || instance.name) }

    central_publishable central_target: :user, blueprint: ::UserBlueprint
    handle_associations_updated_at parent_entity: :agent, update_when: proc { agent? && work_schedule_changed? }, push_updated_at_to_central: false
  end


  def create_fid_user_on_update?
    (freshid_org_v2_enabled_account? || freshid_v2_silent_migration_in_progress?) && ( reactivating_contact? || reactivating_agent? || (changes.key?(:email) && changes[:email][0].nil? && !deleted?))
  end

  def update_user_privileges?
    # @department_head, @change_department_head is set in setter only if existing value for department_head, change_department_head is not matching with current value
    roles_changed? || !@department_head.nil? || requester_privs_changed? || !@change_department_head.nil? ||
      helpdesk_agent_changed? || @ticket_ws_head_ids_changed.present? || @requester_project_privileges_changed.present?
  end

  def clear_quest_cache
    clear_quests_cache_for_user(self)
  end

  def update_agent_caches
    clear_agent_caches if (agent? or helpdesk_agent_updated?)
    workspaces.each { |workspace| workspace.clear_workspace_agents_from_cache } if agent? && @model_changes.key?(:deleted)
  end

  def set_time_zone
    self.time_zone = account.time_zone if time_zone.nil? || validate_time_zone(time_zone) #by Shan temp
  end

  def set_time_format
    self.time_format = account.time_format if time_format.nil? || validate_time_format(time_format)
  end

  def handle_journey_guest_user_email_update
    return if !guest_user? || @model_changes['text_uc01'].blank?

    prev_email = @model_changes['text_uc01'][0].dig('user_preferences', 'jrny_guest_user_info', 'email')
    return if prev_email.blank?

    new_email = @model_changes['text_uc01'][1].dig('user_preferences', 'jrny_guest_user_info', 'email')
    return if new_email == prev_email

    tasks = ::Itil::ItTask.where(account_id: account_id, owner_id: id, taskable_type: Journey.name)
    return if tasks.blank?

    tasks.each do |task|
      ::Itil::Notifier.send_with_sidekiq(
        :send_journey_notification,
        ::Itil::EmailNotification::JRN_TASK_REASSINED,
        task,
        :owner,
        :agent_notification?,
        {
          skip_mod_owner: true,
          extra_recipients: prev_email
        }
      )
      ::Itil::Notifier.send_with_sidekiq(:send_journey_notification, ::Itil::EmailNotification::JRN_TASK_ASSINED, task)
    end
  end

  def populate_privileges
    return if @priv_update_for_sandbox_from_prod
    # @department_head is set in setter only if existing value for department_head is not matching with current value
    if customer?
      ::WorkspaceStrategies::Helpers::Contact.fetch('populate_workspace_privileges', self, true)
    else
      # saving worksapce privilege inorder to invoke populate_privileges_and_scopes callback which helps recalculating the privileges by using user roles
      workspace_privileges.each { |ws_privilege| ws_privilege.save! }
    end

    true
  end

  def update_association_es?
     Search::Association::User.update_association?(self)
  end

  def dept_specific_privilege?(dept_privilege)
    return false if dept_privilege.eql?(:change_department_head) && agent?
    dept_priv = instance_variable_get("@#{dept_privilege}")
    dept_priv || (dept_priv.nil? && privilege?(dept_privilege))
  end

  def customer_privileges_unchanged?
    customer? && department_privilege_unchanged? && @requester_project_privileges_changed.blank?
  end

  def workspace_privileges_unchanged?
    customer? && department_privilege_unchanged? && @requester_project_privileges_changed.blank? && @ticket_ws_head_ids_changed.blank?
  end

  def populate_workspace_privileges
    if customer?
      ::WorkspaceStrategies::Helpers::Contact.fetch('populate_workspace_privileges', self)
    else
      create_global_workspace_privilege unless customer_privileges_unchanged?
    end
  end

  def create_global_workspace_privilege
    # ESM_TODO: at few instances the account.global_workspace_from_cache returns nil as the class variable is not cleared properly. Need to address this during cleanup
    global_workspace = account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    # make_agent - in case if the requester is assigned privileges like projects / department tickets access,
    # workspace_privs might exist, hence adding a exists check before building.
    workspace_privileges.build({workspace_id: global_workspace.display_id, skip_clear_filters_cache_callback: id.nil?}) if global_workspace && !workspace_privileges.exists?({workspace_id: global_workspace.display_id})
  end

  def department_privilege_unchanged?
    @department_head.nil? && @change_department_head.nil?
  end

  def update_dept_head_priv_in_sandbox
    return unless account.has_sandbox?
    return if agent? ? @department_head.nil? : !saved_change_to_privileges_adv?
    prod_account = account
    prod_user = self
    begin
      Sharding.select_sandbox_shard do
        sandbox_account = Account.fetch_by_id(prod_account.sandbox_account_id).make_current
        user = sandbox_account.users.find_by(id: prod_user.id)
        return if user.blank?
        @priv_update_for_sandbox_from_prod = true
        if user.agent?
          update_agent_dept_head_priv_in_sandbox(prod_user.department_head?, user)
        else
          prod_user.agent? ? update_agent_dept_head_priv_in_sandbox(prod_user.department_head?, user) : update_req_priv_in_sandbox(prod_user, user)
        end
         @priv_update_for_sandbox_from_prod = false
      end
    rescue => e
      NewRelic::Agent.notice_error(e)
    ensure
      Account.reset_current
      prod_account.make_current
    end
  end

  def update_agent_dept_head_priv_in_sandbox(is_prod_user_dept_head, user)
    if is_prod_user_dept_head
      return if user.department_head?
      new_priv = user.privileges_adv
      new_priv[:gl] = (new_priv[:gl].to_i | ::Role.privileges_mask([:department_head])).to_s
      user = ::UserUpdateService.new({user_params: { privileges_adv: new_priv }, user_id: user.id}).call
      user
    else
      return unless user.department_head?
      privilege_data = user.scoped_abilities[::User::SCOPE_MAPPING_TOKEN_BY_KEY[:gl]]
      privilege_data.delete(:department_head)
      new_priv = user.privileges_adv
      new_priv[:gl] = Role.privileges_mask(privilege_data).to_s
      user = ::UserUpdateService.new({user_params: { privileges_adv: new_priv }, user_id: user.id}).call
      user
    end
  end

  def update_req_priv_in_sandbox(prod_user, user)
    new_priv = user.privileges_adv
    new_priv[:gl] = prod_user.privileges_adv[:gl]
    ::UserUpdateService.new({user_params: { privileges_adv: new_priv }, user_id: user.id}).call
  end

  def destroy_user_roles
    priv_value = department_head? ? ::Role.privileges_mask([:department_head]).to_s : '0'
    ::User::SCOPE_MAPPING_KEY_BY_TOKEN.each { |_token, key| privileges_adv[key] = ((key == :gl) ? priv_value : '0') }
    self.roles.clear
  end

  def set_language
    self.language = account.language if language.nil? || validate_language(language)
  end

  def filter_custom_date
    custom_fields_data = {}.tap do |hash|
      @central_changes.fetch("custom_fields", {}).map do |cf, cf_change|
        value = [nil, nil]
        if cf.to_s.include?("cf_date")
          (0..1).each do |i|
            value[i] = custom_date_time_zone(cf_change[i], Account.current.date_type(:default_system_format)) if !cf_change[i].nil?
            cf_change[i] = value[i]
          end
        end
        hash[cf] = cf_change unless cf.to_s.include?("cf_date") && value[0] == value[1]
      end
    end
    @central_changes["custom_fields"] = custom_fields_data if @central_changes.key?("custom_fields")
    @central_changes.except!("custom_fields") if @central_changes.fetch("custom_fields", {}).empty?
  end

  def add_location_change(changes)
    location_change = {}.tap { |hash| account.cmdb_locations.select(:id, :name).where(id: changes.compact).map { |location| hash[location&.id] = location } }
    { location_name: [location_change[changes[0]]&.name, location_change[changes[1]]&.name] }
  end

  def add_reporting_manager_change(changes)
    reporting_manager_name_change = [nil, nil]
    reporting_manager_email_change = [nil, nil]
    reporting_manager_change = {}.tap { |hash| account.users.select(:id, :name, :email).where(id: changes.compact).map { |reporting_manager| hash[reporting_manager&.id] = reporting_manager } }
    (0..1).each do |i|
      reporting_manager_name_change[i] = reporting_manager_change[changes[i]]&.name
      reporting_manager_email_change[i] = reporting_manager_change[changes[i]]&.email
    end
    { reporting_manager_name: reporting_manager_name_change, reporting_manager_email: reporting_manager_email_change }
  end

  def add_location_reporting_manager(changes)
    return changes if changes.blank?
    changes.merge!(add_location_change(changes["location_id"])) if changes.key?("location_id")
    changes.merge!(add_reporting_manager_change(changes["reporting_manager_id"])) if changes.key?("reporting_manager_id")
    changes
  end

  def remove_workspace_data(model_changes)
    model_changes = model_changes.deep_dup
    model_changes["roles"].each do |operation, arr_of_roles|
      model_changes["roles"][operation] = arr_of_roles.map { |role| role.except("workspace_id", "workspace_name") }
    end
    model_changes
  end

  def pm_access_changes
    pm_abilities = [:view_projects, :manage_own_projects, :work_on_projects, :view_manage_project_task_reports]
    old_pm_abilities = @old_project_privileges || []
    new_pm_abilities = @requester_project_privileges || []
    privilege_changes = {}
    pm_abilities.each do |pm_ability|
      new_ability = new_pm_abilities.include?(pm_ability)
      old_ability = old_pm_abilities.include?(pm_ability)
      privilege_changes[pm_ability] = [old_ability, new_ability] if new_ability != old_ability
    end
    privilege_changes.present? ? { project_management_access: privilege_changes } : {}
  end

  def add_params_to_model_changes(changes)
    changes = add_location_reporting_manager(changes)
    changes.merge!(pm_access_changes) unless agent?
    changes
  end

  def push_to_central_v2(params = collect_properties_v2, options = {})
    if agent? && transaction_include_any_action?([:update]) && @central_changes.present? && !@central_changes.key?("helpdesk_agent")
      agent_params = agent.collect_properties_v2
      filter_custom_date
      # workspace id and name addition in role change hash should not affect agent payload so we're removing it
      changes = @central_changes.key?("roles") ? remove_workspace_data(@central_changes) : @central_changes
      agent_params[:central_changes][:model_changes] = changes || {}
      agent_params[:central_operation] = options[:action] if options[:action]
      super(agent_params)
      generate_event_id
      ((options[:action] == :destroy) ? @central_changes.delete(:deactivated) : @central_changes.delete(:reactivated)) if options[:action]
    end
    # user table should also go to central when privileges etc are updated
    @central_changes.delete(:agent_scopes_adv) if @central_changes&.key?(:agent_scopes_adv)
    changes = @central_changes || {}
    changes = add_params_to_model_changes(changes)
    params[:central_changes][:model_changes] = changes
    super(params)
  end

  def push_deleted_contact_field_to_central(deleted_custom_fields)
    params = collect_properties_v2
    params.merge!({ event_uuid: generate_event_id })
    custom_field_model_changes = deleted_custom_fields.each_with_object({}) { |deleted_field, result|  result[deleted_field['column']] = [::Enrichment::Constant::DONT_CARE_VALUE, nil] }
    params[:central_changes][:model_changes] = { custom_fields: custom_field_model_changes }
    central_obj = FreshpipeServices::PushToCentral.new(:central_v2)
    # when a custom field got deleted, all the user data for the field is getting nullified we don't want to mention audit log for each nullified entry
    params[:event_info][:meta].delete(:hypertail_requester_accept) if params.dig(:event_info, :meta, :hypertail_requester_accept)
    central_obj.build_payload(params)
    central_obj.payload[:payload][:model_properties][:custom_fields].concat(deleted_custom_fields) if central_obj.payload.dig(:payload, :model_properties, :custom_fields)
    central_obj.payload.merge!({ skip_payload_building: true })
    central_obj.perform(central_obj.payload)
  end

  def push_to_central_v2?
    return true if central_v2_operation.eql?(:destroy)
    collect_model_changes_v2 if @central_changes.blank?
    @central_changes.present?
  end

  def update_agent_availability
    return unless agent?
    agent.update_availability
  end

  def collect_properties_v2(options = {})
    options[:meta] = {}
    options[:meta][:hypertail_requester_accept_exceptional] = true if options.dig(:hypertail_requster_exceptional_accept).present?
    options[:meta][:tmp_custom_fields_new_format] = BaseRedis.key_exists?(::Redis::RedisKeys::USER_CENTRAL_PAYLOAD_NEW)
    params = super(options)
    params[:central_properties][:freddy_copilot] = options[:freddy_copilot_license] if options[:freddy_copilot_license]
    # Adding this to check agent is created or not before central update send
    params[:central_properties][:workspace_filter] ||= ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID unless agent?
    params[:check_publish_dependency] = :is_agent if agent? && transaction_include_any_action?([:create]) && agent.blank?
    params
  end

  # this will be invoked from PublishDependencyCheck worker
  def publish_dependency_resolved?(check)
    agent.present? if check.to_s == 'is_agent'
  end

  # Sandbox Sync related callbacks starts here

  def handle_sb_pre_modify
    backup_user_changes
    populate_privileges
    update_user_related_changes
  end

  def handle_sb_pre_create
    backup_user_changes
    populate_privileges
    update_user_related_changes
  end

  def trigger_sb_post_delete
    destroy_user_departments
    destroy_user_cabs
    cancel_approvals
    trigger_sb_central_changes
    update_version_timestamp
  end

  def trigger_sb_post_create
    create_freshid_user if freshid_enabled_agent?
    clear_agent_caches if agent?
    delete_if_limit_reached if requester_for_free_plan?
    handle_freshid_auth if freshid_enabled_agent? && freshid_authorization&.uid
    update_version_timestamp
  end

  def trigger_sb_post_modify
    destroy_associated_delegations
    update_agent_caches
    # handle_forget_user_callbacks if forgotten?
    handle_fresh_id_callbacks if freshid_enabled_agent?
    clear_quest_cache if saved_change_to_language?
    handle_analytics_callbacks if helpdesk_agent_updated?
    update_version_timestamp
    # handle_analytics_option_callbacks if preferences[:privacy] && preferences[:privacy].key?(:analytics_disabled)
  end

  def trigger_sb_central_changes
    collect_model_changes_v2
    push_to_central_v2
  end

  # Any updates to the attributes mentioned in update_user_keys will trigger a callback to update details in OCS
  # Since agent forget will convert agent to requester first and then forget, we are skipping the callbacks since it is handled separately
  # Reactivation of user is handled here, deactivation is handled separately
  def update_ocs_user
    update_user_keys = %w(name phone mobile email string_uc02 helpdesk_agent deleted) & @model_changes.keys
    return if via_forgot || deleted? || update_user_keys.blank?
    destroy_ticket_responders if helpdesk_agent_previously_changed? && !agent?
    Ocs::Worker::UpdateUser.enqueue(::UserBlueprint.render_as_hash(self, view: :ocs_internal))
  end

  def clear_privilege_group_cache
    MemcacheKeys.delete_from_cache(MemcacheKeys.multi_key(:privilege_groups, account_id, id))
    remove_instance_variable(:@privilege_groups_from_cache) if defined?(@privilege_groups_from_cache)
  end
  # Sandbox Sync related callbacks ends here

  def clear_privileged_workspaces_cache
    MemcacheKeys.clear_with_cas(MemcacheKeys.multi_key(:privileged_workspaces, account_id, id))
    remove_instance_variable(:@privileged_workspaces_from_cache) if defined?(@privileged_workspaces_from_cache)
    return unless account.er_rbac_fid_read_api? || account.er_rbac_read_shadow_mode?
    MemcacheKeys.clear_with_cas(MemcacheKeys.multi_key(:privileged_workspaces_platform, account_id, id))
    remove_instance_variable(:@privileged_workspaces_from_platform_cache) if defined?(@privileged_workspaces_from_platform_cache)
  end

  def clear_workspace_privileges_from_cache
    MemcacheKeys.clear_with_cas(MemcacheKeys.multi_key(:workspace_privileges, account_id, id))
    remove_instance_variable(:@workspace_privileges) if defined?(@workspace_privileges)
  end

  def revoke_roles_and_workspaces
    revoke_roles_and_workspaces_of_user
  end

  def revoke_roles_and_workspaces_of_user(agent_id = nil)
    unless helpdesk_agent?
      Account.current.decr_co_pilot_usage if co_pilot_user?
      user_roles.each(&:delete_freshid_user_role_mapping) if Account.current.er_rbac_platform_integration?
      roles.clear
    end
    if pm_access?
      privileges_destroy(true, agent_id)
      update_fr_pm_license_user_list
    else
      privileges_destroy(false, agent_id)
    end
  end

  def co_pilot_user?
    ::Account.current.freddy_copilot_addon? && user_roles.includes(:role).exclude_archived_ws.any? { |user_role| user_role.role.co_pilot_abilities? }
  end

  def current_user_verified?
    return true if User.current.nil?
    User.current.user_emails&.primary&.first&.verified
  end

  def can_update_freshid_user_type?
    (converted_to_contact? || converted_to_agent?) && (restricted_requester_account? || (account.freshid_phase3_enabled? && (account.msp_enabled? || account.multi_account_msp_enabled?)))
  end

  def update_fm_lead
    return unless Rails.env.production? && email == account.admin_email
    SidekiqWorker.enqueue(::Interstellar::SubscriptionEventsWorker, { event: :account_activated })
  end

  def destroy_freshid_user?
    (destroy_freshid_user_condition? && ( freshid_org_v2_enabled_account? || freshid_v2_silent_migration_in_progress? )) ||
      (freshid_enabled_account? && (converted_to_contact? || deactivating_agent?))
  end

  def reset_business_calendar
    self.business_calendar_id = nil
  end

  def can_reset_business_calendar?
    business_calendar_id.present? && (converted_to_requester? || !(agent_or_pm_requester?))
  end

  def remove_freshid_user?
    if transaction_include_any_action?([:update])
      freshid_enabled_account? && converted_to_agent?
    elsif transaction_include_any_action?([:create])
      (has_email? && freshid_org_v2_enabled_account? && !account.users.exists?(email: email)) || freshid_enabled_agent?
    end
  end

  def collect_saved_changes
    @model_changes ||= saved_changes
  end

  def clear_agent_caches
    clear_agent_list_cache
    clear_agent_name_cache if @model_changes.key?(:name)
    clear_deactivated_agent_cache if @model_changes.key?(:deleted)
  end

  def can_reset_work_schedule?
    work_schedule_id.present? && (converted_to_requester? || !(agent_or_pm_requester?))
  end

  def reset_work_schedule
    self.work_schedule_id = nil
  end

  def populate_work_schedule
    set_work_schedule
  end

  def handle_analytics_callbacks
    return if agent? && !deleted?
    @reports_transfer_user_id.present? ? analytics_reports_transfer : delete_analytics_user
  end

  # destroying forgotten user data from search on update
  def destroy_es_index_on_user_forgot
    update_es_index
    remove_es_document
  end

  def remove_fr_pm_license
    BaseRedis.srem(::Itil::RedisKeys::REQUESTER_FR_PM_LICENSE_USERS % { account_id: Account.current.id }, id)
  end

  def notify_on_api_key_enablement
    return if Current::PartnerMigration.partner_migration_enabled?
    return if Account.current.im_sandbox? && !(Account.current.cloned_instance && Account.current.cloned_instance.completed?)
    notification_type = get_api_enablement_notif_type
    return if notification_type.blank?
    portal_or_account = resolve_portal_for_api_key_notification
    portal_name = portal_or_account.portal_name
    SecurityEmailNotification.send_with_sidekiq(:agent_mail_api_key_enablement, self, { notification_type: notification_type, portal_name: portal_name })
    return if BaseRedis.key_exists?(Redis::RedisKeys.key(:skip_admin_api_key_enablement_alert, Account.current.id))
    enablement_action = api_key_enabled? ? 'enabled' : 'disabled'
    subject = "mailer_notifier.security_notification.admin_notify_api_key_#{enablement_action}_subject"
    notify_admins(self, subject, 'admin_notify_api_key_enablement', [], { user_email: get_name_for_email, enablement_action: enablement_action, portal_name: portal_name })
  end

  def increase_user_counter
    SidekiqWorker.enqueue(UpdateModuleCounter, {module: 'user', action: 'incr'}) if BaseRedis::SpamWatcher.key_exists?(Redis::RedisKeys::USER_INDEX_OFFSET_RESTRICTION) || Account.current.user_api_offset_restriction? || NewFeature.greater_than?(:user_api_offset_restriction, Account.current.id)
  end

  def decrease_in_process_add_request
    return if customer? || (transaction_include_any_action?([:update]) && !converted_to_agent?)
    %w(it_agent business_agent).each do |agent_type|
      key = Redis::RedisKeys.key("#{agent_type}_addition_in_process_count".to_sym, account_id)
      BaseRedis.decr_key_with_expiry(key, 60) if BaseRedis.key_exists?(key) # key expires in 60 seconds (1 min)
    end
  end

  def parse_model_changes(changes)
    convert_custom_field_changes_format(changes)
  end

  def set_contact_name
    if self.name.blank? && email_obtained.present?
      self.name = (email_obtained.split("@")[0]).capitalize
    end
  end

  protected

  def discard_blank_email
    self[:email] = nil
  end

  def downcase_email
      self.email = email.downcase if email
  end

  def name_from_email
    (email_obtained.split("@")[0]).capitalize
  end
  
  def email_obtained
    self[:email]
  end

  def update_user_related_changes
    current_changes = changes.dup
    # When an agent is updated via FreshID path, a second save (e.g. get_fid_user#save!) can run and
    # only have perishable_token (or similar) in changes, wiping the first save's name/email/address/etc.
    # Merge previous @model_changes into current so we keep all first-save attributes for central/audit.
    # Current save wins for overlapping keys; any key only in first save is preserved.
    if @model_changes.present?
      @model_changes.each do |k, v|
        next if current_changes.key?(k) || (k.respond_to?(:to_s) && current_changes.key?(k.to_s))
        current_changes[k] = v
      end
    end
    @model_changes = current_changes
    # Merging reporting_manager changes with user model changes
    # Using long_uc01 directly.
    if flexifield.changed? && flexifield.changes.key?(:long_uc01)
      @model_changes.merge!({ reporting_manager_id: flexifield.changes[:long_uc01] })
    end
    @model_changes.merge!({custom_fields: user_custom_fields_changes }) if flexifield.changed?

    # email changed property to model_changes
    @model_changes[:email_changed] = [false, true] if email_changed? || user_emails.detect { |ue| ue.new_record? || ue.marked_for_destruction? }.present?
    if deleted_emails.present?
      @model_changes[:deleted_emails] = deleted_emails.collect { |ue| ::UserEmailBlueprint.render_as_hash(ue, view: :associated_skeleton) }
    else
      req_deleted_emails = user_emails.collect { |ue| ::UserEmailBlueprint.render_as_hash(ue, view: :associated_skeleton) if ue.marked_for_destruction? }.compact
      @model_changes[:deleted_emails] = req_deleted_emails if req_deleted_emails.present?
    end
    # @model_changes.symbolize_keys!
    @model_changes
  end

  def set_business_calendar
    return if business_calendar_id || account_id.nil? || Account.current.nil? || system_user? || !Account.current.workload_management_enabled?
    self.business_calendar_id = Account.current.default_business_calendar&.id
  end

  def set_work_schedule
    return if work_schedule_id || account_id.nil? || Account.current.nil? || system_user? || !Account.current.work_schedule_enabled?
    self.work_schedule_id = Account.current.default_work_schedule&.id
  end

  def set_workspace_users
    # ITSM: strictly_global? is true, each user created will have entry in workspace users table.
    # MSP: strictly_local? is true, handled if contact comes from support portal without workspace.
    # Skip if workspace_users already has records (e.g., set by controller via workspace_users_attributes)
    return if workspace_users.any? && ::Account.current.multiple_portals_itsm_enabled?

    if strictly_global? || (global? && !valid_workspace_id?)
      self.workspace_users_attributes = {workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s}
    elsif strictly_local? && !agent? && (tagged_workspace_id.blank? || !valid_workspace_id?)
      self.workspace_users_attributes = {workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID.to_s}
    end
  end

  def valid_workspace_id?
    account.workspaces_from_cache.exists?(display_id: tagged_workspace_id)
  end

  def mod
    :associated_users
  end

private

  def user_custom_fields_changes
    custom_fields_changes = flexifield.changes.except(:cf_text_blob)
    custom_fields_changes.merge!(tiny_text_blob_changes)
    custom_fields_changes
  end

  def tiny_text_blob_changes
    blob_changes = {}
    return blob_changes unless flexifield.changes[:cf_text_blob]

    old_blob = flexifield.changes[:cf_text_blob].first || {}
    new_blob = flexifield.cf_text_blob || {}

    # Check for changes in existing keys
    old_blob.each do |key, old_value|
      new_value = new_blob[key]
      blob_changes[key] = [old_value, new_value] if old_value != new_value
    end

    # Check for new keys
    new_blob.each do |key, new_value|
      blob_changes[key] = [nil, new_value] unless old_blob.key?(key)
    end

    blob_changes
  end

  def collect_model_changes_v2
    unless agent? || @user_assumed.nil?
      @central_changes = {@user_assumed ? :assumed_agent : :reverted_agent => [@actor.original_user_name, name]}
      return @central_changes
    end
    @central_changes = @model_changes.deep_dup
    if self.forgotten?
      @central_changes[:forgotten] = @central_changes[:delta].reverse
    end
    @central_changes = @central_changes.merge(detect_name_changes)
    @central_changes.merge!({ roles: @agent_role_changes.clone}) if @agent_role_changes.present?
    @central_changes.merge!({ agent_scopes_adv: @agent_scope_changes.clone }) if @agent_scope_changes.present?
    @central_changes = @central_changes&.except('persistence_token', 'single_access_token') if %w(persistence_token, single_access_token).any? { |key| @central_changes&.key?(key) }
    unless agent?
      secondary_emails_changes = build_secondary_emails_changes
      @central_changes.merge!({ emails: secondary_emails_changes }) if secondary_emails_changes.present?
      @central_changes.merge!(change_department_head: [!@change_department_head, @change_department_head]) unless @change_department_head.nil?
      @central_changes.merge!(parent_user_info)
      unless @model_changes[:deleted].nil? || forgotten?
        if @model_changes[:deleted][0]
          @central_changes.merge!(reactivated: true)
        else
          @central_changes.merge!(deactivated: true)
        end
      end
    end
    @central_changes
  end

  def handle_fresh_id_callbacks
    create_freshid_user if converted_to_agent?
    destroy_freshid_user if converted_to_contact?
    relink_freshid_agent if email_changed? && freshid_enabled_agent?
    handle_freshid_auth if (converted_to_agent? || email_changed?) && freshid_authorization&.uid
  end

  def handle_freshid_auth
    agent = account.technicians.find_by(email: email)
    agent.create_freshid_authorization(uid: freshid_authorization.uid)
  end

  def handle_forget_user_callbacks
    capture_audit_changes_for_privacy({forget: true})
    options = {agent: true} if agent?
    ::ServiceObjects::User::Forget.new(self, options).handle_sb_forget_callbacks

  end

  def handle_analytics_option_callbacks
    @model_changes = nil
    key = analytics_disabled? ? :opt_out_of_analytics : :opt_in_for_analytics
    handle_audit_changes_for_privacy(key)
  end

  def validate_time_zone time_zone
    !(ActiveSupport::TimeZone.all.map(&:name).include? time_zone)
  end

  def validate_time_format time_format
    !(FsTimeFormat::TIME_FORMATS.value? time_format)
  end

  def validate_language language
    !(I18n.available_locales.include?(language.to_sym))
  end

  def agent_upgrade_transaction?
    @model_changes[:helpdesk_agent].is_a?(Array) &&
      @model_changes[:helpdesk_agent][0] == false &&
      @model_changes[:helpdesk_agent][1] == true
  end

  def params_for_agent
    model_changes_for_audit = detect_name_changes
    if @agent_role_changes.present?
      model_changes_for_audit.merge!({roles: @agent_role_changes.clone})
      @agent_role = model_changes_for_audit
      @agent_role_changes = nil # reset for the current instance
    end
    if @agent_scope_changes.present?
      model_changes_for_audit.merge!({ agent_scopes_adv: @agent_scope_changes }) if agent?
      @agent_scope_changes = nil # reset for the current instance
    end
    central_skeleton(self.agent, @actor, model_changes_for_audit)
  end

  def detect_name_changes
    return nil unless @model_changes
    update_name_params = @model_changes.clone
    update_name_params = update_name_params.except(::User.last_name, :name)
    if @model_changes.key?(:name)
      update_name_params[:first_name] = [
          @old_first_name,
          first_name
      ]
    end
    if @model_changes.key?(::User.last_name)
      update_name_params[:last_name] = [
        @old_last_name || "''",
        last_name
      ]
    end
    update_name_params
  end

  def central_skeleton(object, actor, central_skeleton_changes)
    {
      properties: {
        id: object&.id,
        name: self.name,
        email: self.email,
        ip_address: Thread.current[:client_ip],
      },
      actor: {
        id: actor.id,
        name: actor.name,
        type: actor.type
      },
      action_epoch: Time.now.utc.to_f,
      event_uuid: self.event_uuid,
      changes: central_skeleton_changes
    }
  end

  def delete_analytics_user # agent deletion or agent to requester conversion updates - without transfer ownership of reports
    if @report_count_failed
      Rails.logger.warn "Restricting analytics user deletion for user: #{id} of acc: [#{Account.current.id}] due to analytics reports count API failure"
      return
    end
    params = { id: id, email: email }
    SidekiqWorker.enqueue(::Itil::AnalyticReports::UserDeletion, params)
  end

  def analytics_reports_transfer # agent deletion or agent to requester conversion - reports transfer
    params = { from_user: { id: id, email: email}, to_user_id: @reports_transfer_user_id }
    SidekiqWorker.enqueue(::Itil::AnalyticReports::ReportsTransferAndUserDeletion, params)
  end

  def update_version_timestamp?
    # Update version only if
    # 1. agent converted to requester or vice versa
    # 2. Agent & updated properties include name string_uc02(last_name) email deleted phone mobile. Only these properties are rendered in the Ember::Bootstrap#agents_groups API
    # 3. Agent & Destroyed. - Since @model_changes would be nil for destroy. Needed when we purge through scripts
    @model_changes&.include?(:helpdesk_agent) || (agent? && @model_changes && %i[name string_uc02 email deleted phone mobile].any? { |prop| @model_changes.include?(prop) }) || (agent? && destroyed?)
  end

  def custom_write_params
    @custom_write_params ||= ::Search::Association::User.fetch_custom_write_params(self)
  end

  def validate_spam_email
    return if email.nil?
    errors.add(:base, I18n.t("activerecord.errors.messages.email_invalid")) if SpamWatcher::Analyser.check_spam_email_domain?(email)
  end

  def user_convert_to_agent?
    @central_changes&.dig(:helpdesk_agent).kind_of?(Array) && @central_changes[:helpdesk_agent][1]
  end

  def parent_user_info
    update_parent_info = {}
    if @central_changes.key?(:string_uc04)
      parent_user = ::Account.current.users.find_by(id: @central_changes[:string_uc04][1])
      update_parent_info[:parent_name] = [
          nil,
          parent_user.name
      ]
      update_parent_info[:parent_email] = [
          nil,
          parent_user.email
      ]
    end
    update_parent_info
  end

  def build_secondary_emails_changes
    changes = {}
    changes[:added] = @secondary_emails_added.uniq if @secondary_emails_added.present?
    changes[:removed] = @secondary_emails_removed.uniq if @secondary_emails_removed.present?
    changes
  end

  def capture_emails_status
    new_secondary_emails = emails - [email]
    old_secondary_emails = secondary_emails.split(',').map(&:strip)
    @secondary_emails_removed = user_emails.collect { |ue| ue.email if ue.marked_for_destruction? }.compact
    @secondary_emails_added = new_secondary_emails - old_secondary_emails - @secondary_emails_removed
  end

  def resolve_portal_for_api_key_notification
    if ::Account.current.multiple_portals_itsm_enabled?
      ::Email::PortalResolver.resolve(resolution_type: :global_module, recipient: self)
    else
      ::Portal.current || ::Account.current
    end
  end

  def get_api_enablement_notif_type
    if transaction_include_any_action?([:create]) && api_key_enabled?
      ::EmailNotification::AGENT_API_KEY_ENABLED
    elsif transaction_include_any_action?([:update]) && @all_changes && @all_changes.key?(:api_key_enabled)
      api_key_enabled? ? ::EmailNotification::AGENT_API_KEY_ENABLED : ::EmailNotification::AGENT_API_KEY_DISABLED
    end
  end

  def decrease_user_counter
    SidekiqWorker.enqueue(::UpdateModuleCounter, {module: 'user', action: 'decr'}) if BaseRedis::SpamWatcher.key_exists?(::Redis::RedisKeys::USER_INDEX_OFFSET_RESTRICTION) || Account.current.user_api_offset_restriction? || NewFeature.greater_than?(:user_api_offset_restriction, Account.current.id)
  end

  def get_associated_model_changes
    @all_changes.keys.map(&:to_s)
  end

  def destroy_ticket_responders
    SidekiqWorker.enqueue(::Ticket::TicketRespondersDestroyWorker, { object_id: id, object_name: name, object_type: :user })
  end

  def work_schedule_changed?
    @central_changes.present? && @central_changes.key?(:work_schedule_id)
  end

  def update_agent_availability?
    Account.current.itsm_agent_availability? && agent? && agent.schedule_based_availability_update? && availability_conditions_changed?
  end

  def availability_conditions_changed?
    # Recalculate an agent's availability on the following scenarios
    # - work schedule has changed
    # - agent has been reactivated (deleted changed to false)
    # - agent has been unblocked (blocked changed to false)
    work_schedule_changed? || (saved_change_to_deleted? && !deleted) || (saved_change_to_blocked? && !blocked)
  end

  def remove_user_portal_mappings
    user_portal_mapping&.destroy!
  end

  def should_resync_requested_documents?
    name_previously_changed? && Account.current.esm_doc_list_view?
  end

  def resync_requested_documents
     old_name = name_previously_was
    new_name = name

    DocumentGenerator::Services::RequestedDocumentResync.new(
      account_id: account_id,
      where_conditions: { user_id: id },
      field_name: :requester_name,
      old_value: old_name,
      new_value: new_name,
      error_context: 'User (requester)'
    ).call
  end
  end
end
