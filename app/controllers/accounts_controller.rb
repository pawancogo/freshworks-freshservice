class AccountsController < Admin::AdminController

  include ModelControllerMethods
  include Redis::RedisKeys
  include Redis::TicketsRedis
  include YirHelper
  include AccountCancelMethods
  include CustomTranslate::ModuleNames
  include GlobalOnlyModuleValidationConcern
  include GettingStarted::AccountOnboardingConcern

  EMAIL_PATTERN = /(.+)@(.+)\.(.+)/
  DEFAULT_TAB_COLOR = '#12344D'.freeze
  DEFAULT_MODERN_TAB_COLOR = '#2362D9'.freeze
  # Random generated string is used in the param name
  # So the param cannot be easily guessed by attackers to skip the turnstile validation
  TURNSTILE_BYPASS_PARAM = '_x7q2m_ts_auth'.freeze
  before_action(only: [:manage_languages, :module_name_customization, :update_languages]) { |c| c.requires_feature :multi_language }
  before_action :check_pirate_language, only: :module_name_customization
  skip_before_action :check_privilege, :verify_authenticity_token, only: [:check_domain, :new_signup_free, :email_only_signup, :signup_google,
                      :create_account_google, :associate_google_account,
                      :associate_local_to_google, :create, :rebrand, :dashboard, :rabbitmq_exchange_info]
  skip_before_action :set_current_workspace, :check_user_workspace
  skip_before_action :set_locale, except: [:cancel, :show, :edit, :manage_languages, :module_name_customization, :yir_upgrade_request, :cancel_popup, :portal_preference, :update_portal_preference, :restore_default]
  skip_before_action :set_time_zone, :set_current_account, :redirect_to_workspace_selection, except: [:cancel, :remove_scheduled_subscription, :remove_banner, :edit, :update, :delete_logo, :delete_favicon, :show,
    :manage_languages, :module_name_customization, :update_languages, :yir_upgrade_request, :cancel_popup, :change_url, :portal_preference, :update_portal_preference, :restore_default, :change_account_name, :change_sub_domain_url]
  skip_before_action :check_account_state, :check_account_restriction
  skip_before_action :check_day_pass_usage, except: [:cancel, :edit, :update, :delete_logo, :delete_favicon, :remove_scheduled_subscription, :show,
                                                     :manage_languages, :module_name_customization, :update_languages,
                                                     :yir_upgrade_request, :cancel_popup, :portal_preference, :update_portal_preference, :restore_default, :change_account_name, :change_sub_domain_url]
  skip_around_action :select_shard, except: [:update, :cancel, :edit, :show, :delete_favicon, :remove_scheduled_subscription, :remove_banner, :delete_logo,
                                    :marketplace_login, :portal_login, :create_account_from_google,
                                    :associate_google_account, :associate_local_to_google, :manage_languages, :module_name_customization,
                                    :update_languages, :change_url, :yir_upgrade_request, :cancel_popup, :portal_preference, :update_portal_preference, :restore_default, :change_account_name, :change_sub_domain_url], raise: false
  skip_before_action :ensure_proper_protocol, only: [:new_signup_free, :email_only_signup]
  skip_before_action :determine_pod, except: [:update, :cancel, :edit, :show, :delete_favicon, :remove_scheduled_subscription, :remove_banner, :delete_logo,
                                        :marketplace_login, :portal_login, :create_account_from_google,
                                        :associate_google_account, :associate_local_to_google, :manage_languages, :module_name_customization,
                                              :update_languages, :yir_upgrade_request, :cancel_popup, :portal_preference, :update_portal_preference, :restore_default, :change_account_name, :change_sub_domain_url]
  skip_before_action :check_session, except: [:cancel, :edit, :update, :delete_logo, :delete_favicon, :remove_scheduled_subscription, :remove_banner,
                                              :show, :yir_upgrade_request, :module_name_customization,
                                              :cancel_popup, :portal_preference, :update_portal_preference, :restore_default, :change_account_name, :change_sub_domain_url]

  around_action :select_latest_shard, except: [:update, :cancel, :edit, :show, :delete_favicon, :remove_scheduled_subscription, :remove_banner, :delete_logo,
                                                  :manage_languages, :module_name_customization, :update_languages,
                                                  :change_url, :yir_upgrade_request, :cancel_popup, :portal_preference, :update_portal_preference, :restore_default, :change_account_name, :change_sub_domain_url]

  before_action :build_user, only: [ :new, :create ]
  before_action :build_metrics, only: [ :create ]
  before_action :build_plan, only: [:new, :create]
  before_action :validate_cancel_params, only: [:cancel]
  before_action :admin_selected_tab, only: [:show, :edit, :cancel, :manage_languages, :module_name_customization ]
  before_action :build_email_only_signup_param, only: [:email_only_signup]
  before_action :build_signup_param, only: [:new_signup_free, :email_only_signup, :create_account_google]
  before_action :set_native_mobile,:set_additional_signup_params,:spam_signup, :only => [:new_signup_free, :email_only_signup]
  before_action :verify_captcha_token, only: [:new_signup_free]
  # before_action :update_language_attributes, :only => [:update_languages]
  before_action :validate_portal_language_inclusion, :validate_main_language, only: [:update_languages]
  before_action :check_sb_account, only: [:show, :cancel]
  before_action :access_denied, only: [:show, :cancel], if: -> { Account.current.cloned_account? }
  before_action :validate_account_theme, only: [:update_portal_preference]
  before_action :validate_mee_multiple_portals_erm_flag, only: [:edit]
  after_action :save_onboarding_progress, only: [:update_portal_preference], if: -> { can_save_progress? } # this code will be removed soon while we are making the Onboarding Guide as a separate PLG service

  def show
    @export_download_url = nil
    data_export = current_account.data_exports.data_backup[0]
    if data_export && (data_export.file_uploaded? || data_export.completed?) && data_export.updated_at > 2.days.ago
      @export_download_url = download_file_url(data_export.source, data_export.token)
      @export_date = data_export.updated_at
    end
    @existing_subscription_config = ::Config.scheduled_subscription_config || {}
    @is_cancellation_downgrade_req_exists = @existing_subscription_config.dig(:request_type) == "cancellation"
    @cancellation_date = current_account.cancellation_date if @is_cancellation_downgrade_req_exists
  end
   
  def edit
  end

  def portal_preference
  end

  def check_domain
    puts "#{params[:domain]}"
    render :json => { :account_name => true }, :callback => params[:callback]
  end
   
  def new_signup_free
    @signup = Signup.new(params[:signup].to_hash)
    # setting fs_cookie as attribute, used to send as property for central v2 payload.
    @signup.account.fs_cookie = params[:fs_cookie]
    @signup.account.signup_details = params[:signup] # setting the acccount object here to do the spam checking during central push, as spam score of an account is needed in central payload
    begin
      if @signup.save
        enqueue_spam_checker(@signup.account.id)
        add_to_crm
        respond_to do |format|
          format.html {
            render json: { success: true,
                           url: signup_complete_url(token: @signup.account.agents.first.user.perishable_token, host: @signup.account.full_domain),
                           account_id: @signup.account.id  },
                           callback: params[:callback]
          }
          format.nmobile {
            render json: { success: true, host: @signup.account.full_domain,
                           t: @signup.account.agents.first.user.single_access_token,
                           support_email: @signup.account.agents.first.user.email
                            }
          }
        end
      else
        render json: { success: false, errors: (@signup.account.errors.presence || @signup.errors).fd_json }, callback: params[:callback]
      end    
    rescue OrgCreateError => e
      render :json => { success: false, errors: (@signup.account.errors || @signup.errors).fd_json }, callback: params[:callback] 
    end
  end

  def email_only_signup
    params[:signup][:email_only_signup] = true
    new_signup_free
  end

  def create
    if @account.needs_payment_info?
      @address.first_name = @creditcard.first_name
      @address.last_name = @creditcard.last_name
      @account.address = @address
      @account.creditcard = @creditcard
    end
    
    if @account.save
      flash[:domain] = @account.domain
      redirect_to :action => 'thanks'
    else
      render :action => 'new'#, :layout => 'public' # Uncomment if your "public" site has a different layout than the one used for logged-in users
    end
  end

  def update
    set_account_parameters
    if @account.save
      flash[:notice] = t(:'flash.account.update.success')
      redirect_to get_redirect_url
    else
      render :action => 'edit'
    end
  end

  def update_portal_preference
    params[:account][:main_portal_attributes][:fav_icon_attributes] = params[:account][:main_portal_attributes][:logo_attributes] if 'update_favicon'.eql?(params[:favicon_option])
    update_preference_attributes
      if @account.save
        # TODO [CLEANUP_CLASSIC_UI]: Remove the classic_ui_enabled conditional check once Classic UI is deprecated and DEW is globally enforced
        if portal_preferences[:classic_ui_enabled]
          flash[:notice] = t(:'flash.portal_settings.preference.classic_update', retirement_date: view_context.dew_force_rollout_date)
        else
          flash[:notice] = t(:'flash.portal_settings.preference.update')
        end
        redirect_to get_redirect_url
    else
      render action: 'portal_preference'
    end
  end

  def rebrand  
    responseObj = { :status => 
        current_portal.update(params[:account][:main_portal_attributes]) }
    redirect_to admin_getting_started_index_path        
  end

  def cancel
    if request.post?
      Billing::Service::SubscriptionService.schedule_cancellation
    end
  end

  def remove_scheduled_subscription
    success, status = current_account.remove_scheduled_subscription ? [true,true]: [false,:not_found]
    render json: {success: success, status: status }
  end

  def remove_banner
    current_account.remove_redis_key(params[:banner].to_sym)
    render json: {success: true}
  end

  def cancel_popup
    render json: { acc_data: account_info(true) }
  end
  
  def thanks
    redirect_to :action => "plans" and return unless flash[:domain]
    # render :layout => 'public' # Uncomment if your "public" site has a different layout than the one used for logged-in users
  end
  
  def dashboard
    render html: 'Dashboard action, engage!', layout: true
  end
  
  def delete_logo
    current_account.main_portal.logo.destroy
    current_account.main_portal.save
    respond_to do |format|
      format.html { redirect_back(fallback_location: root_path) }
      format.js { render html: "success" }
    end
  end
  
  def delete_favicon
    current_account.main_portal.fav_icon.destroy
    current_account.main_portal.save
    
    respond_to do |format|
      format.html { redirect_back(fallback_location: root_path) }
      format.js { render html: "success" }
    end    
  end

  def update_languages
    update_language_attributes
    if @account.save
      flash[:notice] = t(:'common.success')
      redirect_to manage_languages_path
    else
      render :action => 'manage_languages'
    end
  end

  def manage_languages
  end

  def module_name_customization
    if !current_account.language.eql?(I18n.default_locale.to_s)
      flash[:error] = t('flash.general.access_denied')
      redirect_to edit_account_path
    end
    @config_hash = module_names_configuration
    @module_names = current_account.custom_translations_from_cache(current_account.language)
  end

  def restore_default
    portal = @account.main_portal
    logo = portal.logo
    logo.destroy if logo
    remove_favicon(portal)
    portal.preferences.merge!(
      'logo_link' => '',
      'tab_color' => DEFAULT_TAB_COLOR,
      'modern_tab_color' => DEFAULT_MODERN_TAB_COLOR,
      'theme_id' => '',
      'apply_dew_color' => true
    )
    if @account.save
      flash[:notice] = t(:'flash.portal_settings.preference.reset')
      redirect_to portal_preference_path
    else
      render action: 'portal_preference'
    end
  end

  def change_url
    load_object
    res = rebrand_helpdesk
    res, msg, new_url = change_to_new_url if res && validate_url_change?
    new_url = @account.full_domain if new_url.blank?
    msg = msg || 'success'
    render json: {status: res, msg: msg, url: new_url} 
  end

  def change_to_new_url
    ServiceObjects::Account::ChangeUrl.new(params[:old_url], params[:new_url]).perform
  end

  def validate_url_change?
    params[:new_url].present? && !params[:old_url]&.eql?("#{params[:new_url]}.#{AppConfig[:base_domain][Rails.env]}")
  end

  def yir_upgrade_request
    if year_in_review_enabled?
      if Rails.env.production? || Rails.env.staging?
        SubscriptionNotifier.requested_for_upgrade_yir(current_account, current_user).deliver_custom
        BaseRedis.add_to_hash(Redis::RedisKeys.key(:year_in_review, current_account.id),'upgrade_req', true)
      end
      respond_to do |format|
        format.html { head :ok }
      end
    else
      access_denied
    end
  end

  def change_sub_domain_url
    result = {}
    current_domain_url = current_account.full_domain
    res, msg, _ = ServiceObjects::Account::ChangeUrl.new(current_domain_url, params[:sub_domain]).perform
    if res == true
      port = Rails.env.development? ? ":#{request.port}" : ''
      result[:url] = current_account.full_domain + port
      result[:status] = msg
      render json: result
    elsif res == false
      result[:status] = msg
      render json: result, status: :unprocessable_entity
    else
      result[:status] = current_account.errors.any? ? current_account.errors.full_messages[0] : "error"
      render json: result, status: :unprocessable_entity
    end
  end

  def change_account_name
    result = { account_id: current_account.id, account_name: current_account.name }
    current_account.name = params[:account_name]&.strip
    if current_account.save
      result[:account_name] = current_account.name
      result[:status] = "success"
      render json: result
    else
      result[:status] = current_account.errors.any? ? current_account.errors.full_messages[0] : "error"
      render json: result, status: :bad_request
    end
  end

  protected


  def validate_mee_multiple_portals_erm_flag
    redirect_to admin_servicedesk_settings_path if Account.current.mee_multiple_portals_erm?
  end

    def dynamic_content_available?
      current_account.features_included?(:dynamic_content)
    end
    
    def load_object
      @obj = @account = current_account
    end
    
    def build_user
      @account.user = @user = User.new(params[:user])
    end
    
    def build_plan
      redirect_to action: 'plans' unless @plan = SubscriptionPlan.find_by(name: params[:plan])
      @account.plan = @plan
    end
    
    def build_primary_email_and_portal
       d_email = "support@#{@account.full_domain}"
       @account.build_primary_email_config(:to_email => d_email, :reply_email => d_email, :name => @account.name, :primary_role => true)
       @account.primary_email_config.active = true
      
      begin 
        locale = http_accept_language.compatible_language_from I18n.available_locales  
        locale = I18n.default_locale if locale.blank?
      rescue
        locale =  I18n.default_locale
      end    
      @account.build_main_portal(:name => @account.helpdesk_name || @account.name, :preferences => default_preferences, 
                               :language => locale.to_s() , :account => @account, :main_portal => true)
     
    end
 
    def default_preferences
      HashWithIndifferentAccess.new({bg_color: "#ebeef0", header_color: "#ffffff", tab_color: DEFAULT_TAB_COLOR, modern_tab_color: DEFAULT_MODERN_TAB_COLOR})
    end
  
    def redirect_url
      { :action => 'show' }
    end

    def rebrand_helpdesk
      main_portal = @account.main_portal
      logo_params = params[:logo_attributes]
      main_portal.name = params[:name] if params[:name].present?
      if logo_params.present? && !params.dig(:logo_attributes, :content).eql?('undefined')
        main_portal.logo_attributes = logo_params
        main_portal.fav_icon_attributes = logo_params
      end
      main_portal.save!
    end
    
    def authorized?
      %w(new create plans canceled thanks).include?(self.action_name) || 
      (self.action_name == 'dashboard' && logged_in?) ||
      privilege?(:manage_account)
    end 
    
    def admin_selected_tab
      @selected_tab = :admin
    end   

    def get_redirect_url
      case params[:redirect_option]
      when "admin_portal_template".freeze
        admin_portal_template_path(@account.main_portal_from_cache)
      when "account".freeze
        edit_account_path
      when 'portal_preference'.freeze
        portal_preference_path
      else
        admin_home_index_path
      end
    end

    def build_metrics
      return if params[:session_json].blank?
      
      begin  
        metrics =  JSON.parse(params[:session_json])
        metrics_obj = {}
        account_obj = {}
        account_obj[:first_referrer] = params[:first_referrer] if params[:first_referrer].present? 
        account_obj[:first_landing_url] = params[:first_landing_url] if params[:first_landing_url].present?
        account_obj[:fd_cid] = params[:fd_cid] if params[:fd_cid].present?
        if params[:user]
          account_obj[:email] = params[:user][:email]
          account_obj[:first_name] = params[:user][:first_name]
          account_obj[:last_name] = params[:user][:last_name]
          account_obj[:phone] = params[:user][:phone]
        else
          Rails.logger.info "Error while building conversion metrics. User Information is not been provided while creating an account"
        end
        metrics_obj[:referrer] = metrics["current_session"]["referrer"]
        metrics_obj[:landing_url] = metrics["current_session"]["url"]
        metrics_obj[:first_referrer] = params[:first_referrer]
        metrics_obj[:first_landing_url] = params[:first_landing_url]
        metrics_obj[:misc] = params[:misc]
        if metrics["location"].present?
          metrics_obj[:country] = metrics["location"]["countryName"] 
          account_obj[:country_code] = metrics["location"]["countryCode"]
          account_obj[:city] = metrics["location"]["cityName"]
          account_obj[:source_ip] = metrics["location"]["ipAddress"]
        end
        metrics_obj[:language] = metrics["locale"]["lang"]
        metrics_obj[:search_engine] = metrics["current_session"]["search"]["engine"]
        metrics_obj[:keywords] = metrics["current_session"]["search"]["query"]
        metrics_obj[:visits] = params[:pre_visits]

        if metrics["device"]["is_mobile"]
          metrics_obj[:device] = "M"
        elsif  metrics["device"]["is_phone"]
          metrics_obj[:device] = "P"
        elsif  metrics["device"]["is_tablet"]
          metrics_obj[:device] = "T"
        else
          metrics_obj[:device] = "C"  
        end

        metrics_obj[:browser] = metrics["browser"]["browser"]                 
        metrics_obj[:os] = metrics["browser"]["os"]
        metrics_obj[:offset] = metrics["time"]["tz_offset"]
        metrics_obj[:is_dst] = metrics["time"]["observes_dst"]
        metrics_obj[:session_json] = metrics
        account_obj[:source_ip] = (request.remote_ip || request.env["HTTP_X_FORWARDED_FOR"] || request.host_with_port || request.env["SERVER_ADDR"]) unless account_obj[:source_ip].present?
        return metrics_obj, account_obj
      rescue => e
        NewRelic::Agent.notice_error(e,{:custom_params => {:description => "Error occoured while building conversion metrics"}})
        Rails.logger.error("Error while building conversion metrics with session params: \n #{params[:session_json]} \n#{e.message}\n#{e.backtrace.join("\n")}")
        nil
      end
    end      

  private

  def handle_show_all_tickets_setting
    flag_value = ActiveModel::Type::Boolean.new.cast(account_attributes[:show_all_tickets])
    @account.account_additional_settings.additional_settings[:show_all_tickets] = flag_value
  end

  def accessible_permit_keys
    supported_lang_params? ? "Account::SUPPORTED_#{action_name.upcase}_FIELDS".constantize : "Account::#{action_name.upcase}_FIELDS".constantize
  end

  def permit_cname
    cname
  end

  def supported_lang_params?
    action_name.to_sym.eql?(:update_languages) && params.dig(cname, :account_additional_settings_attributes, :supported_languages)
  end

  def allowed_permit_action?
    [:rebrand, :update_portal_preference, :update_languages, :change_url, :update].include?(action_name.to_sym)
  end

  def check_pirate_language
    render template: "/errors/non_covered_feature", locals: { feature: :pirate_language } unless current_account.pirate_language?
  end

  def validate_account_theme
    return unless portal_preferences.key?(:theme_id)

    params[:account][:main_portal_attributes][:preferences][:theme_id] = '' and return if reset_account_theme_id?
    return head :bad_request if AccountConstants.supported_themes.exclude?(portal_theme_id.to_i)
  end

  def reset_account_theme_id?
    portal_preferences.key?(:theme_id) && portal_theme_id.blank?
  end

  def portal_theme_id
    portal_preferences[:theme_id]
  end

  def portal_preferences
    params[:account][:main_portal_attributes][:preferences]
  end

    def deliver_signup_page resp,data
      @open_id_url = resp.identity_url
      @call_back_url = params[:callback]   
      @account  = Account.new
      @account.domain = params[:domain].split(".")[0] 
      @account.name = @account.domain.titleize
      @account.google_domain = params[:domain]
      @user = @account.users.new   
      unless data.blank?
        @user.email = data["email"]
        @user.name = (data["first_name"] || '') +" "+ (data["last_name"] || '') 
      end
    end

    def set_account_values
      @open_id_url = params[:user][:uid]
      @call_back_url = params[:call_back]   
      @account  = Account.new
      @account.domain = params[:account][:google_domain].split(".")[0] 
      @account.name = @account.domain.titleize
      @account.google_domain = params[:account][:google_domain]
      @user = @account.users.new      
      @user.email = params[:user][:email]  
      @user.name = params[:user][:name]      
    end

    def get_account_for_sub_domain
      base_domain = AppConfig['base_domain'][Rails.env]    
      @sub_domain = params[:account][:sub_domain]
      @full_domain = @sub_domain+"."+base_domain
      @account =  Account.find_by(full_domain: @full_domain)
    end

    def get_full_domain_for_google
      base_domain = AppConfig['base_domain'][Rails.env]    
      @sub_domain = params[:account][:sub_domain]
      @full_domain = @sub_domain+"."+base_domain
    end

    def select_latest_shard(&block)
      Sharding.select_latest_shard(&block)
    end   

    def verify_open_id_user account   
      provider = 'open_id'
      identity_url = params[:user][:uid]
      email = params[:user][:email]
      @auth = Authorization.find_by(provider: provider, uid: identity_url, account_id: account.id)
      @current_user = @auth.user unless @auth.blank?
      @current_user = account.user_emails.user_for_email(email) if @current_user.blank?  
    end

    def build_signup_param
      params[:signup] = {}
      [:user, :account].each do |param|
        params[param].each do |key, value|
          params[:signup]["#{param}_#{key}"] = value
        end
      end

      params[:signup][:account_mode] = params.dig(:cloud_type, :name).eql?(AccountConstants::FRESHSERVICE_FOR_MSP_CLOUD_TYPE) ? AccountConstants::FRESHSERVICE_FOR_MSP_ACCOUNT_MODE : AccountConstants::ITSM_ACCOUNT_MODE
      params[:signup][:locale] = assign_language || http_accept_language.compatible_language_from(I18n.available_locales)
      params[:signup][:time_zone] = params[:utc_offset]
      metrics_obj, account_obj = build_metrics
      params[:signup][:metrics] = metrics_obj
      params[:signup][:account_details] = account_obj
      params[:signup][:organisation_id] = params[:org_id]
      params[:signup][:join_token] = params[:join_token]
      params[:signup][:msp_acct] = params[:msp_acct]
      params[:signup][:org_name] = params[:org_name]
      params[:signup][:org_domain] = params[:org_domain]
      params[:signup][:msp_freshid_signup] = params[:msp_freshid_signup]
      params[:signup][:skip_itim] = params[:skip_itim]
      params[:signup][:account_org_create] =  params[:signup][:account_org_create] || (Organisation.find_by(org_uid: params[:org_id]).try(:msp_org).present? if params[:org_id].present?)
      params[:signup][:ws_signup_params] = (params[:signup_type] || {})
      params[:signup][:signup_mode] = params[:signup_mode]
      params[:signup][:ubx_pc_version] = params[:misc][:ubx_pc_version] if params[:misc].present?
      params[:signup][:cloud_type_params] = params[:cloud_type] || {}
      params[:signup][:esm_essentials_signup] = params.dig(:signup, :cloud_type_params, :name)&.upcase == Subscription::CLOUD_TYPES[:esm]
      params[:signup][:custom_features] = custom_features_param
      params[:signup][:temp_features] = temp_features_param
      params[:signup] = params[:signup].permit(:user_email, :user_name, :user_last_name, :user_phone, :account_name, :account_mode, :account_lang, :account_freshid_version, :account_org_create, :msp_freshid_signup, :account_msp_website_signup, :account_domain, :locale, :time_zone, :organisation_id, :join_token, :msp_acct, :org_name, :msp_freshid_signup, :org_domain, :ubx, :esm, :esm_essentials_signup, :signup_mode, :skip_itim, :ubx_pc_version, cloud_type_params: {}, ws_signup_params: {}, metrics: {}, account_details: {}, custom_features: [], temp_features: [])
    end

    def esm_signup_param
      !Rails.env.production? ? !params[:non_esm] : true
    end

    def custom_features_param
      custom_features = Array(params[:custom_features])
      custom_features
    end

    def temp_features_param
      temp_features = Erm.config.temporary_features.keys & Array(params[:temp_features])
      temp_features
    end

    # Build signup param by parsing email.
    # Domain will be parsed as account_name and username before @ will be parsed as user_name
    def build_email_only_signup_param
      email = params.dig(:user, :email)
      unless email.match(AccountConstants::EMAIL_VALIDATOR)
        # rendering errors in nested array for consistency in error response witn new_signup_free
        render json: { success: false, errors: [[:email, I18n.t("activerecord.errors.messages.email_invalid")]].to_json } and return
      end
      match_data = EMAIL_PATTERN.match(email)
      user_name = match_data[1]&.gsub(/[0-9]/i, '')&.gsub(/[^a-z]/i, ' ')&.titleize
      account_name = match_data[2]&.gsub(/[^0-9a-z]/i, ' ')&.titleize
      params[:account] = {name: account_name, lang: params.dig(:account, :lang)}
      params[:user] = {email: email, name: user_name}
    end

    def add_to_crm
      if Rails.env.production?
        SidekiqWorker.enqueue_at(3.minutes.from_now, Interstellar::SubscriptionEventsWorker, { event: :new_signup })
      end
    end

    def immediate_account_cancel(feedback)
      update_crm
      deliver_mail(feedback)
      send_account_cancelled_email
      clear_account_data

      redirect_to AppConfig['app_website']
    end

    def set_additional_signup_params
      return if params.dig(:signup, :account_domain).present? && !AccountSignup::SignupHelper.local_signup_enabled?
      # account_domain can be provided during signup curl request, so we need to validate it through DomainGenerator in the new signup flow
      domain_generator = DomainGenerator.new(params[:signup].slice(:user_email, :account_name, :account_domain))
      if domain_generator.valid?
        params[:signup][:account_domain] = domain_generator.subdomain
      else
        render json: { success: false, errors: (domain_generator.errors).fd_json }, callback: params[:callback] 
      end
    end

    def set_account_parameters
      @account.account_additional_settings[:date_format] = account_attributes[:date_format]
      @account.account_additional_settings[:currency_symbol] = account_attributes[:currency_symbol]
      # Handle checkbox updates
      handle_show_all_tickets_setting if account_attributes.key?(:show_all_tickets)
      @account.time_zone = params[:account][:time_zone]
      @account.time_format = params.dig(:account, :time_format)
      @account.ticket_display_id = params[:account][:ticket_display_id]
      params[:account][:main_portal_attributes][:updated_at] = Time.now
      params[:account][:main_portal_attributes].extract!(:language) if @account.features_included?(:multi_language) && @account.supported_languages.size > 0
      # Add existing freshid portal data
      params[:account][:main_portal_attributes][:preferences][:freshid_portal] = @account.main_portal.preferences[:freshid_portal] if @account.main_portal.preferences[:freshid_portal].present?
      merge_preferences
      @account.main_portal_attributes = params[:account][:main_portal_attributes]
    end

    def validate_portal_language_inclusion
      return unless account_attributes[:supported_languages].present?
      if account_attributes[:supported_languages].include?(main_portal_language)
        flash[:error] = t('accounts.multilingual_support.portal_language_inclusion')
        redirect_to manage_languages_path
      end
    end

    def validate_main_language
      return unless language_support_languages_included?
      flash[:error] = t('accounts.multilingual_support.warning_msg')
      redirect_to manage_languages_path
    end

    def language_support_languages_included?
      params[:account][:main_portal_attributes][:language].present? &&
        @account.features_included?(:multi_language) && @account.supported_languages.any?
    end

    def main_portal_language
      return @account.language unless params[:account][:main_portal_attributes]
      params[:account][:main_portal_attributes][:language] || @account.language
    end

    def update_language_attributes
      @account.account_additional_settings[:supported_languages] = account_attributes[:supported_languages]
      @account.main_portal_attributes = params[:account][:main_portal_attributes]
    end

    def update_preference_attributes
      merge_preferences
      @account.main_portal_attributes = params[:account][:main_portal_attributes]
    end

    def spam_signup
      begin
        email = params[:signup][:user_email]
        domain = email.split("@").last
        restricted_domains = BaseRedis::SpamWatcher.smembers(Itil::RedisKeys::BLACKLISTED_SPAM_DOMAINS)
        if BaseRedis.sismember?(Redis::RedisKeys::WEB_SIGNUP_RESTRICTED_DOMAINS, domain) || restricted_domains.any? { |dmn| domain.include?(dmn) }
          CustomMailer.post({ subject: "Skipped Account Signup", to: Helpdesk::EMAIL[:devops_email],
            content: "Account #{params[:signup][:account_domain]} with contact info #{params[:signup][:user_email]} signup skipped in the pod #{PodConfig['CURRENT_POD']}"}).deliver_custom
          render json: { success: false, errors: [['blocked_email_domain', domain]] }, callback: params[:callback]
        end
      rescue Exception => e
        NewRelic::Agent.notice_error(e,{:description => "error occured in while checking spam at signup"})
      end
    end

    def enqueue_spam_checker(account_id)
      SidekiqWorker.enqueue(SignupSpamChecker, account_id: account_id)
    end

    def account_attributes
      params[:account][:account_additional_settings_attributes]
    end

    def assign_language
      params[:account][:lang] if params[:account][:lang] and Language.by_code(params[:account][:lang]).present?
    end

    def merge_preferences
      preferences = @account.main_portal.preferences
      incoming_prefs = params.dig(:account, :main_portal_attributes, :preferences) || {}
      incoming_prefs['classic_ui_enabled'] = incoming_prefs['classic_ui_enabled'].to_bool if incoming_prefs.key?('classic_ui_enabled')

      preferences.merge!(incoming_prefs)
      params[:account][:main_portal_attributes][:preferences] = preferences
    end

    def remove_favicon(portal)
      favicon = portal.fav_icon
      favicon.destroy if favicon
    end

    def validate_cancel_params
      access_denied if current_account.account_cancel_revertible_key_exists?
      if request.post?
        CANCEL_REQUIRED_PARAMS.each_with_object(params[:account]) do |key, obj|
          obj.require(key)
        end
        params[:account].permit(*(CANCEL_ALLOWED_PARAMS + CANCEL_REQUIRED_PARAMS))
      end
    end

    def verify_captcha_token
      # Skip for omnibar-originated signups
      return if params[:source] == 'omnibar'

      # Skip if turnstile enforcement is not enabled (memoized for 1 minute)
      return unless turnstile_captcha_enabled?

      # Always strip bypass param from params if present
      bypass_value = params['misc']&.delete(TURNSTILE_BYPASS_PARAM)

      # Trusted internal caller bypass
      if bypass_value.to_s == 'true'
        Rails.logger.info "[TURNSTILE_VERIFICATION] Bypassed via trusted param"
        return
      end

      # Enforce turnstile validation
      token = params.dig('misc', 'turnstile_token')
      begin
        result = Captcha::TurnstileVerificationService.call(token: token)
        Rails.logger.info "[TURNSTILE_VERIFICATION] Verification result: #{result.inspect}"
        return true if result[:success]
        raise Captcha::VerificationError, 'Captcha verification failed'
      rescue Captcha::VerificationError => e
        Rails.logger.error "[TURNSTILE_VERIFICATION] Error during verification: #{e.message}"
        render json: { success: false, errors: ['turnstile_token', e.message] },
               status: :unprocessable_entity
      end
    end

    def turnstile_captcha_enabled?
      MemoizeUntil.min(:turnstile_captcha_enabled) do
        BaseRedis.key_exists?(Redis::RedisKeys::TURNSTILE_CAPTCHA_ENABLED)
      end
    end
end
