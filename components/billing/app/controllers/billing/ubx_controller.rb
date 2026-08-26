# frozen_string_literal: true
class Billing::UbxController < Billing::ApplicationController
  include ::Billing::Helper::EventsHelper
  skip_before_action :verify_authenticity_token, :set_current_account, :set_shard_for_payload, :check_privilege, :ensure_proper_fd_domain,
  :check_account_state, :check_day_pass_usage_with_user_time_zone, :check_session, :load_object, :build_object, :redirect_to_workspace_selection
  skip_around_action :select_shard
  before_action :login_from_basic_auth
  before_action :populate_subscription_plan_id
  before_action :validate_event_type, :validate_params, only: [:process_event]
  before_action :construct_params, only: [:create_subscription_failure]

  def process_event
    select_shard do
      execute
    end
    head :ok
  end

  def create_subscription_failure
    select_shard do
      valid_subscription_create_params? ?  enqueue_subscription_create_job : send_subscription_creation_failure_email
    end
    head :ok
  end
  # TODO: FS-108156 post ubx migration of existing account need to cleanup
  # payload for notify_invoice_migrated
  #   {
  #   "id": 531371764343734273,
  #   "organisation_id": "888999",
  #   "subscription_id": "525180895104106498",
  #   "external_account_id": "1665572035",
  #   "freshId_account_id": "500528894427535373",
  #   "bundle_id": "500528887774775310",
  #   "chargebee_customer_id": "525180894378491905_",
  #   "access_key": "default",
  #   "account_type": "BUNDLE",
  #   "product_id": "165070478975778834",
  #   "status": "INVOICE_MIGRATION_DONE",
  #   "bundle_type_id": "142145560387159341",
  #   "product_subscription_meta_data": {
  #     "domain": "fs-stack"
  #   },
  #   "bundle_name": "sales360"
  # }

  def notify_invoice_migrated
    params[cname][:external_account_id] ? set_redis_key_as_invoice_migrated(params[cname][:external_account_id]) : log('NOTIFY-INVOICE-MIGRATION-FAILURE', 'Exception occurred - No external_account_id')
    head :ok
  end

  private

  def execute
    Billing::Piercer.call(type: parse_params[:type], content: parse_params[:content], options: parse_params) if accessible? && (!customer_event? || match_customer_id?)
  end

  def parse_params
    @ubx_params ||= {}.with_indifferent_access.tap do |ubx_param|
      ubx_param[:type] = params[cname][:type]
      ubx_param[:account_id] = params[cname][:account_id] && params[cname][:account_id].to_i
      populate_organisation_id(ubx_param)
      populate_currency_name(ubx_param)
      populate_unified_billing(ubx_param)
      populate_content_and_payload(ubx_param)
    end
  end

  def enqueue_subscription_create_job
    error_param = JSON.parse(params.dig(:ubx_response, :error_message).to_s)['error_param']
    updated_customer_info = update_customer_info(params.dig(:event_payload), error_param)
    add_subscription_creation_failure_flag if error_param.include?('email')
    SidekiqWorker.enqueue(Billing::FreshPipeSubscriptionCreate, updated_customer_info)
  end

  def send_subscription_creation_failure_email
    log('CREATE-SUBSCRIPTION-FAILURE', "Error while creating subscription for account #{current_account.id}")
    SubscriptionNotifier.subscription_creation_failure(current_account.id, params.dig(:ubx_response, :error_message), params).deliver_custom
  end

  def populate_content_and_payload(ubx_param)
    ubx_param[:payload] = params[cname][:payload]
    ubx_param[:content] = params[cname].dig(:payload, :event_payload, :content)
  end

  def populate_subscription_plan_id
    plan_id = params[cname].dig(:payload, :event_payload, :content, :subscription, :plan_id)
    return unless plan_id

    params[cname][:payload][:event_payload][:content][:subscription][:plan_id] = cbv2_to_fs_plan_id(plan_id)
  end

  def populate_currency_name(ubx_param)
    ubx_param[:currency_name] = unified_billing_tenant_key? ? params.dig(cname, :payload, :event_payload, :content, :subscription, :currency_code) : Billing::UBX_CONFIG['subscription_currencies'][params.dig(cname, :payload, :tenant_key)]
  end

  def populate_organisation_id(ubx_param)
    ubx_param[:organisation_id] = params[cname][:organisation_id].to_i
  end

  def populate_unified_billing(ubx_param)
    ubx_param[:unified_billing_enabled] = unified_billing_tenant_key?
  end

  def login_from_basic_auth
    authenticate_or_request_with_http_basic do |username, password|
      password_hash = Digest::SHA2.hexdigest(password)
      username == AppConfig[:billing_subdomain][:username] && password_hash == Digest::SHA2.hexdigest(AppConfig[:billing_subdomain][:password])
    end
  end

  def update_customer_info(event_payload, error_param)
    customer_info = {
      first_name: sanitize_customer_info(event_payload[:'customer[first_name]']),
      last_name: sanitize_customer_info(event_payload[:'customer[last_name]']),
      company_name: sanitize_customer_info(event_payload[:'customer[company]']),
    }
    customer_info[:email] = error_param.include?('email') ? Ubx::Constants::BILLING_EMAIL : nil
    customer_info
  end

  def sanitize_customer_info(data)
    customer_data = data.to_s.gsub(/[^a-zA-Z\s]/, '')
    (customer_data.length < Ubx::Constants::CUSTOMER_INFO_MAX_LENGTH ) ? customer_data : customer_data[0..69]
  end

  def valid_subscription_create_params?
    error_param = JSON.parse(params.dig(:ubx_response, :error_message).to_s)['error_param']
    Ubx::Constants::SUBSCRIPTION_CREATE_FAILURE_ATTRIBUTES.join(',').include?(error_param)
  end

  def add_subscription_creation_failure_flag
    current_account.set_subscription_creation_failure_key
  end

  def validate_event_type
    render_request_error(:accepted, 202) unless Ubx::Constants::UBX_WHITELISTED_EVENTS.include?(params[cname][:type])
  end

  def validate_params
    params[cname].permit(:type, :organisation_id, :account_id, payload: {})
    ubx_params = Billing::UbxValidation.new(parse_params.merge(action: action))
    render_custom_errors(ubx_params, true) if ubx_params.invalid?(action)
  end

  def accessible?
    validate_subscription_presence? and current_account.freshid_org_v2_enabled? and (subscription_created? || currency_check?)
  end

  def validate_subscription_presence?
    current_account&.subscription
  end

  def construct_params
    params[cname].merge!({ account_id: params.dig(:event_payload, :meta_data, :account_id), organisation_id: params.dig(:ubx_response, :organisation_id) })
  end

  def currency_check?
    current_account.unified_billing_enabled? || (current_account.subscription.currency_name == parse_params[:currency_name])
  end

  def unified_billing_tenant_key?
    Billing::UBX_CONFIG.dig('unified_billing', 'tenant_key') == params.dig(cname, :payload, :tenant_key).to_s
  end

  def subscription_created?
    parse_params[:type] == Ubx::Constants::SUBSCRIPTION_CREATED
  end

  def grouped_accounts_by_shard
    @group_accounts_by_shard ||= ShardMapping.where(account_id: fs_account_ids).group_by { |shard_obj| shard_obj.shard_name }
  end

  def fs_account_ids
    customer_event? ? OrgAccount.where(org_id: org_id(params[cname][:organisation_id])).pluck(:account_id) : [retrieve_fs_account_id] #
  end

  def retrieve_fs_account_id(freshid_account_id = params[cname][:account_id])
    OrgAccount.find_by(freshid_account_id: freshid_account_id)&.account_id
  end

  def select_shard(&block)
    grouped_accounts_by_shard.each do |shard_name, shard_objs|
      Sharding.run_on_shard(shard_name) do
        shard_objs.each do |shard_obj|
          begin
            @account_id = shard_obj.account_id
            set_current_account
            yield
          rescue => e
            Rails.logger.tagged('UBX-CONTROLLER') { Rails.logger.error("Error while processing UBX Controller Account_id: #{shard_obj.account_id} Error: #{e}\nMessage: #{e&.message}\nBacktrace:\n#{e&.backtrace&.join("\n")}") }
          ensure
            Account.reset_current_account
          end
        end
      end
    end
  end

  def current_account
    @current_account
  end

  def set_current_account
    if Account.current
      @current_account = Account.current
      @current_portal = @current_account.main_portal_from_cache # setting instance variables
    else
      get_current_account.make_current
    end
    User.current = api_current_user
    Thread.current[:original_user_rec] = User.current
  end

  def get_current_account
    @current_account = Account.fetch_by_id(@account_id)&.make_current
    @current_account ? @current_account : raise { ActiveRecord::RecordNotFound }
  end

  def api_current_user
    @current_user = current_account.all_users.where(user_role: 1).first
  end

  def customer_event?
    return @customer_event if defined? @customer_event
    @customer_event = Ubx::Constants::CUSTOMER_EVENTS.include?(parse_params[:type].to_s.downcase)
  end

  def match_customer_id?
    current_account.subscription_from_cache.customer_id == customer_id
  end

  def customer_id
    params[cname].dig(:payload, :event_payload, :content, :customer, :id)
  end

  def org_id(id)
    Organisation.find_by(org_uid: id)&.id
  end

  def set_redis_key_as_invoice_migrated(account_id)
    return if invoice_migrated?(account_id)
    set_invoice_migrated(account_id)
    log("NOTIFIED INVOICE MIGRATION #{account_id}", "invoice migration for account #{account_id} is completed", :info)
  end

  def invoice_migrated?(account_id)
    ubx_migration_status(account_id) == invoice_migrated
  end

  def ubx_migration_status(account_id)
    BaseRedis.get_key(Itil::RedisKeys::UBX_MIGRATION_STATUS % {account_id: account_id}).to_i
  end

  def set_invoice_migrated(account_id)
    BaseRedis.set_key(Itil::RedisKeys::UBX_MIGRATION_STATUS % {account_id: account_id}, invoice_migrated)
  end

  def invoice_migrated
    ::Subscription::UBX_MIGRATION_STATUSES[:invoice_migrated]
  end

  def log(tag = nil, msg = nil, type = :error)
    Rails.logger.tagged(tag) { Rails.logger.send(type, msg) }
  end
end
