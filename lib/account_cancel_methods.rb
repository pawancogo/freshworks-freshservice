module AccountCancelMethods
  include Sandbox::Utils

  URGENT_PRIORITY_STATUS_FD = 4.freeze
  FD_OPEN_STATUS = 2
  FD_TICKETS_URL = '/api/channel/v2/tickets'.freeze

  CANCEL_REASONS = [
    [ :expensive, 'accounts.cancel.leaving_reasons.expensive.title',  'accounts.cancel.leaving_reasons.expensive.text' ],
    [ :features,  'accounts.cancel.leaving_reasons.features.title',   'accounts.cancel.leaving_reasons.features.text' ],
    [ :changes,   'accounts.cancel.leaving_reasons.changes.title',    'accounts.cancel.leaving_reasons.changes.text' ],
    [ :adoption,  'accounts.cancel.leaving_reasons.adoption.title',   'accounts.cancel.leaving_reasons.adoption.text' ],
    [ :support,   'accounts.cancel.leaving_reasons.support.title',    'accounts.cancel.leaving_reasons.support.text' ],
    [ :other,     'accounts.cancel.leaving_reasons.other.title',      'accounts.cancel.leaving_reasons.other.text']
  ]

  CANCEL_REASONS_BY_OPTIONS = CANCEL_REASONS.map(&:first).freeze
  CANCEL_REASONS_BY_TITLE = Hash[CANCEL_REASONS.map { |i| [i[0], i[1]] }].freeze
  CANCEL_REASONS_BY_TEXT = Hash[CANCEL_REASONS.map { |i| [i[0], i[2]] }].freeze

  CANCEL_REQUIRED_PARAMS = [:name, :email].freeze
  CANCEL_ALLOWED_PARAMS = [:reason_text].freeze

  private

  def create_fd_churn_ticket(params)
    req_options = { rest_url: FD_TICKETS_URL, method: 'post', body: construct_ticket_params(params) }
    freshdesk_request(req_options)
  end

  def construct_ticket_params(params = {})
    ticket_params = {}
    ticket_params[:email] = executing_account.admin_email || User.current&.email
    ticket_params[:subject] = "#{params.dig(:request_type).try(:camelize) || 'Cancellation'} Request: [#{executing_account.id}][#{executing_account.name}]"
    ticket_params[:description] = (params.dig(:request_type) == "downgrade") ? fd_downgrade_req_tkt_desc_content(params) : fd_tkt_desc_content(params)
    ticket_params[:status] = FD_OPEN_STATUS
    ticket_params[:priority] = URGENT_PRIORITY_STATUS_FD
    ticket_params[:group_id] = AppConfig['freshservice_churn'][Rails.env]['group_id'].to_i
    ticket_params[:product_id] = AppConfig['freshservice_churn'][Rails.env]['product_id']&.to_i if Rails.env.production?

    if params[:reason_name] # if its cancellation req ticket
      fs_item_val = I18n.t(CANCEL_REASONS_BY_TITLE[params[:reason_name].to_sym], default: params[:reason_name], locale: :en)
      ticket_params[:custom_fields] = { fs_category: 'Accounts', fs_sub_category: 'Cancellation', fs_item: fs_item_val }
    end
    ticket_params
  end

  def fd_tkt_desc_content(cancel_params = {})
    return fd_msps_tkt_desc_content if executing_account.subscription.core?
    desc_content = ""
    desc_content << "<ul>"
    desc_content << "<li>Account ID: #{executing_account.id}</li>"
    desc_content << "<li>Subscription ID: #{executing_account.subscription.ubx_subscription_id}"
    desc_content << "<li>Account Name: #{executing_account.name}</li>"
    desc_content << "<li>Reason for Cancellation: #{ERB::Util.html_escape(I18n.t(CANCEL_REASONS_BY_TITLE[cancel_params[:reason_name].to_sym], default: cancel_params[:reason_name]))}</li>" if cancel_params[:reason_name].present?
    desc_content << "<li>Name: #{ERB::Util.html_escape(cancel_params[:name])}</li>"
    desc_content << "<li>Email: #{ERB::Util.html_escape(cancel_params[:email])}</li>"
    desc_content << "<li>Phone Number: #{ERB::Util.html_escape(cancel_params[:number])}</li>"
    desc_content << "<li>Explanation for Cancellation: #{ERB::Util.html_escape(cancel_params[:reason_text])}</li>" if cancel_params[:reason_text].present?
    desc_content << "<li>Time of Cancellation: #{Time.zone.now.utc}</li>"
    auto_cancel_time = executing_account.get_account_cancel_revertible_key['time_of_auto_cancel']
    desc_content << "<li>Time of Automatic Account Deletion: #{Time.parse(auto_cancel_time).utc}</li>" if auto_cancel_time.present?
    desc_content << "</ul>"
    desc_content.html_safe
  end

  def fd_msps_tkt_desc_content
    subscription = executing_account.subscription
    desc_content = ""
    desc_content << "<ul>"
    desc_content << "<li>Account ID: #{executing_account.id}</li>"
    desc_content << "<li>Subscription ID: #{subscription.ubx_subscription_id}"
    desc_content << "<li>Domain: #{executing_account.full_domain}</li>"
    desc_content << "<br/>"
    desc_content << "Subscription details are: <br/>"
    desc_content << "<ul>"
    desc_content << "<li>Plan: #{SubscriptionPlan::SUBSCRIPTION_PLAN_NAME_BY_ID[subscription.subscription_plan_id]}</li>"
    desc_content << "<li>Billing Period: #{Billing::Subscription::BILLING_PERIOD_TEXT[subscription.renewal_period]}</li>"
    desc_content << "<li>Agents: #{subscription.agent_limit}</li>"
    desc_content << "<li>Monthly revenue: </li>"
    desc_content << "<li>Available Credits: </li>"
    desc_content << "</ul>"

    desc_content << "<br> <div>The #{Freshservice::Support.support_name(executing_account)} account will be cancelled on #{subscription.next_renewal_at.to_fs(:long_day).squeeze(' ')}</div>"
    Helpdesk::HtmlSanitizer.clean(desc_content)
  end

  def fd_downgrade_req_tkt_desc_content params={}
    subscription = executing_account.subscription
    return fd_msp_downgrade_req_tkt_desc_content(params) if subscription.core?
    desc_content = ""
    agent_type = executing_account.allowed_to_add_esm_addon? ? "IT Agents" : "Agents"
    cloud_change_helper = Billing::Helper::CloudTypeChangeHelper.new(subscription, params[:subscription_plan_id]) if params[:subscription_plan_id] && !executing_account.esm_cloud_type?
    # esm_to_itsm = cloud_change_helper&.esm_to_itsm?
    esm_to_itsm = false
    cb_ba_addon_plan = cloud_change_helper&.cb_ba_addon_plan?
    fs_plan_name = executing_account.itam_powered_from_device42? ? "Freshservice Plan" : "Plan"
    fsitim_plan = executing_account.subscription_from_cache.trial? ? "<li>Freshservice ITAM: Enterprise plan with 100 free asset units</li>" : "<li>Freshservice ITAM: Growth plan with 100 free asset units</li>"
    # desc_content << "<li>Contact Email: #{params[:email]}</li>"
    desc_content << "<li>Account ID: #{executing_account.id}</li>"
    desc_content << "<li>Subscription ID: #{subscription.ubx_subscription_id}"
    desc_content << "<li>Domain: #{executing_account.full_domain}</li>"
    desc_content << "<br/>"
    desc_content << "Previously, <br/>"
    desc_content << "<ul>"
    desc_content << "<li>#{fs_plan_name}: #{SubscriptionPlan.formatted_plan_display_name(subscription.subscription_plan_id)}</li>"
    desc_content << "<li>Billing Period: #{Billing::Subscription::BILLING_PERIOD_TEXT[subscription.renewal_period]}</li>"
    desc_content << "<li>#{agent_type}: #{subscription.agent_limit}</li>"
    unless executing_account.esm_cloud_type?
      desc_content << "<li>Business Agents: #{executing_account.subscribed_business_agent_licenses.to_i}</li>" if executing_account.allowed_to_add_esm_addon?
      if !non_asset_plan?(subscription.subscription_plan_id)
        if executing_account.fsitim_addon.present?
          desc_content << "<li>Freshservice ITAM: #{d42_asset_consumtion_response[:plan_name].to_s.camelcase} plan with #{executing_account.fsitim_addon[:quantity]} paid asset packs (#{executing_account.fsitim_addon[:quantity].to_i * 500} asset units) +  #{d42_asset_consumtion_response[:free_itim_provided].to_i} free asset units</li>"
        elsif executing_account.fsitim_addon_enabled?
          desc_content << fsitim_plan
        else
          desc_content << "<li>Assets: #{subscription.asset_limit || 'Unlimited'.freeze}</li>"
        end
      end
      desc_content << "<li>Project-only Users: #{subscription.requester_pm_total_licenses.to_i}</li>" if executing_account.features_included?(:fr_project)
    end
    desc_content << "<li>Additional Sandbox instances: #{executing_account.subscribed_sandbox_licenses.to_i}</li>" if subscription.sandbox_plan?
    desc_content << "<li>Freddy AI Copilot licenses: #{executing_account.subscribed_freddy_addon_licenses(:freddy_copilot).to_i}</li>" if subscription.copilot_plan?
    # desc_content << "<li>Monthly revenue: </li>"
    # desc_content << "<li>Available Credits: </li>"
    desc_content << "</ul>"

    desc_content << "Now, <br/>"
    desc_content << "<ul>"
    plan_name = SubscriptionPlan.formatted_plan_display_name(params[:subscription_plan_id])
    desc_content << "<li>#{fs_plan_name}: #{ERB::Util.html_escape(plan_name)}</li>"
    desc_content << "<li>Billing Period: #{ERB::Util.html_escape(Billing::Subscription::BILLING_PERIOD_TEXT[params[:billing_cycle]])}</li>"
    agent_limit = params[:agent_limit] ? params[:agent_limit].to_i : 0
    desc_content << "<li>#{ERB::Util.html_escape(agent_type)}: #{ERB::Util.html_escape(agent_limit.to_s)}</li>"
    if !executing_account.esm_cloud_type? || esm_to_itsm
      business_agents = params[:business_agents].to_i
      ba_downgrade_note = executing_account.allowed_to_add_esm_addon? ? "<br/>#{I18n.t('js_translations.downgrade_policy.plan_downgrade_with_business_agents')}" : ""
      desc_content << "<li>Business Agents: #{ERB::Util.html_escape(business_agents.to_s)}#{ba_downgrade_note}</li>" if executing_account.allowed_to_add_esm_addon? || cb_ba_addon_plan
      asset_size = params[:asset_size] ? params[:asset_size].to_i : ::SubscriptionPlan::PLAN_FREE_ASSETS[::SubscriptionPlan::SUBSCRIPTION_PLAN_IDS[executing_account.subscription_from_cache.subscription_plan_id].downcase.to_sym]
      if !non_asset_plan?(params[:subscription_plan_id])
        if executing_account.fsitim_addon.present? || params[:fsitim].to_i > 0
            desc_content << "<li>Freshservice ITAM: #{params[:fsitim_plan_name].to_s.camelcase} plan with #{params[:fsitim].to_i} paid asset packs (#{params[:fsitim].to_i * 500} asset units) +  #{d42_asset_consumtion_response[:free_itim_provided].to_i} free asset units</li>" if params[:fsitim].to_i > 0
        elsif executing_account.fsitim_addon_enabled?
          desc_content << fsitim_plan
        else
          desc_content << "<li>Assets: #{ERB::Util.html_escape((asset_size || 'Unlimited'.freeze).to_s)}</li>"
        end
      end
    end
    requester_pm_total_licenses = params[:requester_pm_total_licenses] ? params[:requester_pm_total_licenses].to_i : 0
    desc_content << "<li>Project-only Users: #{ERB::Util.html_escape(requester_pm_total_licenses.to_s)}</li>" if executing_account.features_included?(:fr_project) && requester_pm_total_licenses > 0
    desc_content << "<li>Additional Sandbox instances: #{params[:sandbox].to_i}</li>" if subscription.sandbox_plan?
    desc_content << "<li>Freddy AI Copilot licenses: #{params[:copilot].to_i}</li>" if subscription.copilot_plan?
    # desc_content << "<li>Monthly revenue: </li>"
    # desc_content << "<li>Available Credits: </li>"
    desc_content << "</ul>"
    if esm_to_itsm && cb_ba_addon_plan
      plan_switch_note = "#{I18n.t('js_translations.downgrade_policy.esm_to_itsm.email_footer_note')} <a href='#{I18n.t('essentials_plan.plan_switch_learn_more_url')}' target=_blank>#{I18n.t('js_translations.downgrade_policy.esm_to_itsm.learn_more_about_impacts')}</a>"
      desc_content << "<div>#{plan_switch_note}</div>"
      desc_content << "<br/>"
    end
    desc_content << "<br> <div>This change will come into effect on #{subscription.next_renewal_at.to_fs(:long_day).squeeze(' ')}</div>"
    desc_content.html_safe
  end

  def fd_msp_downgrade_req_tkt_desc_content(params = {})
    subscription = executing_account.subscription
    desc_content = ""
    desc_content << "<li>Account ID: #{executing_account.id}</li>"
    desc_content << "<li>Subscription ID: #{subscription.ubx_subscription_id}"
    desc_content << "<li>Domain: #{executing_account.full_domain}</li>"
    desc_content << "<br/>"
    desc_content << "Previously, <br/>"
    desc_content << "<ul>"
    desc_content << "<li>Plan: #{ERB::Util.html_escape(SubscriptionPlan::SUBSCRIPTION_PLAN_NAME_BY_ID[subscription.subscription_plan_id])}</li>"
    desc_content << "<li>Billing Period: #{ERB::Util.html_escape(Billing::Subscription::BILLING_PERIOD_TEXT[subscription.renewal_period])}</li>"
    desc_content << "<li>IT Agents: #{ERB::Util.html_escape(subscription.agent_limit)}</li>"
    desc_content << "<li>Monthly revenue: </li>"
    desc_content << "<li>Available Credits: </li>"
    desc_content << "</ul>"

    desc_content << "Now, <br/>"
    desc_content << "<ul>"
    desc_content << "<li>Plan: #{ERB::Util.html_escape(SubscriptionPlan::SUBSCRIPTION_PLAN_NAME_BY_ID[params[:subscription_plan_id]])}</li>"
    desc_content << "<li>Billing Period: #{ERB::Util.html_escape(Billing::Subscription::BILLING_PERIOD_TEXT[params[:billing_cycle]])}</li>"
    agent_limit = params[:agent_limit] ? params[:agent_limit].to_i : 0
    desc_content << "<li>IT Agents: #{ERB::Util.html_escape(agent_limit)}</li>"
    desc_content << "<li>Monthly revenue: </li>"
    desc_content << "<li>Available Credits: </li>"
    desc_content << "</ul>"
    desc_content << "<br> <div>This change will come into effect on #{ERB::Util.html_escape(subscription.next_renewal_at.to_fs(:long_day).squeeze(' '))}</div>"
    Helpdesk::HtmlSanitizer.clean(desc_content)
  end

  def freshdesk_request(options)
    proxy = HttpRequestProxy.new
    params = {
      domain: AppConfig['freshservice_churn'][Rails.env]['portal_url'], 
      content_type: 'application/json',
      # Adding JWT header for freshdesk channel API Auth.
      custom_auth_header: { 'x-channel-auth' => JWT.encode({ source: ::Freshdesk::Constants::ISSUER }, ::Freshdesk::Constants::SECRET_TOKEN) },
      encode_url: false,
      rest_url: options[:rest_url],
      body: options[:body].to_json || {},
      timeout: 5
    }

    response = proxy.fetch_using_req_params(params, {method: options[:method]})
    raise "Error occured while requesting Freshdesk status:: #{response[:status]} account:: #{executing_account.id}" unless response[:status] == Rack::Utils::SYMBOL_TO_STATUS_CODE[:created]

    response_content = JSON.parse(response[:text]).deep_symbolize_keys!
    [response[:status], response_content]
  rescue => e
    Rails.logger.error "Error when creating Churn ticket - Account ID - #{executing_account.id}: -> #{e.message}\nBacktrace-\n#{e.backtrace.join('\n')}"
    NewRelic::Agent.notice_error(e, { custom_params: { account_id: executing_account.id, body: options[:body].to_json, status: response[:status] } })
  end

  def create_deleted_customers_info
    if executing_account.subscription.active?
      deleted_customer = DeletedCustomers.new(customer_details)
      deleted_customer.account_id = executing_account.id
      deleted_customer.save
    end
  end

  def customer_details
    {
      full_domain: "#{executing_account.name}(#{executing_account.full_domain})",
      admin_name: executing_account.admin_first_name,
      admin_email: executing_account.admin_email,
      status: FreshdeskCore::Model::STATUS[:scheduled],
      account_info: account_info
    }
  end

  def account_info(account_cancel_popup = false)
    info_hsh = {}
    Sharding.run_on_replica do
      unless account_cancel_popup
        info_hsh.merge!({ plan: executing_account.subscription.subscription_plan_id, agents_count: executing_account.agents.count,
                         tickets_count: executing_account.tickets.count, user_count: executing_account.contacts.count,
                         account_created_on: executing_account.created_at
                       })
      else
        info_hsh.merge!({ tickets: { count: executing_account.tickets.count, label: t('accounts.cancel.popup.tickets_label') },
                        solutions: { count: executing_account.solution_articles.count, label: t('accounts.cancel.popup.solutions_label') }
                        })
        info_hsh.merge!({ assets: { count: executing_account.config_items.active.count, label: t('accounts.cancel.popup.assets_label') } }) if executing_account.features_included?(:cmdb)
        info_hsh.merge!({ workflows: { count: executing_account.all_workflows.count, label: t('accounts.cancel.popup.workflows_label') } }) if executing_account.features_included?(:workflow)
        if false and executing_account.features_included?(:project)
          ServiceHelpers::ServiceHandler.make_adhoc_call(projects_path, "GET", { account: current_account, user: current_user, shard: env['SHARD'].shard_name})
          info_hsh.merge!({ projects: { count: 0, label: t('accounts.cancel.popup.projects_label') } })
        end
      end
    end
    info_hsh
  end

  def update_crm
    if Rails.env.production? && executing_account.is_prod?
      SidekiqWorker.enqueue(Interstellar::SubscriptionEventsWorker, { event: :account_deleted })
    end
  end

  def add_churn
    SidekiqWorker.enqueue(Subscription::Events::AddDeletedEvents, { account_id: executing_account.id })
  end

  def schedule_cleanup
    executing_account.subscription.update(state: "suspended")
    # rubocop:disable Style/GuardClause
    nq_sandbox_destroy(executing_account, 14.days.from_now, {schedule_cleanup: true})
    # rubocop:enable Style/GuardClause
    args = {method: "enque_job".freeze, id: executing_account.id,  scheduled_time: 14.days.from_now , partition: KairosWrapper::LOW_RPM, webhook_params: {account_id: executing_account.id, to_invoke: 'clear_account_data'}}
    SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
  end

  def clear_account_data
    GlobalSidekiqWorker.enqueue(ClearAccountData, { account_id: executing_account.id })
    args = {
      account_id: executing_account.id,
      sandbox_account_id: executing_account.sandbox_account_id
    }
    executing_account.workspaces.each do |ws|
      if executing_account.ws_sandbox?(ws)
        args = {
          account_id: executing_account.id,
          sandbox_account_id: executing_account.sandbox_account_id,
          workspace_id: ws.display_id
        }
        SidekiqWorker.enqueue(Sandbox::DestroyWorker, args)
      end
    end
  end

  def d42_asset_consumtion_response
    executing_account.itim_usage_details
  end

  def send_account_cancelled_email
    email_list = executing_account.account_managers.map(&:email).join(',')
    SubscriptionNotifier.admin_account_cancelled(executing_account, email_list).deliver_custom if Rails.env.production? || Rails.env.staging?
  end

  def non_asset_plan?(plan_id)
    ::SubscriptionPlan::NON_ASSET_PLANS[plan_id].presence
  end

  def deliver_mail(feedback)
    SubscriptionNotifier.account_deleted(executing_account, feedback).deliver_custom if Rails.env.production? || Rails.env.staging?
  end

  def executing_account
    Account.current || current_account
  end
end
