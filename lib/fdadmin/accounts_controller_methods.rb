# frozen_string_literal: true
module Fdadmin::AccountsControllerMethods

	APPROVED_MAX_API_LIMIT = 10000
	SIDEKIQ_ALL_QUEUES = "*"
	MAX_DAY_PASSES = 500

	def fetch_account_info(account)
		account_info = {}
		account_info[:name] = account.name
		account_info[:id] = account.id
		account_info[:full_domain] = account.full_domain
		account_info[:created_at] = account.created_at
		account_info[:sso_enabled] = account.main_portal_from_cache.sso_enabled
		account_info[:ssl_enabled] = account.ssl_enabled
		account_info
	end

	def switch_currency_ubx
		currency_name = Account.current.subscription.currency_name
		return ['error', 'Invalid currency. Please choose the valid currency'] if invalid_currency?
		response = Billing::Service::SubscriptionService.switch_currency(params[:new_currency])
		return ['notice', JSON.parse(response.body).dig('message')] if response.code != 200
		switch_currency_fs
		subscription = JSON.parse(response.body).deep_symbolize_keys
		failed_addons = subscription.dig(:subscription, :failed_addons)
		Rails.logger.info("Subscription response for currency switch for failed addon #{failed_addons}")
		if failed_addons.blank?
			message = Subscription::Currencies::Constants::SWITCH_CURRENCY_SUCCESS_MESSAGE
			['success', message]
		else
			failed_addon_ids = failed_addons.map { |addon| addon[:id] }
			show_currency = ( failed_addons.first[:failure_code] == Subscription::Currencies::Constants::ADDON_NOT_FOUND_FOR_NEW_CURRENCY ) ? params[:new_currency] : currency_name
			message = Subscription::Currencies::Constants::SWITCH_CURRENCY_FAILD_MESSAGE[failed_addons.first[:failure_code].to_sym]
			message += "(#{show_currency}):" + "#{failed_addon_ids.join(',')}"
			['notice', message]
		end
	end

	def fetch_assets_details(account)
		return account.itam_powered_from_device42? ? fsitiam_assets : native_assets(account)
	end

	def fetch_additional_settings(account)
		return {
					total: account.account_additional_settings_from_cache.additional_settings,
					pmt_banner_enabled: account.account_additional_settings_from_cache.additional_settings[:pmt_banner_enabled]
		}
	end

	def native_assets(account)
		{
			total: account.itil_subscription.total_assets,
			subscribed: account.itil_subscription.asset_limit,
			provider: 'ITAM - Classic',
			native_asset: true
		}
	end

	def fsitiam_assets
		fsitim_addon_usage = Billing::Service::ItimService.fetch_itim_usage_details
		{
			total: fsitim_addon_usage[:total_itim_consumed],
			subscribed: fsitim_addon_usage[:total_itim_count_including_free_and_paid].to_i,
			provider: 'Freshservice ITAM (D42)',
			native_asset: false
		}
	end

	def fetch_bg_details(account)
		return {
					sidekiq: account.bg_blacklists(:sidekiq),
					sidekiq_slow: account.bg_blacklists(:sidekiq_slow),
					shoryuken: account.bg_blacklists(:shoryuken_queues)
		}
	end

	def fetch_agents_details(account)
		it_agent_array = []
		business_agent_array = []
		copilot_agent_array = []
		build_agents_array(it_agent_array, business_agent_array, copilot_agent_array)
		{}.tap do |agents_details|
			agents_details[:free_agents] = account.subscription.free_agents
			agents_details[:subscribed_it_agent_limit] = subscribed_agents(false)
			agents_details[:full_time_it_agents] = full_time_agents_count(false)
			agents_details[:occasional_it_agents] = occasional_agent_count(false)
			agents_details[:occasional_business_agents] = occasional_agent_count(true)
			# code smell. Once ESM team added agent count and subscription count this should be changed.
			agents_details[:full_time_business_agents] = account.esm_cloud_type? ? account.full_time_agents.count : account.business_agent_count
			agents_details[:subscribed_business_agents] = account.esm_cloud_type? ? account.subscription.agent_limit : account.subscribed_business_agent_licenses
			agents_details[:total_agents] = account.agents_excluding_fw_support.count
			agents_details[:it_agents_detail] = it_agent_array
			agents_details[:agents_detail] = it_agent_array
			agents_details[:agent_limit] = account.subscription.agent_limit
			agents_details[:full_time] = account.full_time_agents.count
			agents_details[:business_agents_detail] = business_agent_array
			agents_details[:copilot_agents_detail] = copilot_agent_array
			agents_details[:subscribed_copilot_agents] = account.co_pilot_lic_count
			agents_details[:full_time_copilot_agents] = copilot_agent_array.select { |agent_hash| !agent_hash[:occasional] }.count
			agents_details[:occasional_copilot_agents] = copilot_agent_array.length - agents_details[:full_time_copilot_agents]
			agents_details[:full_time_it_fs_support_agents] = Account.current.er_fw_support_mode? ? full_time_fs_support_agents_count(false) : 0
		end
	end

	def fetch_subscription_account_details(account)
		return {
			state: account.subscription.state ,
			plan_name:account.subscription.subscription_plan.display_name,
			cloud_type: account.cloud_type,
			revenue: account.subscription.cmrr,
			next_renewal: account.subscription.next_renewal_at,
			amount: account.subscription.amount,
			billing_cycle: account.subscription.renewal_period
		}
	end

	def fetch_email_details(account)
		mail_array = []
		account.all_email_configs.collect do |em|
			mail_hash = {}
			mail_hash[:name] = em.name
			mail_hash[:reply_email] = em.reply_email
			mail_hash[:active] = em.active
			mail_array << mail_hash
		end
		mail_array
	end

	def fetch_portal_details(account)
		port_array = []
		account.portals.collect do |port|
			portal_hash = {}
			portal_hash[:name] = port.name
			portal_hash[:portal_url] = port.portal_url
			portal_hash[:language] = port.language
			port_array << portal_hash
		end
		port_array
	end

	def fetch_invoice_emails(account)
		invoice_mails = []
		account.invoice_emails.each do |email|
			invoice_mails << email
		end
	end

	def fetch_currency_details(account)
		return {
			name: account.currency_name,
			billing_site: account.subscription.currency_billing_site
		}
	end

	def fetch_ticket_details(account)
		ticket_array = []
		account.tickets.order('created_at desc').limit(5).each do |tkt|
			ticket_array << tkt.subject
		end
		return { ticket_count: account.tickets.count,
						 sample_tickets: ticket_array
						 }
	end

	def check_and_poll_from_sqs(existing_blacklisted_queues)
	  new_queues = params[:blacklist_sidekiq_queues].present? ? convert_param_to_array(params[:blacklist_sidekiq_queues]) : []
	  return if new_queues.include?(SIDEKIQ_ALL_QUEUES)
	  queues_removed = new_queues.empty? ? SIDEKIQ_ALL_QUEUES : (existing_blacklisted_queues - new_queues)
	  return if queues_removed.empty?
	  SidekiqWorker.enqueue(BgBlacklistPoller, {queue: queues_removed, skip_processing: params[:skip_processing]})
	end

	def fetch_account_mode(account)
		if account.msp?
			'FreshService for MSPs'
		elsif account.multi_account_msp_enabled?
			"Multi-Account MSP Mode (legacy)"
		elsif account.msp_enabled?
			"Single Account MSP Mode (legacy)"
		else
			"Service Desk Mode"
		end
	end

	def fetch_freshid_version(account)
		if account.freshid_org_v2_enabled?
			"FreshID V2"
		elsif account.freshid_enabled?
			account.freshid_v2_sso_migration? ? "FreshID V1 | Self-service migration UI enabled" : "FreshID V1"
		else
			account.freshid_v2_sso_migration? ? "FreshID V0 | Self-service migration UI enabled" : "FreshID V0"
		end
	end

	def fetch_freshid_account_info(account)
		begin
			freshid_account_summary = { organisation_url: "Not applicable", organisation_admins: "Not applicable", entrypoint_name: "Not applicable", entrypoint_auth_methods: "Not applicable", restricted_requester: "Not applicable", last_date_of_migration: "Not applicable" }
			freshid_v2_or_sso_migration_enabled = account.freshid_org_v2_enabled? || account.freshid_v2_sso_migration?
			if freshid_v2_or_sso_migration_enabled
				freshid_account_summary[:organisation_url] = account.organisation&.domain
				freshid_account_summary[:organisation_admins] = fetch_org_admins(account)
				freshid_account_summary[:entrypoint_name] = account.main_portal_from_cache&.entrypoint_name
				freshid_account_summary[:entrypoint_auth_methods] = fetch_auth_modes(account)
				freshid_account_summary[:restricted_requester] = restricted_requester_enabled(account)
				freshid_account_summary[:last_date_of_migration] = account.freshid_v2_sso_migration_details[:last_date] if account.freshid_v2_sso_migration?
			end
		rescue Exception => e
			NewRelic::Agent.notice_error(e, description: "Error while fetching freshid account summary for account #{account.id}")
			Rails.logger.error "Error while fetching freshid account summary for account #{account.id}\n#{e.message}\n#{e.backtrace.join("\n\t")}"
		end
		freshid_account_summary
	end

	def fetch_org_admins(account)
		freshid_account_id = account.freshid_account_id || account.freshid_v2_sso_migration_details[:freshid_account_id]
		response = Freshid::V2::Models::User.account_users(freshid_account_id, true)
		response[:users]&.map { |user| user[:email] }.join(', ')
	end

	def fetch_auth_modes(account)
		auth_mode_hash = {password: "Freshworks Login", google: "Google Login", sso: "SSO Login"}
		auth_modes = []
		auth_modes_for_portal = account.main_portal_from_cache&.get_auth_modes_for_entrypoint
		auth_modes_for_portal.each { |auth_mode| auth_modes << auth_mode_hash[auth_mode] }
		auth_modes.join(', ')
	end

	def restricted_requester_enabled(account)
		(account.freshid_v2_restricted_requester? || (account.freshid_phase3_enabled? && (account.msp_enabled? || account.multi_account_msp_enabled?))) ? "Enabled" : "Disabled"
	end

	def fetch_workato_client
	  @client ||= Workato::Client.new
	end

	private

	def switch_currency_fs
		subscription = Account.current.subscription
		Rails.logger.info "Currency Changed from #{subscription.currency_name} to #{params[:new_currency]} and UbxSubscriptionId:#{subscription.ubx_subscription_id}, CustomerID: #{subscription.customer_id}"
		subscription.set_billing_params(params[:new_currency])
		subscription.attributes = {customer_id: nil, ubx_subscription_id: nil}
		subscription.sneaky_save_and_clear_cache
		account.clear_ubx_vendor_id_from_cache
	end

	def build_agents_array(it_agent_array, business_agent_array, copilot_agent_array)
		account.agents_excluding_fw_support.each do |agent|
			agent_hash = {}
			agent_user = agent.user
			agent_hash[:email] = agent_user.email
			agent_hash[:active] = agent_user.active
			agent_hash[:occasional] = agent.occasional
			agent_hash[:is_admin] = agent_user.privilege?(:admin_tasks)
			agent_hash[:created_at] = agent.created_at
			agent_hash[:last_active] = agent_user.last_active
			copilot_agent_array << agent_hash if Account.current.freddy_copilot_addon? && agent_user.user_roles.includes(:role).exclude_archived_ws.any? { |user_role| user_role.role.co_pilot_abilities? }
			if account.esm_cloud_type? || agent.business_agent?
				business_agent_array << agent_hash
			else
				it_agent_array << agent_hash
			end
		end
	end

	def build_fs_support_configurations(account)
		{
			workspaces: fetch_workspaces(account),
			workspaces_roles: fetch_workspace_roles(account),
			account_roles: fetch_account_roles(account),
			expires_at: account.freshworks_support&.access_end_date,
			active: account.freshworks_support&.active? || false,
			approval_link: AppConfig['fs_support_agent']['create_service_catalog_link'],
			login_link: "https://#{account.organisation.domain}/login/support"
		}
	end

	def fetch_workspaces(account)
		workspace_ids = account.freshworks_support&.workspace_ids || []
		return [] if workspace_ids.blank?

		Account.current.workspaces_from_cache_by_display_ids.values_at(*workspace_ids).compact.map { |workspace| workspace[:name] }
	end

	def fetch_workspace_roles(account)
		workspace_wide_role_ids = account.freshworks_support&.workspace_wide_role_ids || []
		return [] if workspace_wide_role_ids.blank?
		Account.current.roles_from_cache.filter_map { |role| role.name if workspace_wide_role_ids.include?(role.id) }
	end

	def fetch_account_roles(account)
		account_wide_role_ids = account.freshworks_support&.account_wide_role_ids || []
		return [] if account_wide_role_ids.blank?
		Account.current.roles_from_cache.filter_map { |role| role.name if account_wide_role_ids.include?(role.id) }
	end

	def get_support_agents(account)
		support_agents = account.agents.includes(:user).where(agent_type: Agent.agent_types[:fs_support])
		support_agents.map { |agent| agent.user.email }
	end

	def occasional_agent_count(is_business_agent)
		show_agent_count?(is_business_agent) ? account.occasional_agents.count : 0
	end

	def full_time_agents_count(is_business_agent)
		show_agent_count?(is_business_agent) ? account.full_time_agents.count : 0
	end

	def full_time_fs_support_agents_count(is_business_agent)
		show_agent_count?(is_business_agent) ? account.full_time_fs_support_agents.count : 0
	end

	def subscribed_agents(is_business_agent)
		show_agent_count?(is_business_agent) ? account.subscription.agent_limit : 0
	end

	def show_agent_count?(is_business_agent)
		(account.esm_cloud_type? && is_business_agent) || (!account.esm_cloud_type? && !is_business_agent)
	end

	def invalid_currency?
		Account.current.subscription_from_cache.currency_name == params[:new_currency] || !Subscription::Currencies::Constants::BILLING_CURRENCIES.include?(params[:new_currency])
	end

  def get_instance_list
    instance_list = {}
    return instance_list unless Account.current.features_included?(:instance_management_enable) && Account.current.current_instance&.production?

    instance_list[:instance_count] = InstanceManagement::ClonedInstance.allowed_clone_limit
    instance_list[:data] = Account.current.cloned_instances.other_active_instances.each_with_object({}) do |instance, data|
      data[instance.cloned_account_id] = get_account_domain(instance.cloned_account_id)
    end

    instance_list
  end

  def fetch_remaining_esign_credits
	data = Metering::Helper.metering_method(:e_signature, :usage_detail)
	data[:left_trabs]
  end

  def get_account_domain(account_id)
    Sharding.select_shard_of(account_id) do
      Account.fetch_by_id(account_id).full_domain
    end
  end
end
