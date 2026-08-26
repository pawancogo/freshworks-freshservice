require 'yajl/json_gem'
require 'pagy'
require 'pagy/extras/countless'
require 'pagy/extras/array'
require 'pagy/extras/overflow' # added to handle overflow page issue
class ApiApplicationController < MetalApiController
  include FreshserviceSdk::Msp::Controller::Callbacks
  include Msp::Controller::WorkspaceAccess
  include FreshserviceSdk::WorkspaceStrategies::ModuleConfig

  before_action :determine_pod, :response_info
  # do not change the exception order # standard error has to have least priority hence placing at the top.
  rescue_from StandardError, with: :render_500
  rescue_from ActionController::UnpermittedParameters, with: :invalid_field_handler
  rescue_from ShardNotFound, with: :record_not_found
  rescue_from DomainNotReady, with: :record_not_found
  rescue_from ActiveRecord::RecordNotFound, with: :record_not_found
  rescue_from ActiveRecord::StatementInvalid, with: :db_query_error
  rescue_from Mysql2::Error::ConnectionError, with: :db_conn_error
  rescue_from ActiveRecord::AdapterNotSpecified, with: :adapter_not_specified
  rescue_from RangeError, with: :range_error

  protect_from_forgery with: :exception
  include ::ApplicationConcern
  # to be included after ApplicationConcern to override select_shard
  include ::InfraConcerns::AroundReplicaExtension
  skip_before_action :verify_authenticity_token
  before_action :verify_authenticity_token, if: :csrf_check_reqd?

  # Do not change the order as record_not_unique is inheriting from statement invalid error
  rescue_from ActiveRecord::RecordNotUnique, with: :duplicate_value_error
  rescue_from ConsecutiveFailedLoginError, with: :login_error_handler
  rescue_from ActionController::InvalidAuthenticityToken, with: :render_error_and_return

  rescue_from Paperclip::AdapterRegistry::NoHandlerError, with: :paperclip_no_handler

  # Check if content-type is appropriate for specific endpoints.
  # This check should be done before any app specific filter starts.
  before_action :validate_content_type
  include RenderRequestConcern
  include EsmAuthorization
  private :route_not_found

  # App specific Before filters Starts
  # All before filters should be here. Should not be moved to concern. As the order varies for API and Web
  around_action :select_shard
  before_action :set_current_account, :set_shard_for_payload, :set_client_ip
  before_action :set_trace_baggage, if: -> { Account.current.present? }
  before_action :set_current_workspace, :check_user_workspace, if: proc { admin_module }
  before_action :set_migration_thread, if: -> { partner_migration? && !bulk_api? }
  before_action :ensure_proper_protocol
  before_action :ensure_proper_fd_domain, unless: :private_api?
  include Authority::FreshdeskRails::ControllerHelpers
  before_action :check_account_state
  before_action :redirect_to_workspace_selection, if: :workspace_setup_pending?
  before_action :set_time_zone, :check_day_pass_usage_with_user_time_zone, :set_msg_id
  before_action :check_session, if: :private_api?
  before_action :set_cache_buster
  include AuthenticationSystem
  include Itil::AuthenticationSystem
  include HelpdeskSystem
  include SubscriptionSystem
  include Mobile::MobileHelperMethods
  # App specific Before filters Ends

  include DecoratorConcern
  include Pagy::Backend
  include DataVersion::Controller
  include Admin::GettingStartedHelper

  before_action { |c| c.requires_feature feature_name if feature_name }

  before_action { |c| c.safe_send("requires_feature_for_#{params[:action]}") if validate_action_feature? }

  # before_load_object and after_load_object are used to stop the execution exactly before and after the load_object call.
  # Modify ApiConstants::LOAD_OBJECT_EXCEPT to include any new methods introduced in the controller that does not require load_object.
  before_action :before_load_object, :load_object, :after_load_object, except: ApiConstants::LOAD_OBJECT_EXCEPT

  # Used to check if update contains no parameters.
  before_action :check_params, only: :update

  include ::UtilityConcerns::StrongParameters

  before_action :redirect_to_signup_user_activation_page, if: :signup_user_activation_pending?
  before_action :redirect_to_questionnaire_setup_page, if: -> { questionnaire_setup_mandatory_enabled? && questionnaire_setup_pending? }

  # Redefine below method in your controllers to perform validations that do not require a DB call.
  before_action :validate_params, only: [:create, :update]

  # Manipulating the parameters similar to the attributes that the model understands.
  before_action :sanitize_params, only: [:create, :update]

  # This is not moved inside create because, controlelrs redefining create needn't call build_object again.
  before_action :before_build_object, :build_object, only: [:create]

  # Validating the filter params sent in the url for filtering collection of objects.
  before_action :validate_filter_params, only: [:index]

  before_action :validate_url_params, only: [:show]
  before_action :persist_user_agent
  before_action :check_privilege_of_original_user, if: :is_assumed_user?

  def set_trace_baggage
    OpenTelemetry::Trace.current_span.set_attribute(
			'account.id', Account.current.id
		)
  end

  def index
    load_objects
  end

  def create
    assign_protected
    if @item.save
      render_201_with_location
    else
      render_custom_errors
    end
  end

  def show
    # load_object will load the object and show.json.api will render the result.
  end

  def update
    assign_protected
    render_custom_errors unless @item.update(params[cname])
  end

  def destroy
    if @item.destroy
      head 204
    else
      render_custom_errors
    end
  end

  def params_hash(param)
    return param.to_h.with_indifferent_access if param.respond_to?(:to_h)
    param
  end

  protected

    def requires_feature(feature)
      is_arr = feature.is_a?(Array)
      return if is_arr ? current_account.has_features?(feature) : current_account.features_included?(feature)
      features = is_arr ? feature.join(',') : feature.to_s
      render_request_error(:require_feature, 403, feature: features.titleize)
    end

    def msp_enabled?
      defined?(@is_msp) ? @is_msp : @is_msp = current_account.features_included?(:msp_plugin)
    end

    def requires_temp_feature(feature)
      features = Array(feature)
      return if features.all? { |feature_name| current_account.account_additional_settings_from_cache.flags[feature_name.to_s] }
      render_request_error(:require_feature, 403, feature: features.join(','))
    end

  private

    def set_migration_thread # moving the job to MigrationQueue and disabling notification for this thread
      ::Current::PartnerMigration.enable_partner_migration!
      Current::MigrationQueue.enable_migration_queue!
      EmailNotification.disable_notification(Account.current)
      Thread.current["zenimport_#{Account.current.id}"] = true
    end

    def response_info
      RequestStore.store[:extra_credits] = 0
    end

    def render_500(e)
      fail e if Rails.env.development? || Rails.env.test?
      notify_new_relic_agent(e, description: 'Error occured while processing api request')
      Rails.logger.error("API 500 error: #{params.inspect} \n#{e.message}\n#{e.backtrace.join("\n")}")
      render_base_error(:internal_error, 500)
    end

    def duplicate_value_error(e)
      notify_new_relic_agent(e, description: 'Duplicate Record Error.')
      Rails.logger.error("Duplicate Entry Error: #{params.inspect} \n#{e.message}\n#{e.backtrace.join("\n")}")
      render_request_error(:duplicate_value, 409)
    end

    def range_error(e)
      # http://ruby-doc.org/core-2.1.0/RangeError.html
      # https://github.com/mislav/will_paginate/blob/master/lib/will_paginate/page_number.rb#L18
      # We are rescuing the exception without validating in order to avoid manipulations in every request to validate a rare scenario.
      if e.message.starts_with?('invalid offset') && params[:page].respond_to?(:to_i) && @per_page && ((params[:page].to_i - 1) * (@per_page + 1)) > ApiConstants::PAGE_MAX
        # raised by will_paginate gem
        render_errors({ page: :max_limit_page })
      else
        # unexpected exception
        notify_new_relic_agent(e, description: 'Invalid Offset Error.')
        render_base_error(:internal_error, 500)
      end
      Rails.logger.error("Invalid Offset Error: #{params.inspect} \n#{e.message}\n#{e.backtrace.join("\n")}")
    end

    def db_query_error(e)
      notify_new_relic_agent(e, description: 'Invalid/malformed query error occured while processing api request')
      Rails.logger.error("DB Query Invalid Error: #{params.inspect} \n#{e.message} \n#{e.backtrace.join("\n")}")
      if BaseRedis.key_exists?(Redis::RedisKeys::FS_MYSQL_UPGRD_IN_PRGS) && (e.message.include?('The MySQL server is running with the --read-only option') || e.message.include?("Lost connection to MySQL server during query"))
        render_base_error(:bad_gateway, 502) # Sending 502 for mysql read only error during upgrades to auto retry from edge
      else
        render_base_error(:internal_error, 500)
      end
    end

    def db_conn_error(excep)
      raise excep if !(BaseRedis.key_exists?(Redis::RedisKeys::FS_MYSQL_UPGRD_IN_PRGS) && excep.message.include?('Lost connection to MySQL server during query')) # re-raise to follow existing handling if any
      render_base_error(:bad_gateway, 502) # Sending 502 for mysql read only error during upgrades to auto retry from edge
    end

    def record_not_found(e)
      p "-----record_not_found"
      # Render 404 if domain is not present else 500.
      if e.is_a?(ShardNotFound)
        Rails.logger.error("API V2 request for invalid host. Host: #{request.host}")
        head 404
      elsif e.is_a?(DomainNotReady)
        render_base_error(:domain_not_ready, 404)
      else
        # notify_new_relic_agent(e, description: 'ActiveRecord::RecordNotFound error occured while processing api request')
        Rails.logger.error("Record not found error. Domain: #{request.host} \n params: #{params.inspect} \n#{e.message}")
        render_base_error(:invalid_id, 404, id: params[:id].to_i)
      end
    end

    def adapter_not_specified(_exception)
      env['SHARD'] = nil
      render_base_error(:unprocessable_entity, 422)
    end

    def invalid_field_handler(exception) # called if extra fields are present in params.
      return if handle_invalid_multipart_form_data(exception.params) || handle_invalid_parseable_json(exception.params)
      inaccessible_fields = @all_fields ? @all_fields.flat_map(&:last) & exception.params : []
      invalid_fields = exception.params - inaccessible_fields
      errors = Hash[invalid_fields.map { |v| [v, :invalid_field] } + inaccessible_fields.map { |v| [v, :inaccessible_field] }]
      render_errors errors
    end

    def handle_invalid_multipart_form_data(exception_params)
      return false unless request.raw_post == exception_params.join && request.headers['CONTENT_TYPE'] =~ /multipart\/form-data/
      render_request_error :invalid_multipart, 400
      true
    end

    def handle_invalid_parseable_json(exception_params)
      return false unless exception_params.join == '_json'
      render_request_error :invalid_json, 400
      true
    end

    def login_error_handler(e)
      if e.failed_login_count
        Rails.logger.debug "API V2 #{e.message}. Attempt: #{e.failed_login_count}"
        render_request_error :password_lockout, 403, max_count: User::CONSECUTIVE_FAILED_LOGIN_ATTEMPTS
      else
        Rail.logger.debug "Exception: ConsecutiveFailedLoginError, Message: #{e.message}, Backtrace: #{e.backtrace}"
        render_base_error(:internal_error, 500)
      end
    end

    def ensure_proper_fd_domain # 404
      return true unless Rails.env.production?
      unless ApiConstants::ALLOWED_DOMAIN == request.domain && current_account.full_domain != ApiConstants::DEMOSITE_URL # API V2 not permitted on Demosites
        Rails.logger.error "API V2 request for not allowed domain. Domain: #{request.domain}"
        head 404
      end
    end

    def ensure_proper_protocol
      # Since channel API can be used only within Freshworks, we are allowing channel API to access through http.
      # This is required to access through *.edge domain with `X-FW-ORIGINAL-DOMAIN` header
      return true if private_api? || channel_api? || Rails.env.test? || Rails.env.development?
      render_request_error(:ssl_required, 403) unless request.ssl?
    end

    def check_account_state
      render_request_error(:account_suspended, 403) unless current_account.active?
    end

    def set_cache_buster
      response.headers['Cache-Control'] = 'no-cache, no-store, max-age=0, must-revalidate'
      response.headers['Pragma'] = 'no-cache'
      response.headers['Expires'] = 'Wed, 13 Oct 2010 00:00:00 UTC'
    end

    def feature_name
      # Template method - Redefine if the controller needs requires_feature before_action
    end

    def validate_action_feature?
      # Template method. Redefine with array of actions for which feature needs to be checked.
    end

    def validate_content_type
      unless get_request? || request.delete? || valid_content_type?
        render_request_error :invalid_content_type, 415, content_type: request.media_type
      end
    end

    def before_build_object
      # Template method to stop execution just before build_object
    end

    def before_load_object
      # Template method to stop execution just before load_object
    end

    def load_object(items = scoper)
      @item = items.find_by(id: params[:id])
      log_and_render_404 unless @item
    end

    def after_load_object
      # Template method to stop execution immediately after load_object
    end

    def check_params # update withut any params, is not allowed.
      render_request_error :missing_params, 400 if params[cname].blank?
    end

    def before_validation
      # Template method - can be used to limit the parameters sent based on the permissions of the user before creating.
    end

    def validate_params
      # Redefine below method in your controllers to check strong parameters and other validations that do not require a DB call.
    end

    def sanitize_params
      # This will be used to map incoming parameters to parameters that the model would understand
    end

    def prepare_array_fields(array_fields = [])
      array_fields.each do |array_field|
        if create? || params[cname].key?(array_field)
          array_value = Array.wrap params[cname][array_field]
          params[cname][array_field] = array_value.uniq.reject(&:blank?)
        end
      end
    end

    def build_object
      @item = scoper.new(params_hash(params[cname]))
    end

    def validate_filter_params(additional_fields = [])
      # This method has been overridden by index actions that have filters on them.
      # The respective filter validation classes would inherit from FilterValidation to include validations on pagination options.
      params.permit(*ApiConstants::DEFAULT_INDEX_FIELDS, *additional_fields)
      @filter = FilterValidation.new(params, nil, true)
      render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
    end

    def validate_url_params
      # Template method - If embedding is present in show action, this can be used to validate
      # the imput sent using strong params and custom validations.
    end

    # will take scoper as one argument.
    def load_objects(items = scoper)
      @items = paginate_items(items)
    end

    def paginate_items(items)
      # in order to avoid unnecessary count query pagy_countless is used.
      pagy, paginated_items = items.is_a?(Array) ? pagy_array(items, items: per_page, page: page) :
        pagy_countless(items, items: per_page, page: page, outset: offset)
      add_link_header(page: (page + 1)) if pagy.next
      paginated_items
    end

    # Add link header if next page exists.
    def add_link_header(query_parameters)
      response.headers['Link'] = construct_link_header(query_parameters)
    end

    def add_total_entries(total_items)
      response.headers['X-Search-Results-Count'] = total_items.to_s
    end
    # Construct link header for paginated collection
    def construct_link_header(updated_query_parameters)
      query_string = '?'

      # Construct query string with updated_query_parameters.
      request.query_parameters.merge(updated_query_parameters).each { |x, y| query_string = "#{query_string}#{x}=#{y}&" }
      "<#{engine_url_for}#{query_string.chop}>; rel=\"next\""
    end

    def engine_url_for
      url_for(only_path: false)
    end

    def assign_protected
      # Template method - Assign attributes that cannot be mass assigned.
    end

    # Using optional parameters for extensibility
    def render_201_with_location(template_name: "#{controller_path.gsub(%r{channel/|migration/}, '')}/#{action_name}", location_url: "#{nscname}_url", item_id: @item.id)
      render template_name, location: send(location_url, item_id), status: 201
    end

    # succeeded and failed should be an array.
    # status should be an integer (possibly HTTP 200).
    def render_bulk_action_response(succeeded, failed, status = 200, template_name = "#{controller_path}/bulk_action")
      @succeeded = succeeded
      @failed = failed
      (@failed || []).each { |item| item[:errors] = ErrorHelper.format_error(item[:errors], item[:error_options] || {}) }
      log_error_response @failed if @failed.present?
      render(template_name, status: status)
    end

    def nscname # namespaced controller name
      controller_path.gsub(%r{channel/|migration/}, '').gsub('/', '_').singularize
    end

    def set_custom_errors(_item = @item)
      # This is used to manipulate the model errors to a format that is acceptable.
    end

    def render_service_errors(msg = nil, status = 500)
      @response_data = { message: msg || I18n.t("common.something_went_wrong") }
      render '/response', status: status
    end

    def build_options(item, merge_item_error_options)
      options = set_custom_errors(item) # this will set @error_options if necessary.

      # Remove raw errors from model if remove option specified
      Array.wrap(options.delete(:remove)).each { |field| item.errors.delete(field) } if options

      # Rename keys in error_options if error_options_mappings exists
      if merge_item_error_options && item.error_options
        ErrorHelper.rename_keys(error_options_mappings, item.error_options)
        (options ||= {}).merge!(item.error_options)
      end
    end

    def render_custom_errors(item = @item, merge_item_error_options = false)
      render_errors(item.errors, build_options(item, merge_item_error_options) || {})
    end

    def render_formatted_errors(errors, status: :bad_request)
      @json_response = { errors: errors }.to_json
      Rails.logger.error "API V2 Error Response : #{@json_response}"
      render '/json_response', status: status
    end

    # Error options field mappings to rename the keys Say, agent in ticket error will be replaced with responder_id
    def error_options_mappings
      {}
    end

    def render_errors(errors, meta = {})
      if errors.present?
        @errors = ErrorHelper.format_error(errors, meta)
        log_error_response @errors
        render '/bad_request_error', status: error_response_status
      else
        # before_callbacks may return false without populating the errors hash.
        Rails.logger.error("API Error Hash empty :: Params: #{params.inspect}")
        notify_new_relic_agent(StandardError, description: 'API Error Hash empty', params: params)
        render_base_error(:internal_error, 500)
      end
    end

    # `error_response_status` method can be overridden in the child controller, which wants other http error response codes to be overridden.
    # This is mainly for 400 to be overridden as 422 in terms of invalid/missing params case.
    def error_response_status
      ErrorHelper.find_http_error_code(@errors)
    end

    def cname
      controller_name.singularize
    end

    def cname_params
      params[cname]
    end

    def access_denied
      if api_current_user
        Rails.logger.error "API 403 Error: customer  = #{api_current_user.customer?}"
        render_request_error :access_denied, 403
      else
        render_request_error :invalid_credentials, 401
      end
    end

    def daypass_not_available
      Rails.logger.error "API 403 Error: customer  = #{api_current_user.customer?}"
      render_request_error(:day_pass_not_available, 403)
    end

    def api_current_user
      Rails.logger.debug("acu - usr:#{@current_user&.id}")
      return @current_user if defined?(@current_user)
      channel = params[:channel] || request.headers[:channel]
      params.delete(:channel)
      Rails.logger.debug("acu - chn: #{channel_api? || (!channel && (private_api? || (get_request? && !request.authorization)))}")

      if (channel_api? || private_api?) && AuthHelper.freshid_token_present?(request.headers)
        Rails.logger.info("Authenticate with Fresh ID")
        return fresh_id_authentication
      end
      # we can move this check to below if block if all the channel apis are moved to only JWT auth.
      return set_user_from_jwt if force_jwt_auth?
      # channel param can be removed once other services are moved to auth based approach
      if channel_api? || (!channel && (private_api? || (get_request? && !request.authorization )))
        return set_user_from_jwt if check_for_jwt_headers?
        # For native mobile login v3, we will have freshid token in header and for others we can check for server side session management flag. This is to ensure that existing mobile apps are not broken until they migrate to login v3.
        if Account.current&.er_server_side_session_mgmt? && server_side_authentication_enabled_for_mobile?
          set_user_from_heimdall_headers
        elsif current_user_session
          set_user_from_session # fall back to old session based auth
        end
      else
        # Start : Added logic for verifying the public api's with FreshId enabled tokens
        return set_user_from_freshid_token if AuthHelper.get_freshid_enabled_source?(request.headers)
        return set_user_from_fid_oauth_token(request.authorization, request.path, request.method) if fid_oauth_token_validation?
        # End : Added logic for verifying the public api's with FreshId enabled tokens
        set_user_from_pwd_and_token channel
      end
      Rails.logger.debug("acu - c-usr:#{@current_user&.id}")
      render_error_and_return unless private_api_user_check? # To-do: Need to move this logic of current_user check to a wrapper
      @current_user
    end

  def fresh_id_authentication
    token = AuthHelper.freshid_token(request.headers)
    jwt_valid = AuthHelper.validate_fid_token(token)
    if jwt_valid
      render_error_and_return(:record_not_found, 404) unless (@current_user = AuthHelper.get_user_by_username(jwt_valid.first['email']))
    else
      render_error_and_return(:unauthorized_error, 401)
    end
    @current_user
  end

    # Introduced method for handling freshId tokens received from MKP.
    def set_user_from_freshid_token
      Rails.logger.debug("received fid header suffidt - usr : #{request.authorization.split(' ')[1]}")
      jwt_valid = AuthHelper.validate_fid_token(request.authorization.split(' ')[1])
      Rails.logger.debug("suffidt token validate status  : #{jwt_valid}")
      if jwt_valid
        Rails.logger.debug("suffidt received email  - #{jwt_valid[0]['email']}")
        render_error_and_return(:record_not_found, 404) unless (@current_user = AuthHelper.get_user_by_username(jwt_valid[0]['email']))
      else
        render_error_and_return(:unauthorized_error, 401)
      end
      @current_user
    end

    def set_user_from_pwd_and_token(channel = nil)
      authenticate_with_http_basic do |username, password|
        via_email = email_given?(username)
        Rails.logger.debug("set_usr_tkn - email:#{via_email} channel: #{channel.present?}")
        render_request_error(:unsupported_authentication_type, :unauthorized) and return if via_email && Account.current.disabled_v2_api_basic_auth?
        return if via_email && current_account.disable_user_pass_api_auth?
        Rails.logger.info("Basic Auth Used - Account: #{Account.current.id} - Path: #{request.path}") if via_email
        @current_user = via_email ? AuthHelper.get_email_user(username, password, request.ip) : (channel ? AuthHelper.get_integration_auth_user(username, password, channel) : AuthHelper.get_token_user(username))
      end
    end

    def set_user_from_fid_oauth_token(auth_header, req_path, req_method)
      begin
        Rails.logger.debug("Begin FID oauth validation : p=#{req_path}, m=#{req_method}")
        @current_user = FsApi::Auth::FidOauthAuthenticator.new(auth_header, req_path, req_method).authenticate
      rescue FsApi::Auth::AuthException => e
        Rails.logger.error("Error while authenticating - #{e.code} for oauth token validation")
        render_request_error(e.code, e.status, e.msg_hash) and return
      end
    end

    def set_user_from_heimdall_headers
      begin
        super
      rescue => e
        Rails.logger.error("Error while authenticating - via server side session mgmt #{e.message}\n#{e.backtrace.join("\n")}")
        return
      end
    end

    def set_user_from_jwt
      auth = AuthHelper.check_jwt_format(request.headers["Authorization"])
      jwt_valid = AuthHelper.validate_service_token(auth) if auth.present?
      render_error_and_return(:unauthorized_error, 401) unless jwt_valid
      if jwt_valid
        Rails.logger.info("Run as user?: #{request.headers['run-as-user'].present?}")
        Rails.logger.info("Jwt Issuer: #{AuthHelper.issuer(auth)}")
        if (run_as_user = request.headers["run-as-user"]).present?
          render_error_and_return unless (@current_user = AuthHelper.get_user_by_username(run_as_user, request.headers['allow-inactive-user'].presence))
        else
          @current_user = current_account.system_user_from_cache
        end
      end
      Rails.logger.debug("jwt- cu:#{@current_user&.id}")
      return @current_user
    end

    def check_for_jwt_headers?
      Rails.logger.debug("acu - authhd: #{request.headers["Authorization"] =~ /^Token (.*)/}")
      request.headers["Authorization"] =~ /^Token (.*)/
    end

    def set_user_from_session
      @current_user = (session.key?(:assumed_user)) ? (current_account.users.find session[:assumed_user]) : current_user_session.record
      if session.key?(:original_user)
        Current.original_user = session[:original_user]
        @original_user = current_user_session.record if current_account.secret_groups_enabled?
      end
      stale_record = current_user_session.stale_record
      if @current_user
        @current_user.update_failed_login_count(true) if @current_user.failed_login_count != 0 && login_via_email?
        # to avoid query to check for password expiry. We know for sure that passowrd won't be expired if record is not nil
        @current_user.password_expired = false
      elsif stale_record && stale_record.password_expired
        @current_user = stale_record # stale_record would be set in case of password expiry. record would be nil.
      end
    end

    def private_api_user_check?
      @current_user || AuthHelper.get_pvt_api_exclusion_list.include?(request[:controller])
    end

    def render_error_and_return(status = :access_denied, code = 403)
      render_request_error(status, code) and return unless performed?
    end

    def ember_source?
      # checking if it's in app private api call from ember page
      private_api? && request.authorization.nil?
    end

    def ember_or_native_mobile?
      @ember_or_native_mobile ||= ember_source? || is_native_mobile?
    end

    def private_api?
      Current.private_api?
    end

    def fid_oauth_token_validation?
      BaseRedis.get_key(Redis::RedisKeys::FID_OAUTH_SUPPORT).present? && AuthHelper.freshid_oauth_token?(request.authorization)
    end

    def channel_api?
      request.path.starts_with?(::ApplicationConcern::CHANNEL_NAMESPACE)
    end

    def channel_private_api?
      request.path.starts_with?(::ApplicationConcern::CHANNEL_PRIVATE_NAMESPACE)
    end

    def channel_api_jwt_enforced?
      MemoizeUntil.min(:channel_api_jwt_enforced) do
        BaseRedis.get_key(Redis::RedisKeys::CHANNEL_API_JWT_ENFORCED).present?
      end
    end

    # Force JWT authentication for channel APIs.
    # When CHANNEL_API_JWT_ENFORCED Redis key is set: new flow — (channel_api? || channel_private_api?) && !force_jwt_auth_excepted_action?
    # When Redis key is not set: legacy flow — base returns false; subclasses that override force_jwt_auth? to true
    #   (e.g. channel/internal/email_configs_controller) still force JWT; subclasses that only override
    #   force_jwt_auth_except_actions (e.g. ticket/channel/freshdesk) get base false and do not force JWT.
    # fixing for the following security bugs :: [FS-214964] [FS-225416] [FS-214870] [FS-214991][FS-214974]
    def force_jwt_auth?
      return false unless channel_api_jwt_enforced?
      (channel_api? || channel_private_api?) && !force_jwt_auth_excepted_action?
    end

    # Override in subclass to exclude actions from forced JWT for channel APIs. Subclasses inherit this.
    # Returns nil by default to avoid allocating an array on every request.
    # Example: def force_jwt_auth_except_actions; %i[webhook health]; end
    def force_jwt_auth_except_actions
      nil
    end

    def force_jwt_auth_excepted_action?
      return false unless force_jwt_auth_except_actions
      actions = Array(force_jwt_auth_except_actions).map(&:to_sym)
      actions.include?(action_name.to_sym)
    end

    def csrf_check_reqd?
      return false unless private_api?
      web_request? && !get_request?
    end

    def handle_unverified_request
      super
      cookies.delete 'user_credentials'
      current_user_session.destroy unless current_user_session.nil?
      @current_user_session = @current_user = nil
      access_denied
    end

    def email_given?(username)
      return @email_given if defined?(@email_given)
      @email_given ||= username.try(:include?, '@')
    end

    def login_via_email?
      email_given?(params[:k])
    end

    def qualify_for_day_pass? # this method is redefined because of api_current_user
      api_current_user && api_current_user.occasional_agent? && !current_account.subscription.trial? && !is_assumed_user?
    end

    def check_privilege # this method is redefined because of api_current_user
      if api_current_user&.occasional_agent? && !grant_day_pass_for_portal(true, true)
        daypass_not_available
        return false
      elsif api_current_user.nil? || (api_current_user.customer? && !api_current_user.requester_with_pm_access?) || !allowed_to_access?
        access_denied
        return false
      elsif verify_password_expired?
        # Rails.logger.debug 'API V2 Password expired error'
        render_request_error :password_expired, 403
        return false
      end
      true
    end

    def verify_password_expired?
      return @pwd_expired if defined?(@pwd_expired)
      @pwd_expired ||= (login_via_email? && (api_current_user.password_expired || password_expired_for_user?))
    end

    def password_expired_for_user?
      # password_expired attribute would be nil if check was not done previously.
      # This check is to avoid queries getting fired in password_expired? method.
      api_current_user.password_expired.nil? && api_current_user.password_expired?
    end

    def allowed_to_access? # this method is redefined because of api_current_user
      if admin_module
        set_current_workspace
        esm_allowed?
      else
        return false unless ABILITIES.key?(resource)
        fetch_privileges.each do |privilege|
          if [:all, action].include? privilege.action
            return true if api_current_user.privilege?(privilege.name, privilege.load_object(current_account, params), options: { workspace_id: validatable_workspace_id, account_level_access:  privilege.account_level_access }) ||
                         (privilege.check_owns_object && api_current_user.owns_object?(privilege.load_object(current_account, params)))
          end
        end
        false
      end
    end

    def check_freddy_privileges?(privileges)
      return true if current_account.freddy_copilot_exception?
      workspace_id = current_account.multi_workspace_mode? ? validatable_workspace_id : Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      return false unless workspace_id
      privileges.all? { |privilege| api_current_user.privilege?(privilege, nil, options: { workspace_id: workspace_id }) }
    end

    def set_current_account
      if Account.current # This would be present because of fd_api_throttler.
        @current_account = Account.current # setting instance variables
        @current_portal = @current_account.main_portal_from_cache # setting instance variables
      else
        current_account.make_current
      end
      User.current = api_current_user
      Thread.current[:original_user_rec] = @original_user
    rescue ActiveRecord::RecordNotFound, ShardNotFound
      Rails.logger.error("API V2 request for invalid account. Host: #{request.host}")
      head 404
    rescue ActiveSupport::MessageVerifier::InvalidSignature # Authlogic throw this error if signed_cookie is tampered.
      render_request_error :credentials_required, 401
    end

    def get_request?
      @get_request ||= request.get?
    end

    def can_send_user? # if user_id or email of a user, is included in params, the api_current_user should have ability to assume that user.
      user_id = params[cname][:user_id]
      email = params[cname][:email]
      if user_id || email
        @user = current_account.user_emails.user_for_email(email) if email # should use user_for_email instead of find_by_email
        @user ||= current_account.all_users.find_by(id: user_id)
        if @user && @user != api_current_user && !is_allowed_to_assume?(@user)
          render_request_error(:invalid_user, 403, id: @user.id, name: @user.name)
          return false
        end
      end
      true
    end

    def paginate_options(is_array = false)
      options = {}
      @per_page = per_page # user given/defualt page number
      options[:per_page] =  is_array ? @per_page : @per_page + 1 # + 1 to find next link unless scoper is array
      options[:offset] = @per_page * (page - 1) unless is_array # assign offset unless scoper is array
      options[:page] = page
      options[:total_entries] = options[:page] * options[:per_page] unless is_array # To prevent paginate from firing count query unless scoper is array
      options
    end

    def page
      (params[:page] || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:page]).to_i
    end

    def per_page
      (params[:per_page] || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]).to_i
    end

    # used only for private conversations list api, can be extended for other private apis if needed
    # used only for pagy_countless outset option
    def offset
      (params[:offset] || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:offset]).to_i
    end

    def get_fields(constant_name, item = @item, owned_by_field = :user_id) # retrieves fields that strong params allows by privilege.
      constant = constant_name.constantize
      get_fields_from_constant(constant, item, owned_by_field)
    end

    def get_fields_from_constant(constant, item, owned_by_field)
      # all_fields is used to differentiate between junk fields and inaccessible_fields in invalid_field_handler.
      # all_fields should not be modified as it a reference to the constant and not a separate object.
      # item is sent to privilege to accomodate owned_by privileges.
      @all_fields = constant
      fields = constant[:all] || []
      owned_by_permissions = constant.except(:all).keys & ApiConstants::PRIVILEGES_WITH_OWNEDBY
      permissions = constant.except(:all, *owned_by_permissions).keys
      permissions.each { |key| fields += constant[key] if privilege?(key) }
      owned_by_permissions.each { |key| fields += constant[key] if privilege_or_owns_object?(key, item, owned_by_field) }
      fields
    end

    def privilege_or_owns_object?(key, item, owned_by_field)
      # this method assumes that,
      # when load_object is not called then the action is a create action,
      # other actions using owned_by permissions is, presently a non-existent and in future also, a rare scenario
      # when user_id parameter is not present in the request, then api_current_user.id will be assigned eventually to the record.
      # # Should have either the privilege or owns the object
      privilege?(key) || object_of_current_user?(item, owned_by_field)
    end

    def object_of_current_user?(item, owned_by_field)
      owner_id_same_as_current_user?(owned_by_field) && (item.nil? || api_current_user.owns_object?(item))
    end

    def owner_id_same_as_current_user?(owned_by_field)
      params[cname].try(:[], owned_by_field).nil? || params[cname][owned_by_field] == api_current_user.id
    end

    def update?
      @update ||= current_action?('update')
    end

    def create?
      @create ||= current_action?('create')
    end

    def show?
      @show ||= current_action?('show')
    end

    def destroy?
      @destroy ||= current_action?('destroy')
    end

    def index?
      @index ||= current_action?('index')
    end

    def quick_assign?
      @quick_assign ||= current_action?('quick_assign')
    end

    def current_action?(action)
      action_name.to_s == action
    end

    def string_request_params?
      @string_request_params ||= (request.media_type.try(:include?, 'multipart/form-data') || get_request? || request.delete?)
      @string_request_params
    end

    def content_type_json?
      @json_request ||= request.content_mime_type.ref.eql?(:json)
    end

    def valid_content_type?
      return true if request.content_mime_type.nil?
      content_type_json?
    end

    def paperclip_no_handler(exception)
      Rails.logger.error "#{exception.inspect}\n#{exception.backtrace.join("\n")}"
      render_base_error(:unprocessable_entity, 422)
    end

    def set_time_zone
      Time.zone = private_api? ? TimeZone.set_time_zone : ApiConstants::UTC
    end

    def notify_new_relic_agent(exception, custom_params = {})
      options_hash = { uri: request.original_url, custom_params: custom_params.merge(method: request.method, params: params, x_request_id: request.uuid) }
      NewRelic::Agent.notice_error(exception, options_hash)
    end

    def increment_api_credit_by(value)
      RequestStore.store[:extra_credits] += value
    end

    def check_privilege_of_original_user
      clear_assumed_session && access_denied unless original_user_obj.present? && current_user.present? && allowed_to_assume_identity?(original_user_obj, current_user)
    end

    def log_and_render_404(item_id = params[:id])
      p "-----log_and_render_404"
      Rails.logger.debug "API V2 Item not present. Id: #{item_id}, method: #{params[:action]}, controller: #{params[:controller]}"
      head 404
    end

    def check_day_pass_usage_with_user_time_zone
      user_zone = TimeZone.find_time_zone
      Time.use_zone(user_zone) { check_day_pass_usage }
    end

    def day_pass_expired_json
      @error = BaseError.new(I18n.t('agent.day_pass_expired'))
      render template: '/base_error', status: :forbidden and return
    end

    def request_host
      @request_host ||= request.host
    end

    def department_search_enabled?
      current_account.department_search_enabled?
    end

    def async_api_response(request_id)
      full_url = engine_url_for
      full_url.slice!(url_for(only_path: true))
      {
        job_id: request_id,
        href: "#{full_url}/api/#{private_api? ? '_' : 'v2'}/jobs/#{request_id}"
      }
    end

    def render_view(blueprint, data, status = 200, options = {}, send_location = false, location = nil)
      @response_data = blueprint.render_as_hash(data, options)
      if send_location
        location_url = location.presence || "#{nscname}_url"
        render "/response", location: send(location_url, @item.id), status: status
      else
        render_data(@response_data, status: status)
      end
    end

    def admin_module
      false # can be overriden in individual admin modules if esm ACL logic needs to be applied for current workspace.
    end

    def api_admin_module?
      !private_api? && admin_module
    end

    def global_module?
      return true if admin_module && mod.present? && strictly_global?
      super
    end

    def mod
      nil # can be overriden in individual admin modules with the respective module name.
    end

    def validatable_workspace_id
      params[:workspace_id] # can be overriden in individual data modules if workspace_id needs to modified.
    end

    # introduced this method to avoid calling render /'response' directly - json.api depreciation
    def render_data(data, status: :ok)
      @response_data = data
      render '/response', status: status
    end

    def current_context
      @current_context ||= begin
        Account.current.workspaces_from_cache_by_display_ids.fetch(workspace_context, Account.current.workspaces_from_cache_by_display_ids[Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
      end
    end

    def workspace_context
      (params.dig(cname, :workspace_id) || params[:workspace_id]).to_i
    end
end
