# frozen_string_literal: true

class Freshid::V2::FrAccountCreateByBundle < BaseWorker
  include FreshreleaseConfig

  sidekiq_options queue: :freshrelease, retry: 3, backtrace: true, failures: :exhausted

  sidekiq_retries_exhausted do |args|
    Rails.logger.debug "Retries exhausted for #{args}"
    account_id = args['account_id']
    Sharding.select_shard_of(account_id) do
      account = Account.fetch_by_id(account_id)
      account.make_current
      notify_error(account, args)
      destroy_fr_feature(account)
    end
  end
  ERROR_CREATE_FR_ACCOUNT_BY_BUNDLE = 'FRESH ID Bundle create/link anchor error'.freeze
  NEW_GEN_PM_EXCLUDED_PRIV_LIST = [:delete_own_projects, :delete_all_projects]
  # rubocop:disable Metrics/AbcSize
  def perform(args)
    @current_account = fs_current_account
    @current_account.reload # To fetch the FreshID Bundle ID Created
    @current_user = @current_account.all_users.find_by(id: args[:user_id])
    @current_user = @current_account.agents.first.user if @current_user&.agent.blank? && @current_account.is_sandbox?
    args.symbolize_keys!
    @bundle_id = @current_account.freshid_bundle_id
    @current_account.create_bundle_and_update_account unless @bundle_id
    create_fr_account(args)
    enable_erm_flags
  rescue StandardError => e
    Rails.logger.error "#{ERROR_CREATE_FR_ACCOUNT_BY_BUNDLE}, #{e.inspect} : #{args.inspect}"
    NewRelic::Agent.notice_error(e, {args: args, error_msg: ERROR_CREATE_FR_ACCOUNT_BY_BUNDLE})
    raise e
  rescue Exception => e
    Rails.logger.error "#{ERROR_CREATE_FR_ACCOUNT_BY_BUNDLE}, #{e.inspect} : #{args.inspect}"
    NewRelic::Agent.notice_error(e, {args: args, error_msg: ERROR_CREATE_FR_ACCOUNT_BY_BUNDLE})
  end
  # rubocop:enable Metrics/AbcSize
  class << self
    def destroy_fr_feature(account)
      account.remove_feature(:fr_project)
      extend(DropFeatureDataMethods).safe_send(:drop_fr_project_data, account)
    end

    def notify_error(account, args)
      mail_params = compose_mail(account, args['args'].present? ? args['args'][0] : args)
      topic = SNS['fr_pm_service_notification_topic']
      DevNotification.publish(topic, mail_params[:subject], mail_params[:email_body])
    end

    def compose_mail(account, options)
      customer =  account.users.find_by(id: options[:user_id])
      placeholder = { 'customer_name' => customer&.name,  'customer_email' => customer&.email,
                      'account_time_zone' => account.time_zone,  'account_url' => account.full_domain,
                      'cname' => account.main_portal_from_cache.portal_url, 'account_id' => account.id,
                      'org_url' => options[:org_domain], 'org_id' => options[:organisation_id],
                      'bundle_id' => account.freshid_bundle_id, 'pod_info' => PodConfig['CURRENT_REGION'],
                      'service_desk_name' => account.portal_name }
      template = fr_account_create_failure_message_template
      mail_params = {
          email_body: Liquid::TemplateWrapper.parse(template).render(placeholder).html_safe,
          subject: "Attention required!! FR account creation failed for customer #{customer&.email}"
      }
      mail_params
    end

    def fr_account_create_failure_message_template
      "Hi Team,\nFr account creation failed for account with id {{account_id}}. Please find the details below\n
       Account id: {{account_id}}
       Customer name: {{customer_name}}
       Customer email: {{customer_email}}
       Account timezone: {{account_time_zone}}
       Account URL: {{account_url}}
       Account CNAME: {{cname}}
       Organisation URL: {{org_url}}
       Organisation id: {{org_id}}
       Bundle id: {{bundle_id}}
       Pod info: {{pod_info}}\n\nRegards,\n{{service_desk_name}}"
    end
  end

  private

  def create_fr_account(args = {})
    return if @current_account.fr_app
    params = {}
    params[:action] = 'signup_account'
    params['setting'] = prepare_fr_account_params(args)
    Rails.logger.info "create fr account params #{params.inspect}"
    payload = {"product_api_key": @current_user.single_access_token }
    create_response = make_api(:signup_account, nil, params, payload)
    Rails.logger.info "create fr account api response #{create_response.inspect}"
    raise StandardError.new('Freshrelease account create failure') if create_response[:status] >= 400
    install_freshrelease( create_response[:body], params )
    # Upgrade existing account, without old gen PM,  to new gen pm
    Rails.logger.info "create fr account api response #{create_response.inspect}"
    migrate_to_new_gen_pm_roles(@current_account.roles) if args[:is_upgrade]
    migrate_agent_privs_to_new_gen_privs(@current_account.agents_from_cache) if args[:is_upgrade] && @current_account.agents_from_cache.present?
    Rails.logger.info "Create freshrelease account successful for account #{@current_account.id}"
  end

  def prepare_fr_account_params(args)
    account_name = @current_account.name.gsub(/\s+/, '')
    account_name = "#{account_name}service" if account_name.length < 3 # appending chars to avoid account creation failure at FR side.
    account_params = {
        "email": @current_user.email,
        "product_full_domain": @current_account.full_domain,
        "plan": @current_account.subscription.subscription_plan.name,
        "pod_info": args[:pod_region],
        "bundle_id": @bundle_id,
        "organisation_domain": args[:org_domain],
        "time_zone": @current_account.time_zone,
        "time_format": @current_account.time_format,
        "name": account_name,
        "account_id": @current_account.id,
        "system_user_id": @current_account.system_user_from_cache.id
    }
    account_params['date_format'] = AccountConstants::DATEFORMATS[@current_account.date_format] if !@current_account.is_sandbox?
    account_params['product_cname'] = @current_account.main_portal_from_cache.portal_url if @current_account.main_portal_from_cache.present?
    account_params['cloud_type'] = @current_account.subscription.cloud_type if @current_account.esm_cloud_type?
    account_params
  end

  def migrate_to_new_gen_pm_roles(old_roles)
    return unless old_roles.present?
    old_roles.each do |old_role|
      @masked_privileges = nil
      if old_role.default?
        cloud_type_roles = (Account.current.esm_cloud_type? ? (Helpdesk::Roles::ESSENTIAL_CORE_ROLES + Helpdesk::Roles::ESSENTIALS_DEFAULT_ROLES) : (Helpdesk::Roles::ESM_CORE_ROLES + Helpdesk::Roles::OTHER_DEFAULT_ESM_ROLES))
        roles = cloud_type_roles
        roles.reject! { |role| (role[0].eql?(Itil::RolesConstants::ONBOARDING_SUPERVISOR) && !Account.current.features_included?(:employee_onboarding)) || (role[0].eql?(Itil::RolesConstants::OFFBOARDING_SUPERVISOR) && !Account.current.features_included?(:offboarding)) || (role[0].eql?(Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME) && (!Account.current.er_executive_role? || !Account.current.features_included?(:executive_insights_role))) }
        migrated_privs = roles.find { |default_role| default_role[0] == old_role.name }&.second
        @masked_privileges = Role.privileges_mask(migrated_privs) if migrated_privs.present?
      else
        old_custom_role_privs = old_role.abilities
        migrated_privs = old_custom_role_privs - NEW_GEN_PM_EXCLUDED_PRIV_LIST
        @masked_privileges = Role.privileges_mask(migrated_privs)
      end
      old_role.update_column(:privileges, @masked_privileges) if @masked_privileges.present? # silent update to avoid unnecessary central payload
    end
  end

  def migrate_agent_privs_to_new_gen_privs(agents)
    return unless agents.present?
    agents.each do |agent|
      user = agent.user
      user.populate_privileges
      user.update( privileges_adv: user.privileges_adv)
    end
  end

  def enable_erm_flags
    Erm.config.temporary_features.each do |feature_name, feature_template|
      next unless feature_template['owners'].include?(:freshrelease) && Erm.enable_for_new_signups?(feature_name, @current_account.mode, false, account_plan: @current_account.subscription_from_cache&.plan_canon_name)

      Erm.enable(feature: feature_name, level: 'account', account_id: @current_account.id)
    end
  end
end
