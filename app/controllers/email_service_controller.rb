class EmailServiceController < ApplicationController
  include EnvelopeParser

  skip_around_action :select_shard

  skip_before_action :set_current_account, :check_account_state, :check_account_restriction,
                  :check_session, :check_privilege, :verify_authenticity_token, :set_locale, :set_time_zone,
                  :check_day_pass_usage, :ensure_proper_protocol, :redirect_to_workspace_selection
  before_action :http_authenticate, unless: -> { Rails.env.development? }
  before_action :check_account_status, :set_msg_id, only: :create

  INVALID_DOMAIN = { domain_status: 404, user_status: :not_found, created_at: nil, account_type: nil, account_id: nil }.freeze
  INVALID_ACCOUNT = { created_at: nil, subscription_type: nil, mrr: nil, signup_score: nil, account_domain: nil }.freeze
  MAP_USER_STATUS = { nil?: :not_found, valid_user?: :active, deleted?: :deleted, blocked?: :blocked }.freeze

  private_constant :INVALID_DOMAIN, :INVALID_ACCOUNT, :MAP_USER_STATUS

  def new
    render layout: false
  end

  def create
    begin
      incoming_email_handler = Helpdesk::Email::IncomingEmailHandler.new(params)
      incoming_email_handler.perform
    rescue EmailHelper::HtmlSanitizerTimeoutError, EmailHelper::NokogiriTimeoutError => e
      NewRelic::Agent.notice_error(e, account_id: Account.current.id, subject: params[:subject])
      incoming_email_handler.mark_email_on_timeout
    rescue Helpdesk::Email::IncomingEmailHandler::IncomingEmailConflictError => e
      NewRelic::Agent.notice_error(e, account_id: Account.current.id, subject: params[:subject])
      render(json: { error: e.message }, status: :conflict) and return
    end
    head :ok, content_type: "text/html"
  end

  def validate_domain
    begin
      Sharding.select_shard_of(params[:domain]) do
        Sharding.run_on_replica do
          account = Account.fetch_by_full_domain(params[:domain]).make_current
          account_type = account.subscription_from_cache.state
          basic_hash = { created_at: account.created_at, account_type: account_type, account_id: account.id, domain_status: 200 }
          check_user_status account, basic_hash, params[:email]
        end
      end
    rescue => e
      render json: INVALID_DOMAIN
    end
  end

  def account_details
    Sharding.admin_select_shard_of(params[:account_id]) do
      Sharding.run_on_replica do
        account = Account.where(id: params[:account_id]).first.make_current
        subscription_type = account.subscription_from_cache.state
        render json: { 
          created_at: account.created_at, 
          subscription_type: subscription_type, 
          mrr: account.subscription.cmrr, 
          signup_score: account.conversion_metric&.spam_score, 
          account_domain: account.full_domain 
        }
      end
    end
  rescue => e
    render json: INVALID_ACCOUNT
  end

  private

  def fetch_shard
    to_emails = parse_to_emails(params)
    @domain = to_emails.first[:domain]
    env['SHARD'] ||= ShardMapping.lookup_with_domain(@domain)
  end

  def check_account_status
    env['SHARD'] ||= ShardMapping.lookup_with_domain(@domain)
    if env['SHARD'].nil?
      Rails.logger.info "Shard Not Found for domain: #{@domain}"
      head :not_found, content_type: "text/html"
    elsif !env['SHARD'].ok?
      Rails.logger.info "Domain Not Ready for domain #{@domain}"
      head :not_found, content_type: "text/html"
    end
  end

  def http_authenticate
    return if request.authorization.eql?(EMAIL_SERVICE_CONFIG[:incoming_email_api_key1]) or 
    request.authorization.eql?(EMAIL_SERVICE_CONFIG[:incoming_email_api_key2])
    return if params[:username] && !params[:username].eql?(Helpdesk::EMAIL[:product_name]) # username is sent only for validate_domain api
    logger = Rails.logger
    logger.tagged(:EMAIL_SERVICE_FAILURE) { logger.info("Authorization Failed") }
    head :forbidden, content_type: "text/html"
  end

  def check_user_status account, basic_hash, email
    user = account.all_users.where(email: email).first
    basic_hash[:user_status] = :not_active  #when does this case come into play?
    MAP_USER_STATUS.each do |key, val|
      (basic_hash[:user_status] = val) and break if user.send(key)
    end
    render json: basic_hash
  end

end
