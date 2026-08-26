# frozen_string_literal: true
module Software::SaasAppUserProcessor
  extend ActiveSupport::Concern
  include Helpdesk::ToggleEmailNotification
  include Itil::OthersRedis

  @@redis_lock = FdLock::Lock.new(BaseRedis.connection.redis)

  # ApplicationConstants are defined with scalar params to be allowed, but the patch in api_initializer.rb handles vector params too.
  # But that's patched only for API layer. So, defining a new constant with the vector params structure for sources, usage_data, additional_data
  # Allowing correlation_id as a valid param in app_users payload to push into central for future use case
  CREATE_APP_USER_FIELDS = (Software::ApplicationUserConstants::DEFAULT_CREATE_FIELDS - %w(sources user_id) + %w(correlation_id) + [{ sources: [] }, { usage_data: [] }, { additional_data: [:last_sync_date, { usage: [:key, :value, :metric, value: []] }] }]).deep_freeze

  def create_app_users(args, properties)
    # accepts user email only
    @action = :create
    @success, @failures = [], []
    sort_app_users(args)
    initialize_redis_key(args, properties)
    before_callbacks(args, properties)
    create_sources # to avoid concurrency issues while creating sources in itil_field_choices
    app_users_create(properties)
    @application&.update_users_count(false) if @success.any? { |result| result[:action] == 'created' }
  end

  private
  def initialize_redis_key(args, properties)
    @redis_key = Redis::RedisKeys.multi_key(:saas_app_user_data_processor, Account.current.id, properties.correlation_id)
  end

  def parse_redis_value(redis_value, properties)
    @processed_user_index, failed_time = redis_value.split('_')
    @last_update_time = failed_time.to_datetime
  end

  def before_callbacks(args, properties)
    load_application(args, properties)
    remove_processed_users(args, properties) # to handle sidekiq retry
    set_app_users(args)
    check_permitted_params(args[:application_users])
    # NOTE: contract related validations & processings are not included since contract information is not fetched through SaaS discovery
    process_params(args, properties)
    set_email_user(properties)
    update_usage_data
    load_items(args)
    set_app_user_by_user_id
  end

  def load_application(args, properties)
    @application = Cmdb::Application.find(args[:application_id])
    properties.config_id = @application.config_id
    properties.instance_identifier = @application.instance_identifier
    properties.application_id = @application.id
    properties.application_name = @application.name
  rescue ActiveRecord::RecordNotFound => e # creating unified error format for known error
    build_errors({ application_id: :'not found' })
    raise e # rethrowing error since the request can't be continued.
  end

  def load_items(args)
      @items = @application.application_users.where(user_id: get_valid_user_ids)
  end

  def process_params(args, properties)
    user_filter = Software::ApplicationUserFilterValidation.new(args)
    @app_users.each do |app_user|
      validate_user_data(args, app_user, user_filter, properties)
      sanitize_user_data(app_user)
    end
  end

  def validate_user_data(args, app_user, user_filter, properties)
    ParamsHelper.assign_and_clean_params(Software::ApplicationUserConstants::API_FIELD_MAPPING, app_user[:data])
    error_hash = []
    validate_params_helper(app_user, user_filter, app_user[:data], properties, error_hash)
    validate_additional_data(args, user_filter, app_user, properties, error_hash)
    return if app_user[:valid]
    failures_hash(app_user[:payload], "Validation Failed: #{error_hash}")
    errors_hash(properties, app_user[:payload], error_hash)
  end

  def sanitize_user_data(app_user)
    return unless app_user[:valid]
    if app_user[:data][:source].present?
      app_user[:data][:source_list] = RailsFullSanitizer.sanitize(app_user[:data].delete(:source))
    else
      Cmdb::ApplicationUser.sanitize_array(:sources, app_user[:data])
      app_user[:data][:source_list] = app_user[:data].delete(:sources)
    end
    app_user[:data][:user_email].downcase! if app_user[:data][:user_email].present?
    sanitize_additional_data(app_user)
  end

  # Create - part
  def sort_app_users(args)
    args[:application_users] = args[:application_users].sort_by { |app_user| app_user[:user_email] || '' }
  end

  # In case of sidekiq retry, removing already created/updated data from the payload
  def remove_processed_users(args, properties)
    processed_value = get_others_redis_key(@redis_key)
    return unless processed_value.present?
    parse_redis_value(processed_value, properties)
    Rails.logger.info("[#{properties.correlation_id}] SaaS Processor: Retry attempt for Account: #{Account.current.id}, Application: #{@application.id}, already processed users count: #{@processed_user_index}")
    args[:application_users] = args[:application_users].slice(@processed_user_index.to_i, args[:application_users].size)
  end

  def set_app_users(args)
    @app_users = []
    args[:application_users].each do |app_user_data|
      @app_users << { valid: true, data: app_user_data.deep_dup, payload: app_user_data.deep_dup }
    end
  end

  def check_permitted_params(args)
    ActionController::Parameters.new(application_users: args).permit(application_users: CREATE_APP_USER_FIELDS)
  end

  def validate_additional_data(args, user_filter, app_user, properties, error_hash)
    return if user_filter.errors[:usage].any? || user_filter.errors[:additional_data].any? || app_user[:data][:additional_data].blank?
    usage_filter = Software::ApplicationUserUsageValidation.new(args)
    app_user[:data][:additional_data][:usage].each do |usage_data|
      validate_params_helper(app_user, usage_filter, usage_data, properties, error_hash)
    end
  end

  def validate_params_helper(app_user, filter, data, properties, error_hash)
    filter.instance_variable_set('@action', @action.to_s)
    filter.set_instance_variables(data)
    valid = filter.valid?
    filter.remove_validated_attributes(data.keys)
    return if valid
    app_user[:valid] = false
    build_custom_errors(filter, true)
    build_error_response.each { |error| error_hash << error }
  end

  def sanitize_additional_data(app_user)
    return unless app_user[:data][:additional_data].present?
    app_user[:data][:additional_data][:last_sync_date] = Time.parse(app_user[:data][:additional_data][:last_sync_date]).utc if app_user[:data][:additional_data][:last_sync_date].present?
    app_user[:data][:additional_data_attributes] = app_user[:data].delete(:additional_data)
  end

  def get_valid_user_ids
    @app_users.map { |app_user| app_user[:data][:user_id].presence if app_user[:valid] }.compact
  end

  def get_valid_user_emails
    @app_users.map { |app_user| app_user[:data][:user_email].presence if app_user[:valid] }.compact
  end

  def set_email_user(properties)
    user_emails = get_valid_user_emails
    return unless(user_emails.present?)
    email_vs_user_id = Hash[UserEmail.where(email: user_emails).pluck(:email, :user_id)]
    disable_user_activation(Account.current)
    @app_users.each do |app_user|
      next unless app_user[:valid]
      find_or_create_user(email_vs_user_id, app_user, properties)
    end
  ensure
    enable_user_activation(Account.current)
  end

  def find_or_create_user(email_vs_user_id, app_user, properties)
    begin
      if(email_vs_user_id[app_user[:data][:user_email]].present?)
        app_user[:data][:user_id] = email_vs_user_id[app_user[:data][:user_email]]
      else
        create_user_with_email(email_vs_user_id, app_user, properties)
      end
    rescue ActiveRecord::RecordNotUnique
      user_id = UserEmail.find_by(email: app_user[:data][:user_email])&.user_id
      if user_id
        email_vs_user_id[app_user[:data][:user_email]] = user_id
        retry
      else
        app_user[:valid] = false
        failures_hash(app_user[:payload], 'User creation failed: User not found in retry case')
        errors_hash(properties, app_user[:payload], [{ code: :unexpected_error, field: :user_email, message: 'User creation failed: User not found in retry case' }])
      end
    end
  end

  def create_user_with_email(email_vs_user_id, app_user, properties)
    if Account.current.fd_lock_mode?
      key_to_be_locked = "users_#{Account.current.id}_#{app_user[:data][:user_email]}"
      begin
        Rails.logger.info("[Lock Acquisition] Trying to acquire lock for key: #{key_to_be_locked}")
        lock_key = @@redis_lock.grab_lock(key_to_be_locked)
        Rails.logger.info("[Lock Acquired] Successfully acquired lock for key: #{key_to_be_locked}")
        user_id = UserEmail.find_by(email: app_user[:data][:user_email])&.user_id
        Rails.logger.info("Check user record for user_email #{app_user[:data][:user_email]} having user_id #{user_id}")
        unless user_id
          user_sobj = UserCreateService.new({user_params: {email: app_user[:data][:user_email]}})
          Rails.logger.info("Inside create new record for user_email #{app_user[:data][:user_email]}")
          user_sobj.call
          user = user_sobj.user
        end
        app_user[:data][:user_id] = (user_id.presence || user.id)
        email_vs_user_id[app_user[:data][:user_email]] = (user_id.presence || user.id)
      ensure
        @@redis_lock.release_lock(key_to_be_locked, lock_key)
        Rails.logger.info("[Lock Released] Successfully released lock for key: #{key_to_be_locked}")
      end
    else
      user_sobj = UserCreateService.new({user_params: {email: app_user[:data][:user_email]}})
      user = user_sobj.user
      if user_sobj.call
        app_user[:data][:user_id] = user.id
        email_vs_user_id[app_user[:data][:user_email]] = user.id
      else
        error_response = build_error_response(user.errors)
        # to retry fetch user from DB
        Rails.logger.info("[#{properties.correlation_id}] SaaS concurrency error for #{app_user[:data][:user_email]}, Application: #{@application.id}, error: #{error_response}") and raise ActiveRecord::RecordNotUnique.new(:duplicate_value) if duplication_error?(error_response, app_user)
        app_user[:valid] = false
        failures_hash(app_user[:payload], "User creation failed: #{error_response}")
        errors_hash(properties, app_user[:payload], error_response)
      end
    end
  end

  def set_app_user_by_user_id
    @app_user_by_user_id = @items.each_with_object({}) { |obj, hash| hash[obj.user_id] = obj } || {}
  end

  def create_sources
    new_sources = []
    payload_sources = @app_users.flat_map { |app_user| app_user[:data][:source_list] }.compact
    payload_sources.uniq!
    existing_sources = Cmdb::ApplicationUserSource.where(value: payload_sources).map { |src| src.value.downcase }
    payload_sources.each do |src|
      new_sources << { value: src } unless existing_sources.include?(src.downcase)
    end
    Cmdb::ApplicationUserSource.create(new_sources) if new_sources.present?
  end

  def app_users_create(properties)
    processed_count = 0
    @app_users.each do |app_user|
      next processed_count += 1 unless app_user[:valid]
      item = @app_user_by_user_id[app_user[:data][:user_id]]
      if app_user[:data].key?(:usage_data)
        app_user = process_usage(app_user, item, properties)
        next processed_count += 1 unless app_user[:valid]
        assign_last_discovery_date(app_user) if app_user[:data][:usage_data] > 0 && (item.blank? || item.last_discovery_date.nil?) # set last_discovery_date for first time to new users or existing users having usage data.
      end
      if item.present?
        if Account.current.fd_lock_mode?
          key_to_be_locked = "cmdb_app_users_#{Account.current.id}_#{properties.application_id}_#{app_user[:data][:user_id]}"
          begin
            Rails.logger.info("[Lock Acquisition] Trying to acquire lock for key: #{key_to_be_locked}")
            lock_key = @@redis_lock.grab_lock(key_to_be_locked)
            Rails.logger.info("[Lock Acquired] Successfully acquired lock for key: #{key_to_be_locked}")
            handle_update(app_user, item, properties)
          ensure
            @@redis_lock.release_lock(key_to_be_locked, lock_key)
            Rails.logger.info("[Lock Released] Successfully released lock for key: #{key_to_be_locked}")
          end
        else
          handle_update(app_user, item, properties)  # No locking if conditions aren't met
        end
      else
        handle_create(app_user, properties)
      end
      processed_count += 1
    end
  ensure
    process_result(properties, processed_count)
  end

  # created this method to fix rubocop
  def process_result(properties, processed_count)
    log_success(properties)
    log_errors(properties)
    if processed_count != @app_users.size
      set_others_redis_key(@redis_key, "#{processed_count + @processed_user_index.to_i}_#{DateTime.now.utc}")
    else
      remove_others_redis_key(@redis_key) if @processed_user_index.present? # remove key only if it is present
    end
  end

  def handle_create(app_user, properties)
    item = @application.application_users.new(app_user[:data].except(:user_email))
    set_correlation_id_for_app_user(app_user, item)
    item.bulk_operation = true
    if item.save
      @success << { action: 'created', payload: app_user[:payload] }
      @app_user_by_user_id[item.user_id] = item
    else
      error_response = build_error_response(item.errors)
      redirect_to_update(app_user, properties, error_response) and return if duplication_error?(error_response, app_user)
      failures_hash(app_user[:payload], "Application user create failed: #{error_response}")
      errors_hash(properties, app_user[:payload], error_response)
    end
  end

  def handle_update(app_user, item, properties)
    @success << { action: 'updated', payload: app_user[:payload] } && return if skip_overwrite(item)
    set_correlation_id_for_app_user(app_user, item)
    assign_first_and_last_used(app_user, item)
    add_additional_data(app_user, item)
    item.updated_at = Time.now.utc if item.updated_at.present? && (Time.now.utc - item.updated_at) > 1.hour # to avoid redundent updation of updated_at to increase performance.
    item.staleness = false
    if item.update(app_user[:data].except(:user_id, :user_email))
      @success << { action: 'updated', payload: app_user[:payload] }
    else
      error_response = build_error_response(item.errors)
      if item.additional_data && duplication_error?(build_error_response(item.additional_data.errors), app_user)
        retry_additional_data_update(item, app_user, properties)
      else
        failures_hash(app_user[:payload], "Application user update failed: #{error_response}")
        errors_hash(properties, app_user[:payload], error_response)
      end
    end
  end

  def retry_additional_data_update(item, app_user, properties)
    Rails.logger.info("[#{properties.correlation_id}] SaaS concurrency error for #{app_user[:data][:user_email]} - retrying update for additional data, Application: #{@application.id}, error: #{build_error_response(item.additional_data.errors)}")
    add_additional_data(app_user, item)
    if item.update(app_user[:data].except(:user_id, :user_email))
      @success << { action: 'updated', payload: app_user[:payload] }
    else
      error_response = build_error_response(item.errors)
      failures_hash(app_user[:payload], "Application user update failed: #{error_response}")
      errors_hash(properties, app_user[:payload], error_response)
    end
  end

  def add_additional_data(app_user, item)
    app_user[:data][:additional_data_attributes][:id] = item.additional_data.id if app_user[:data][:additional_data_attributes].present? && item.additional_data&.reload.presence
  end

  def assign_last_discovery_date(app_user)
    app_user[:data][:last_discovery_date] = current_utc_date
  end

  def skip_overwrite(item)
    # to avoid overwriting latest update in case of retry
    @last_update_time.present? && item.updated_at.present? && item.updated_at.utc.to_datetime > @last_update_time
  end

  def set_correlation_id_for_app_user(app_user, item)
    item.correlation_id = app_user[:data][:correlation_id]
  end

  def assign_first_and_last_used(app_user, item)
    app_user[:data][:first_used] = [ app_user[:data][:first_used], item.first_used ].compact.min
    app_user[:data].delete(:last_used) unless last_used_changed?(app_user[:data][:last_used], item)
  end

  def last_used_changed?(last_used, item)
    return true if last_used.blank? || item.last_used.blank?
    Date.parse(last_used) > item.last_used.utc.to_date
  end

  def update_usage_data
    # update app_user login history to current_date
    app_users_to_update = get_valid_user_ids
    Software::UsersUsageDataBitsDiscarder.new(@application, app_users_to_update).call
  end

  def process_usage(app_user, item, properties)
    login_date_array = app_user[:data][:usage_data]
    app_user[:data][:usage_data] = item ? item.usage_data : 0
    utc_date = current_utc_date
    invalid_date_present = false
    login_date_array.each do |login_date|
      next if login_date.empty?
      unless valid_date_format?(login_date)
        invalid_date_present = true
        app_user[:valid] = false
        next
      end
      next unless valid_date_range?(login_date) # ignore the invalid range
      date_diff = (utc_date - login_date.to_date).to_i
      app_user[:data][:usage_data] = app_user[:data][:usage_data] | ( 1 << date_diff ) # Negative date_diff values will give 0 when left_shifted
    end
    if invalid_date_present
      failures_hash(app_user[:payload], 'Received Invalid date format in usage data')
      errors_hash(properties, app_user[:payload], build_error_response({ usage_data: :'invalid date format'}))
    end
    app_user
  end

  def redirect_to_update(app_user, properties, error_response)
    Rails.logger.info("[#{properties.correlation_id}] SaaS concurrency error for #{app_user[:data][:user_email]} - redirecting to update, Application: #{@application.id}, error: #{error_response}")
    item = @application.application_users.find_by(user_id: app_user[:data][:user_id])
    if item
      @app_user_by_user_id[app_user[:data][:user_id]] = item
      handle_update(app_user, item, properties)
    else
      failures_hash(app_user[:payload], "Application user update failed when redirected from create: #{error_response}")
      errors_hash(properties, app_user[:payload], error_response)
    end
  end

  def valid_date_format?(date)
    DateTime.strptime(date, Software::ApplicationUserConstants::DEFAULT_USAGE_DATE_FORMAT)
  rescue ArgumentError
    false
  end

  def current_utc_date
    Time.now.utc.iso8601.to_date
  end

  def valid_date_range?(date)
    valid_date_range.cover?(date.to_date)
  rescue ArgumentError
    false
  end

  def valid_date_range
    @date_range ||= ((current_utc_date - Software::ApplicationUserConstants::DEFAULT_USAGE_DAYS)..current_utc_date)
  end

  def log_success(properties)
    return unless @success.present?
    properties.success_count = @success.count
      @success.each do |suceeded_record|
        Rails.logger.info("[#{properties.correlation_id}] SaaS Processor: Account: #{Account.current.id}, Application: #{@application.id}, Successfully #{suceeded_record[:action]} Application user, payload: #{suceeded_record[:payload]}")
      end
  end

  def log_errors(properties)
    return unless @failures.present?
    properties.failure_count = @failures.count
      @failures.each do |failed_record|
        Rails.logger.error("[#{properties.correlation_id}] SaaS Processor: Error: Account: #{Account.current.id}, Error(s): #{failed_record[:errors]}, Application: #{@application.id}, payload: #{failed_record[:payload]}")
      end
  end

  def failures_hash(payload, errors)
    @failures << { payload: payload, errors: errors }
  end

  def errors_hash(properties, payload, error_hash)
    properties.errors_hash << { payload: payload, error_hash: error_hash }
  end

  # Error processing methods
  def error_options_mappings
    Software::ApplicationUserConstants::API_FIELD_MAPPING.invert
  end

  def set_custom_errors(item)
    ErrorHelper.rename_error_fields(Software::ApplicationUserConstants::API_FIELD_MAPPING.invert, item)
  end

  def duplication_error?(error_response, app_user) # ["<Email ID> : Email has already been taken"]
    return false unless error_response.size == 1
    error_response = error_response.first
    %W(#{I18n.t("activerecord.errors.messages.email_not_unique", emails: app_user[:data][:user_email])}).include?(error_response[:message].to_s) || %w(application_user_present freshid_v2_user_not_found application_user_additional_data_present).include?(error_response[:code].to_s)
  end
end
