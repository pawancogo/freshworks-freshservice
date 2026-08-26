# encoding: utf-8
module SsoUtil

  # new SSO constants
  SSO_TYPES = [
    [:none, "0"],
    [:simple, "1"],
    [:saml, "2"]
  ]
  SSO_TYPE_BY_KEY = Hash[SSO_TYPES]
  SSO_TYPE_BY_VAL = Hash[SSO_TYPES.map { |i| [i[1], i[0]] }]

  SAML_NAME_ID_FORMAT="urn:oasis:names:tc:SAML:1.1:nameid-format:emailAddress"
  SSO_ALLOWED_IN_SECS = 300
  SSO_CLOCK_DRIFT = 60 # No of secs the response time can be before the server time .. Keep this very low for security
  FIRST_NAME_STRS = ["firstName", "givenname" , "FirstName", "User.FirstName", "username"].map &:to_sym  # username will always return something
  LAST_NAME_STRS = ["lastName", "surname", "LastName", "User.LastName"].map &:to_sym
  NUMBER_REGX = /^[-+]?\d+(.\d+)?$/
  SSO_USER_CUSTOM_FIELD_MAPPING = {
    number: Integer,
    url: 'URL',
    date: Date,
    phone_number: String,
    checkbox: 'Boolean',
    paragraph: String,
    text: String,
    dropdown_blank: 'DROPDOWN'
  }.freeze

  SAML_ATTRIBUTES = [:jobTitle, :phone, :mobile, :department, :reportingManager, :address, :timeZone, :language, :location, :vipUser]

  SAML_CUSTOM_FIELDS_PREFIX = 'custom_field_'.freeze

  SAML_SSO_RESPONSE_SETTINGS = { allowed_clock_drift: SSO_CLOCK_DRIFT, skip_recipient_check: true }

  FRESHID_FIELDS = [:firstName, :lastName, :mobile, :phone, :jobTitle].freeze

  class SAMLResponse

    attr_accessor :email, :error_message, :attributes

    def initialize(valid, email, error_message, attributes)
      @valid = valid
      @email = email
      @error_message = error_message ? error_message : ""
      @attributes = attributes
    end

    def valid?
      @valid
    end
  end


  class SsoFieldValidationError < StandardError
  end


  def sso_login_page_redirect
    #redirect to SSO login page
    sso_url = nil
    if current_portal.is_saml_sso?
      settings = get_saml_settings(current_portal)
      auth_params = {}
      if current_account.force_authn_for_public_url? && request.referrer.present?
        redirect_list = Itil::Approval::APPROVALS_PATH_BY_CLASS.values.uniq
        referrer_path = URI(request.referrer).path
        auth_params[:RelayState] = referrer_path  if redirect_list.any? { |link| referrer_path.include?(link) }
        if referrer_path.include?("/public/approvals/") && params[:request_details]
          auth_params[:RelayState] = params[:request_details]
          session[:return_to] = request.referrer
        end
      end
      sso_url = OneLogin::RubySaml::Authrequest.new.create(settings, auth_params)
    else
      sso_url = generate_sso_url(current_portal.sso_login_url)
    end
    redirect_to sso_url
  end

  def get_saml_settings(portal)
    settings = OneLogin::RubySaml::Settings.new

    settings.issuer = "#{request.protocol}#{request.host}"
    settings.assertion_consumer_service_url = "#{request.protocol}#{request.host}/login/saml"

    settings.idp_cert_fingerprint = portal.cert_fingerprint
    settings.idp_sso_target_url = portal.sso_login_url
    settings.name_identifier_format = SAML_NAME_ID_FORMAT
    settings.idp_cert_fingerprint_algorithm = XMLSecurity::Document::SHA256
    settings.force_authn = true if current_account.force_authn_for_public_url?
    settings
  end

  def add_agent_to_round_robin
    # adds agent to round_robin_redis when user first logins thru support_login,mobile,sso,saml,google,yammer
    return unless @current_user_session && current_user && current_user.agent? && current_user.agent.available? && current_account.features_included?(:round_robin)
    enqueue_toggle_agent_worker if !current_account.nullify_current_login? || (current_account.nullify_current_login? && first_consecutive_web_login?)
  end

  def handle_sso_response(sso_data)
    user_email_id = sso_data[:email]
    attributes = sso_data[:attributes]

    @current_user = current_account.user_emails.user_for_email(user_email_id)

    if @current_user && @current_user.deleted?
      cookies["mobile_access_token"] = { :value => 'failed', :http_only => true } if is_native_mobile?
      Rails.logger.info t(:'flash.login.deleted_user', locale: :en)
      flash[:error] = t(:'flash.login.deleted_user')
      redirect_to login_normal_url and return
    end

    if current_account.multi_account_msp_enabled? && @current_user.try(:freshid_enabled_agent?)
      redirect_to_freshid_login and return
    end

    if !@current_user
      @current_user = create_user(user_email_id, current_account, nil)
    end

    save_sso_attributes(@current_user, attributes)

    @user_session = @current_user.account.user_sessions.new(@current_user)
    @user_session.web_session = true unless is_native_mobile?
    if @current_user.persisted? && @user_session.save
      @current_user_session = @user_session#assigned to get checked in add_agent_to_round_robin method in sso_util
    #if (!@current_user.new_record? && @user_session.save)
      if is_native_mobile?
        set_cookies_for_mobile @current_user
      end
      remove_old_filters  if @current_user.agent?
      flash[:notice] = t(:'flash.login.success')
      if grant_day_pass_for_portal(true)
        if current_account.force_authn_for_public_url? && params[:RelayState]
          params[:RelayState] = params[:RelayState].concat("#approval") if params[:RelayState].include?("/helpdesk/tickets/")
          redirect_url = params[:RelayState]&.to_s
          redirect_back_or_default(redirect_url || '/')
        else
          redirect_url = params[:redirect_to]&.to_s
          redirect_back_or_default(redirect_url || '/')
        end
      else
        Rails.logger.error "Failed to grant day passes."
        redirect_to login_normal_url
      end
    else
      cookies["mobile_access_token"] = { :value => 'failed', :http_only => true } if is_native_mobile?
      Rails.logger.error "Failed to save user session. Errors : #{@user_session.errors.full_messages.inspect}"
      flash[:error] = t(:'flash.login.failed')
      redirect_to login_normal_url
    end
  end

  def handle_saml_response_from_freshid(user, user_metadata)
    return if user.deleted? || user_metadata[:userInfo].blank?
    # The user lang/timezone should be updated during the user create but, if in idp these values are not configured
    # it will be updated with Org lang and timezone so if new user we are updating with acc lvl lang and timezone
    user_metadata[:new_user] = user.login_count <= 1
    saml_fields = build_user_info_params(user_metadata)
    if user.account.login_with_alias? && !user.agent?
      secondary_emails = user.secondary_user_emails.map(&:email)
      saml_fields[:freshid_fields].merge!({ u_emails: secondary_emails,
                              old_sec_emails: secondary_emails,
                              old_pri_email: user.email
                            })
    end
    user.update_freshid_user(saml_fields[:freshid_fields])
    save_sso_attributes(user, saml_fields[:other_fields], {
      freshid_update: true
    })
  end

  def validate_saml_response(portal, saml_xml)

    user_name = user_email_id = error_message = ""
    custom_attributes = Hash.new

    response = OneLogin::RubySaml::Response.new(saml_xml, SAML_SSO_RESPONSE_SETTINGS)
    response.settings = get_saml_settings(portal)
    response.settings.issuer = nil
    valid_response = response.is_valid?
    if valid_response
      user_email_id = get_email_id(portal, response)
      user_name = response.attributes[:username] # default user name is actually just the part before @ in the email

      first_name = get_first_match(response.attributes , FIRST_NAME_STRS)
      last_name = get_first_match(response.attributes , LAST_NAME_STRS)
      
      custom_attributes = get_other_attributes(response.attributes, SAML_ATTRIBUTES)

      custom_attributes[:custom_fields] = extract_custom_fields(response.attributes) 

      user_name = first_name if first_name

      custom_attributes[:firstName] = user_name
      custom_attributes[:lastName] = last_name
      set_redis_after_auth if current_account.force_authn_for_public_url? && params[:RelayState] && response.settings.force_authn
    else
      error_message = " Validation Failed :  #{response.errors}"
    end
    SAMLResponse.new(valid_response, user_email_id, error_message, custom_attributes)
  end

  def set_redis_after_auth
    return if User.current.nil?
    key = Redis::RedisKeys.multi_key(:agent_force_auth, User.current.id, session.id)
    BaseRedis.set_key(key, params[:RelayState])
    BaseRedis.set_expiry(key, 300)
  end

  def generate_sso_url url
      return url if current_portal.is_saml_sso?
      host_url = "host_url=#{request.host}"
      url += (url.include? "?") ? "&#{host_url}" : "?#{host_url}"
      url
  end

  def set_other_attributes(user, attributes)

    user.first_name = attributes[:firstName] unless attributes[:firstName].blank?
    user.last_name = attributes[:lastName] unless attributes[:lastName].blank?
    user.phone = attributes[:phone] unless attributes[:phone].blank?
      
    user.job_title = CGI.unescapeHTML(attributes[:jobTitle]) unless attributes[:jobTitle].blank?
    user.mobile = attributes[:mobile] unless attributes[:mobile].blank?
    user.vip_user = attributes[:vipUser] unless attributes[:vipUser].blank?
    
    unless attributes[:custom_fields].blank?
          custom_field_hash = {}
          allowed_custom_fields = Account.current.contact_fields.select {|k| k.custom_field?}.map { |cf| [cf.name, cf.dom_type] }
          allowed_custom_fields.each do |cf_details|
            field_name = cf_details[0].start_with?("cf_") ? cf_details[0][3..-1] : cf_details[0]
            unless attributes[:custom_fields][field_name].blank? # we need to ignore the custom fields whose value is empty or nil
              # we need to pass the freshservice custom field alais name for validation of choices. 
              validate_custom_field(cf_details[0], attributes[:custom_fields][field_name], SSO_USER_CUSTOM_FIELD_MAPPING[cf_details[1]],field_name)
              custom_field_hash[cf_details[0]] = attributes[:custom_fields][field_name]
            end
          end
          user.assign_attributes({custom_field: custom_field_hash})  unless custom_field_hash.blank?
    end

    r_mgr_email = attributes[:reportingManager]
    unless r_mgr_email.blank?
      manager = Account.current.user_emails.user_for_email(r_mgr_email)
      if manager.blank?
        manager = create_user(r_mgr_email, Account.current, nil)
        manager_saved = manager.save
      end
      user.reporting_manager_id = manager.try(:id) unless manager.deleted?
    end

    user.address = CGI.unescapeHTML(attributes[:address]) unless attributes[:address].blank?

    unless Account.current.freshid_org_v2_enabled?
      user.time_zone = CGI.unescapeHTML(attributes[:timeZone]) unless attributes[:timeZone].blank? or !Account.current.features_included?(:multi_timezone)
      user.language = attributes[:language] unless attributes[:language].blank? or !Account.current.features_included?(:multi_language)
    end

    unless attributes[:location].blank?
      location = Account.current.cmdb_locations.find_by(name: CGI.unescapeHTML(attributes[:location]))
      user.location = location unless location.blank?
    end

    user
  end

  def create_user(email, account,identity_url=nil,options={})
    @contact = account.users.new
    if options[:first_name].present?
      @contact.first_name = options[:first_name]
      @contact.last_name = options[:last_name] if options[:last_name].present?
    elsif options[:name].present?
      @contact.name =  options[:name]
    end
    @contact.phone = options[:phone] unless options[:phone].blank?
    @contact.email = email
    @contact.helpdesk_agent = false
    @contact.language = (Portal.current || Account.current.main_portal_from_cache).language
    @contact
  end

  private

    def save_sso_attributes(user, attributes, options={})
      user = set_other_attributes(user, attributes) unless attributes.blank?
      user.active = true unless options[:freshid_update]
      if !user.persisted? || user.changed? || user.custom_field_changed?
        user.save
      end

      #assign department to user
      if user.persisted?
        dep_name = CGI.unescapeHTML(attributes[:department]) unless attributes[:department].blank?
        unless dep_name.blank?
          department = Account.current.departments.find_or_create_by(name: dep_name)
          user.department_users = [user.department_users.find_or_create_by(department_id: department.id)] unless department.blank?
        end
      end
    end

    def build_user_info_params(user_metadata)
      new_user = user_metadata.delete(:new_user)
      user_info = user_metadata[:userInfo]
      user_info = JSON.parse(user_metadata[:userInfo], symbolize_names: true) if user_metadata[:userInfo].is_a? String
      user_info.each { |key, value| user_info[key] = user_info[key].first if user_info[key].kind_of?(Array) }
      freshid_fields = filter_freshid_fields(user_info, new_user)

      custom_fields = user_info.slice!(*SAML_ATTRIBUTES)
      user_info[:custom_fields] = extract_custom_fields(custom_fields.stringify_keys!) if custom_fields.present?
      {
        freshid_fields: freshid_fields,
        other_fields: user_info
      }
    end

    def filter_freshid_fields(user_info, new_user)
      # filter freshid fields, to update directly to freshid.
      freshid_fields = {}
      FRESHID_FIELDS.each do |freshid_field|
        freshid_fields[freshid_field.to_s.underscore.to_sym] = user_info.delete(freshid_field) if user_info[freshid_field].present?
      end

      # FS-46145
      # Have commented this method, because this is causing issue around the OIDC/OAUTH flow. FRESHID has to come up with solution and ETA to fix this permenantly
      # freshid_fields = prep_lang_and_tz(user_info, new_user, freshid_fields) if Account.current.freshid_org_v2_enabled?

      freshid_fields
    end

    # if IDP sends nil or invalid value we have to set the user time_zone and language value to Account Time zone not the Org default (en / Eastern Time US)
    def prep_lang_and_tz(user_info, new_user, freshid_fields)
      if new_user || user_info.key?(:preferredLanguage) || user_info.key?(:locale)
        locale = user_info.delete(:locale) || user_info.delete(:preferredLanguage)
        freshid_fields[:language] = User::FRESHID_LANGUAGE_MAPPING.fetch(locale&.to_sym, (Portal.current || Account.current.main_portal_from_cache).language)
      end
      freshid_fields[:time_zone] = (ContactConstants::TIMEZONES.include?(user_info[:timezone]) ? user_info.delete(:timezone) : Account.current.time_zone) if new_user || user_info.key?(:timezone)
      freshid_fields
    end

    def get_other_attributes(attributes, keys)
      attributes_hash = Hash.new
      keys.each do |key|
        attributes_hash[key] = attributes[key] if attributes[key]
      end
      attributes_hash
    end
    
    def get_first_match(attributes , keys)
      keys.each do |key|
        return attributes[key] if attributes[key]
      end
      nil #not found
    end


    def set_cookies_for_mobile user       
      cookies["mobile_access_token"] = { :value => user.mobile_auth_token , :http_only => true } 
      cookies["fd_mobile_email"] = { :value => user.email, :http_only => true } 
      cookies["is_agent"] = { :value => user.helpdesk_agent, :http_only => true }
      cookies["account_id"] = { value: current_account.id, http_only: true }
      cookies["user_id"] = { value: user.id, http_only: true }
    end

    def get_email_id(portal, response)
      email_id_attr = portal.email_id_attr
      email_id_attr.nil? ? response.name_id : response.attributes[email_id_attr]
    end

    def extract_custom_fields(attributes)
      custom_fields = {}
      attributes.each do |name, values|
        next unless name.start_with?(SAML_CUSTOM_FIELDS_PREFIX)
        cf_name = name.sub(SAML_CUSTOM_FIELDS_PREFIX, '')
        if values.class.eql?(Array)
          # just to make sure we are taking first element if the value is coming as an array
          custom_fields[cf_name] = values.first 
        else
          custom_fields[cf_name] = values
        end
      end
      custom_fields
    end

     def validate_custom_field(field_name, value, type, display_field_name)
        if type == Date 
            # Ruby Date.parse not throwing exception of invalid date strings, so using below 
            # expression. it is to better to move this to some common place, since we are checking this in imports and all
            valid = ((value =~ CommonConstants::ISO_DATE_REGEX) && Date.iso8601(value) && Date.parse(value)).present? rescue false
            raise SsoFieldValidationError, I18n.t("flash.login.invalid_field_value", data_type: 'Date' , field_name: display_field_name ,value:  value ) unless valid
        elsif type == 'DROPDOWN'
            field_name_choices = Account.current.contact_fields.find_by(name: field_name).choices.map { |h| h[:value] }
            raise SsoFieldValidationError, I18n.t("flash.login.invalid_field_value", data_type: 'DROPDOWN' ,field_name:  display_field_name ,value:  value ) unless field_name_choices.include?(value)          
        elsif type == 'Boolean'
         raise SsoFieldValidationError, I18n.t("flash.login.invalid_field_value", data_type: 'Boolean' ,field_name:  display_field_name ,value:  value ) if CommonConstants::CHECK_BOX_VAL.exclude?(value.to_s)
        elsif type == 'URL'
          raise SsoFieldValidationError, I18n.t("flash.login.invalid_field_value", data_type:  'URL' ,field_name:  display_field_name ,value:  value ) unless UriParser.valid_url?(value)
        elsif type == Integer
          raise SsoFieldValidationError, I18n.t("flash.login.invalid_field_value", data_type:  'number' ,field_name:  display_field_name ,value:  value ) unless NUMBER_REGX =~ value
        else
          raise SsoFieldValidationError, I18n.t("flash.login.invalid_field_value", data_type:  type.to_s ,field_name:  display_field_name ,value:  value ) if value.class != type
        end
  end

  def first_consecutive_web_login?
    # current_login_at is updated only on first consecutive web login request.
    @user_session.record&.previous_changes&.include?(:current_login_at)
  end

  def store_web_request_info
    # web_request is stored in RequestStore to  prevent updates to user attributes and round_robin_queue on api, mobile and consecutive web login requests
    return unless current_account.nullify_current_login?
    RequestStore.store[:web_request] = web_request?
  end

  def enqueue_toggle_agent_worker
    SidekiqWorker.enqueue(Helpdesk::ToggleAgentFromAllGroups, { account_id: current_account.id,
        user_id: current_user.id, })
  end
end
