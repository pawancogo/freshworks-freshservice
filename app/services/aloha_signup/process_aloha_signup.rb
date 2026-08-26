# frozen_string_literal: true

module AlohaSignup
  class ProcessAlohaSignup

    def self.call(params:, request:, default_locale:)
      new(params: params, request: request, default_locale: default_locale).call
    end

    def initialize(params:, request:, default_locale:)
      @params = params
      @request = request
      @default_locale = default_locale
    end

    def call
      Rails.logger.info('ProcessAlohaSignup call start :')
      compose_signup_base
      state, error_message = aloha_set_additional_signup_params
      Rails.logger.info("ProcessAlohaSignup call state : #{state}, error_message: #{error_message}")
      return nil, error_message unless state
      spam_state, error_message = aloha_spam_signup
      Rails.logger.info("ProcessAlohaSignup call state : #{spam_state}, error_message: #{error_message}")
      return nil, error_message unless spam_state
      account, error_message = perform_aloha_signup
      Rails.logger.info("ProcessAlohaSignup call state : #{account}, error_message: #{error_message}")
      return account, error_message
    end

    private

    attr_reader :params, :request, :default_locale

    def perform_aloha_signup
      Rails.logger.info('perform_aloha_signup')
      begin
        RequestStore.store[:aloha_signup] = true
        @signup = Signup.new(params[:signup].to_hash)
        Rails.logger.info("perform_aloha_signup #{@signup.inspect}")
        @signup.account.fs_cookie = params[:fs_cookie]
        @signup.account.signup_details = params[:signup]
        begin
          Rails.logger.info("perform_aloha_signup #{@signup.inspect}")
          if @signup.save
            Rails.logger.info("perform_aloha_signup enqueue_spam_checker #{@signup.account.id}")
            # We are enqueuing the spam checker in Aloha flow also, we are fetching the spam score in email service
            enqueue_spam_checker(@signup.account.id)
            # Pushing subscription data to CRM.
            push_subscription_data_to_crm
            Rails.logger.info("perform_aloha_signup push_subscription_data_to_crm #{@signup.account.id}")
            # As a fall back, we are enqueuing this job, If Freshid callabck is not configured in stack this will work as fallback
            # This has to be removed after the FID callbacks are configured.
            SidekiqWorker.enqueue_in( 10.seconds, AlohaPostSignupFidSyncWorker, { account_id: @signup.account.id } )
          else
            return false, (@signup.account.errors.presence || @signup.errors).fd_json
          end
        rescue OrgCreateError
          return false, (@signup.account.errors || @signup.errors).fd_json
        end
        Rails.logger.info("perform_aloha_signup perform_aloha_signup #{@signup.account.inspect}")
        return @signup.account
      rescue Exception => e
        Rails.logger.info("perform_aloha_signup #{e.inspect}")
        Rails.logger.info(e.backtrace.join("\n"))
      end
    end

    def compose_signup_base
      preserved_account_domain = params.dig(:signup, :account, :domain).presence
      signup = {}
      { user: user_params, account: account_params }.each do |prefix, param_hash|
        param_hash.each do |key, value|
          next if value.blank?
          signup["#{prefix}_#{key}"] = value
        end
      end
      signup[:account_mode] = AccountConstants::FRESHSERVICE_FOR_MSP_CLOUD_TYPE.to_s.casecmp?(params.dig(:cloud_type)&.to_s) ? AccountConstants::FRESHSERVICE_FOR_MSP_ACCOUNT_MODE : AccountConstants::ITSM_ACCOUNT_MODE

      signup[:organisation_id] = organisation_params.dig(:id)
      signup[:org_name] = organisation_params.dig(:name)
      signup[:org_domain] = organisation_params.dig(:domain)
      signup[:freshid_account_id] = params[:freshid_account_id]
      signup[:freshid_bundle_id] = params.dig(:bundle_details, :bundle_id)
      signup[:freshid_user_id] = params.dig(:user, :id)
      signup[:time_zone] = organisation_params[:time_zone]
      signup[:locale] = aloha_assign_language || default_locale
      metrics_obj, account_obj = aloha_build_metrics
      signup[:metrics] = metrics_obj
      signup[:account_details] = account_obj
      signup[:ws_signup_params] = (params[:signup_type] || {})
      signup[:msp_acct] = params[:msp_acct]
      signup[:msp_freshid_signup] = params[:msp_freshid_signup]
      signup[:skip_itim] = params[:skip_itim]
      signup[:signup_mode] = params[:signup_mode]
      signup[:ubx_pc_version] = params.dig(:misc, :ubx_pc_version) if params[:misc].present?
      signup[:cloud_type_params] = build_cloud_type_params
      signup[:esm_essentials_signup] = AccountConstants::FRESHSERVICE_FOR_BUSINESS_TEAMS.to_s.casecmp?(signup.dig(:cloud_type_params, 'name')&.to_s)
      signup[:temp_features] = Erm.config.temporary_features.keys & Array(params[:temp_features])
      signup[:aloha_signup] = true
      signup[:account_domain] = preserved_account_domain if preserved_account_domain.present?
      Rails.logger.info("Aloha Signup params: #{signup.inspect}")
      params[:signup] = ActionController::Parameters.new(signup).permit(
        :user_email, :user_name, :user_phone, :user_first_name, :user_last_name,
        :account_name, :account_domain, :account_lang, :account_mode,
        :organisation_id, :org_name, :org_domain,
        :freshid_account_id, :freshid_bundle_id, :freshid_user_id,
        :time_zone, :locale,
        :msp_acct, :msp_freshid_signup, :skip_itim, :signup_mode, :ubx_pc_version,
        :esm_essentials_signup, :aloha_signup,
        temp_features: [],
        metrics: {},
        account_details: {},
        ws_signup_params: {},
        cloud_type_params: {}
      )
    end

    def build_cloud_type_params
      name = params[:cloud_type].to_s.strip if params[:cloud_type].present?
      return {} if name.blank?
      { 'name' => name }.tap do |h|
        h['template_type'] = params[:template].to_s.strip if params[:template].present?
      end
    end

    def user_params
      user = params.dig(:user)
      display_name = [user[:first_name], user[:middle_name], user[:last_name]].filter_map(&:presence).join(' ').presence
      {
        'email' => user[:email],
        'name' => display_name,
        'phone' => user[:mobile].presence || user[:phone],
        'first_name' => user[:first_name],
        'last_name' => user[:last_name]
      }.compact
    end

    def account_params
      {
        'name' => misc_params.dig(:account_domain).presence || organisation_params.dig(:name),
        'domain' => misc_params.dig(:account_domain).presence || misc_params.dig(:preferredDomain),
        'lang' => misc_params.dig(:account_lang)
      }.compact
    end

    def organisation_params
      params.dig(:organisation)
    end

    def misc_params
      params.dig(:misc)
    end

    def aloha_assign_language
      code = organisation_params.dig(:locale)&.to_s&.split(/[-_]/)&.first
      code if code && Language.by_code(code.to_sym).present?
    end

    # Mirrors `AccountsController#build_metrics` (same fields and fallbacks). Accepts either a JSON string
    # or a parsed Hash (Aloha sends an object for `session_json`).
    def aloha_build_metrics
      metrics = params[:session_json]
      return if metrics.blank?
      begin
        metrics = JSON.parse(metrics) if metrics.is_a?(String)
        metrics = metrics.to_unsafe_h if metrics.respond_to?(:to_unsafe_h)
        metrics = metrics.with_indifferent_access

        metrics_obj = {}
        account_obj = {}
        account_obj[:first_referrer] = params[:first_referrer] if params[:first_referrer].present?
        account_obj[:first_landing_url] = params[:first_landing_page] if params[:first_landing_page].present?
        account_obj[:email] = user_params[:email]
        account_obj[:first_name] = user_params[:first_name]
        account_obj[:last_name] = user_params[:last_name]
        account_obj[:phone] = user_params[:phone]

        metrics_obj[:referrer] = metrics[:referrer]
        metrics_obj[:landing_url] = params[:first_landing_url].presence || params[:first_landing_page]
        metrics_obj[:first_referrer] = params[:first_referrer]
        metrics_obj[:first_landing_url] = params[:first_landing_url].presence || params[:first_landing_page]
        metrics_obj[:misc] = params[:misc]
        if metrics[:location].present?
          location = metrics[:location].with_indifferent_access
          metrics_obj[:country] = location[:countryName]
          account_obj[:country_code] = location[:countryCode]
          account_obj[:city] = location[:cityName]
          account_obj[:source_ip] = location[:ipAddress]
        end
        metrics_obj[:language] = metrics.dig(:locale, :lang)
        metrics_obj[:search_engine] = metrics.dig(:search, :engine)
        metrics_obj[:keywords] = metrics.dig(:search, :query)
        metrics_obj[:visits] = metrics[:pre_visits]

        if metrics.dig(:device, :is_mobile)
          metrics_obj[:device] = 'M'
        elsif metrics.dig(:device, :is_phone)
          metrics_obj[:device] = 'P'
        elsif metrics.dig(:device, :is_tablet)
          metrics_obj[:device] = 'T'
        else
          metrics_obj[:device] = 'C'
        end

        metrics_obj[:browser] = metrics.dig(:browser, :browser)
        metrics_obj[:os] = metrics.dig(:browser, :os)
        metrics_obj[:offset] = metrics.dig(:time, :tz_offset)
        metrics_obj[:is_dst] = metrics.dig(:time, :observes_dst)
        metrics_obj[:session_json] = metrics
        account_obj[:source_ip] = (request.remote_ip || request.env['HTTP_X_FORWARDED_FOR'] || request.host_with_port || request.env['SERVER_ADDR']) unless account_obj[:source_ip].present?
        [metrics_obj, account_obj]
      rescue StandardError => e
        NewRelic::Agent.notice_error(e, custom_params: { description: 'Error occoured while building conversion metrics' })
        Rails.logger.error("Error while building conversion metrics with session params: \n #{params[:session_json]} \n#{e.message}\n#{e.backtrace.join("\n")}")
      end
    end

    def aloha_set_additional_signup_params
      return true if params.dig(:signup, :account, :domain).present? && !AccountSignup::SignupHelper.local_signup_enabled?
      domain_generator = DomainGenerator.new(params[:signup].slice(:user_email, :account_name, :account_domain))
      if domain_generator.valid?
        params[:signup][:account_domain] = domain_generator.subdomain
      else
        return false, domain_generator.errors.fd_json
      end
    end

    def aloha_spam_signup
      begin
        email = params[:signup][:user_email]
        domain = email.split('@').last
        restricted_domains = BaseRedis::SpamWatcher.smembers(Itil::RedisKeys::BLACKLISTED_SPAM_DOMAINS)
        if BaseRedis.sismember?(Redis::RedisKeys::WEB_SIGNUP_RESTRICTED_DOMAINS, domain) || restricted_domains.any? { |dmn| domain.include?(dmn) }
          CustomMailer.post({ subject: 'Skipped Account Signup', to: Helpdesk::EMAIL[:devops_email],
                              content: "Account #{params[:signup][:account_domain]} with contact info #{params[:signup][:user_email]} signup skipped in the pod #{PodConfig['CURRENT_POD']}" }).deliver_custom
          return false, [['blocked_email_domain', domain]].fd_json
        end
      rescue Exception => e
        NewRelic::Agent.notice_error(e, description: 'error occured in while checking spam at signup')
      end
      true
    end

    def enqueue_spam_checker(account_id)
      SidekiqWorker.enqueue(SignupSpamChecker, account_id: account_id)
    end

    def push_subscription_data_to_crm
      return unless Rails.env.production?
      SidekiqWorker.enqueue_at(3.minutes.from_now, Interstellar::SubscriptionEventsWorker, { event: :new_signup })
    end
  end
end
