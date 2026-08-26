module KairosWrapper
  LOW_RPM = "low_rpm".freeze
  HIGH_RPM = "high_rpm".freeze
  RECURRING = "recurring_group".freeze
  KAIROS_MIGRATION_REGIONS = %w[ap-south-1 ap-southeast-2 eu-central-1].freeze
  KAIROS_MIGRATION_NOT_APPLICABLE = 0
  KAIROS_MIGRATION_IN_PROGRESS = 1
  KAIROS_MIGRATION_COMPLETED = 2

  extend self

  # args[:partition] - field is just to separate the high concurrency jobs and low concurrency jobs so that we wont impact other jobs due to any issues
  # Example - forget user, Throttler jobs, etc will be in high_rpm partition.
  # Account deletion, Delegate deletion will be low_rpm partition.
  # If args[:partition] is not passed it will default to high_rpm partition
  def enque_job(args)
    validate_partition(args)
    if args.empty? || args[:id].nil? || args[:scheduled_time].nil? || (args.dig(:webhook_params, :to_invoke).blank? && args.dig(:sqs, :queue_url).blank?)
      Rails.logger.info("invalid_kairos_args")
      return
    end
    # Enqueue to regional kairos if migration is in-progress or completed, otherwise use global kairos
    config_hash = use_regional_config? ? regional_config(args) : global_config(args)
    job_id = get_job_id(config_hash[:job_id], args[:id], args[:global])
    group_name = get_group_name(config_hash, args)
    webhook_param = get_webhook_param(config_hash[:webhook_url], args) if config_hash[:webhook_url].present?
    payload = {'group' => group_name, 'job_id' => job_id, 'scheduled_time' => args[:scheduled_time]}
    payload['data'] = args[:job_data] || {}
    payload['webhook'] = { url: webhook_param } if webhook_param.present?
    payload['sqs'] = { url: args[:sqs][:queue_url] } if args.dig(:sqs, :queue_url).present?
    payload.merge!(args[:recurrence_data]) if args[:recurrence_data].present?
    handle_kairos_errors(config_hash, args) do
      perform_schedule(config_hash, :post, payload, args)
    end
  end

  def deque_job(args)
    validate_partition(args)
    if args.empty? || args[:id].nil? || args[:webhook_params][:to_invoke].nil?
      Rails.logger.info("invalid_kairos_args")
      return
    end
    stage = kairos_migration_stage
    case stage
    when KAIROS_MIGRATION_IN_PROGRESS
      # Migration in-progress: dequeue from both regional and global kairos to ensure cleanup
      region_config = regional_config(args, :deque)
      perform_dequeue(region_config, args)
      config = global_config(args, :deque)
      perform_dequeue(config, args)
    when KAIROS_MIGRATION_COMPLETED
      # Migration completed: dequeue only from regional kairos
      region_config = regional_config(args, :deque)
      perform_dequeue(region_config, args)
    else
      # No migration: dequeue from global kairos
      config_hash = global_config(args, :deque)
      perform_dequeue(config_hash, args)
    end
  end

  def get_job(args)
    validate_partition(args)
    unless args && args[:id] && args[:webhook_params][:to_invoke]
      Rails.logger.info("invalid_kairos_args")
      return
    end
    stage = kairos_migration_stage
    case stage
    when KAIROS_MIGRATION_IN_PROGRESS
      # Migration in-progress: try global first, fall back to regional since data can exist in either
      response = fetch_job(global_config(args), args)
      if response.nil?
        response = fetch_job(regional_config(args), args)
        raise Kairos::Errors::UnknownException.new("Job not found in both global and regional kairos - id: #{args[:id]}") if response.nil?
      end
    when KAIROS_MIGRATION_COMPLETED
      # Migration completed: fetch only from regional kairos
      response = fetch_job(regional_config(args), args)
    else
      # No migration: fetch from global kairos
      response = fetch_job(global_config(args), args)
    end
    response
  end

  private

  def validate_partition(args)
    raise "Partition argument not present in args Hash" if Rails.env.staging? && args[:partition].nil?
  end

  def get_webhook_param(webhook_url,args)
    webhook = webhook_url + "?id=#{args[:id]}&"
    digest_input = {:id=>args[:id]}
    args[:webhook_params].each do |key,value|
      digest_input[key] = value
      webhook << "#{key}=#{value}&"
    end
    digest = Fdadmin::ApiCalls.generate_kairos_md5_digest(digest_input)
    webhook << "digest=#{digest}"
    webhook
  end

  def get_group_name(config_hash, args)
    case args[:partition]
    when LOW_RPM
      config_hash[:group_low]
    when HIGH_RPM
      config_hash[:group_high]
    when RECURRING
      KairosConfig["group"]
    else
      config_hash[:group_high]
    end
  end

  def get_job_id(kairos_job_id, id, global = false)
    global ? "#{kairos_job_id}_#{PodConfig['CURRENT_POD']}_#{id}" : "#{kairos_job_id}_#{Account.current.id}_#{id}"
  end

  def fetch_job(config_hash, args)
    job_id = get_job_id(config_hash[:job_id], args[:id], args[:global])
    group_name = get_group_name(config_hash, args)
    config_hash[:url] = config_hash[:url] + "#{group_name}/#{job_id}"
    response = nil
    handle_kairos_errors(config_hash, args) do
      response = perform_schedule(config_hash, :get, args: args)
    end
    response
  end

  def perform_dequeue(config_hash, args)
    job_id = get_job_id(config_hash[:job_id], args[:id], args[:global])
    base_url = config_hash[:url]
    group_name = get_group_name(config_hash, args)
    config_hash[:url] = base_url + "#{group_name}/#{job_id}"
    handle_kairos_errors(config_hash, args) do
      perform_schedule(config_hash, :delete, args)
    end
  end

  def kairos_migration_stage
    MemoizeUntil.min(:kairos_migration_stage) do
      (KAIROS_MIGRATION_REGIONS.include?(PodConfig['CURRENT_REGION']) ?
                                    BaseRedis.get_key(Redis::RedisKeys::KAIROS_MIGRATION_STAGE)&.to_i :
                                    nil) || KAIROS_MIGRATION_NOT_APPLICABLE
    end
  end

  def use_regional_config?
    stage = kairos_migration_stage
    stage == KAIROS_MIGRATION_IN_PROGRESS || stage == KAIROS_MIGRATION_COMPLETED
  end

  def regional_config(args, type = nil)
    build_config(args, type, url_key: 'private_schedule_url', token_key: 'api_token')
  end

  def global_config(args, type = nil)
    build_config(args, type, url_key: 'schedule_url', token_key: 'token')
  end

  def build_config(args, type = nil, url_key: 'schedule_url', token_key: 'token')
    token = KairosConfig[token_key]
    config_hash = {
      group_low: KairosConfig["non_recurring_group_low"],
      group_high: KairosConfig["non_recurring_group_high"],
      url: KairosConfig[url_key],
      header: (type == :deque) ?
        { service: token } :
        { 'Content-Type': 'application/json', 'service': token, 'cache-control': 'no-cache' }
    }
    job_name = args.dig(:webhook_params, :to_invoke)
    if job_name
      config_hash[:webhook_url] = KairosConfig['jobs'][job_name]['webhook_url']
      config_hash[:job_id] = KairosConfig['jobs'][job_name]['job_id']
    else
      config_hash[:job_id] = args[:job_id]
    end
    config_hash
  end

  def handle_kairos_errors(config_hash, args, &block)
    begin
      response = yield
      log_response(config_hash, args, response)
    rescue RestClient::ResourceNotFound => error
      log_response(config_hash, args, error.response)
      nil
    rescue RestClient::ExceptionWithResponse => error
      if error.is_a?(RestClient::BadRequest)
        error_message = JSON.parse(error.response.body) rescue error.response.body
        error_class = get_error_class(error_message)
      else
        error_message = "Unknown error in Kairos response - #{error.response&.body} - #{error.class.name} - #{error.message}"
        error_class = Kairos::Errors::UnknownException.new(error_message)
      end
      NewRelic::Agent.notice_error(error_class, {account_id: Account.current&.id, message: error_message})
      log_response(config_hash, args, error_message)
      raise error_class
    end
  end

  # rubocop:disable Metrics/CyclomaticComplexity
  def get_error_class(error_message)
    case error_message
    when Kairos::Errors::INVALID_GROUP
      Kairos::Errors::InvalidGroup.new(error_message)
    when Kairos::Errors::INVALID_BODY
      Kairos::Errors::InvalidBody.new(error_message)
    when Kairos::Errors::MISSING_GROUP_FIELD
      Kairos::Errors::MissingGroupField.new(error_message)
    when Kairos::Errors::MISSING_JOB_ID_FIELD
      Kairos::Errors::MissingJobIdField.new(error_message)
    when Kairos::Errors::MISSING_DATA_FIELD
      Kairos::Errors::MissingDataField.new(error_message)
    when Kairos::Errors::MISSING_SCHEDULED_TIME
      Kairos::Errors::MissingScheduledTime.new(error_message)
    when Kairos::Errors::EMPTY_WEBHOOK_OR_SQS_URL
      Kairos::Errors::EmptyWebhookSqs.new(error_message)
    when Kairos::Errors::REQUIRED_TIMEZONE
      Kairos::Errors::RequiredTimeZone.new(error_message)
    when Kairos::Errors::INVALID_TIMEZONE
      Kairos::Errors::InvalidTimeZone.new(error_message)
    when Kairos::Errors::INVALID_PATH
      Kairos::Errors::InvalidPath.new(error_message)
    when Kairos::Errors::INVALID_WEBHOOK_URL
      Kairos::Errors::InvalidWebhookUrl.new(error_message)
    when Kairos::Errors::UNKNOWN_SERVICE
      Kairos::Errors::UnknownService.new(error_message)
    when Kairos::Errors::CONNECTION_CLOSED
      Kairos::Errors::ConnectionClosed.new(error_message)
    when Kairos::Errors::BULK_API_LIMIT_EXCEEDED
      Kairos::Errors::BulkApiLimitExceeded.new(error_message)
    when Kairos::Errors::INVALID_SQS_URL
      Kairos::Errors::InvalidSqsUrl.new(error_message)
    when Kairos::Errors::MYSQL_CONNECTIVITY_ISSUE
      Kairos::Errors::MysqlError.new(error_message)
    when Kairos::Errors::NO_ROWS_FOUND
      Kairos::Errors::EmptyRows.new(error_message)
    else
      Kairos::Errors::UnknownException.new(error_message)
    end
  end
  # rubocop:enable Metrics/CyclomaticComplexity

  def log_response(config_hash, args, response)
    account_info = args[:global] ? '' : "for account:#{Account.current.id} ; "
    Rails.logger.info("Response of Kairos #{args[:method]} method with job_id #{config_hash[:job_id]} is '#{response}' #{account_info}id: #{args[:id]} ; url: #{config_hash[:url]}")
  end

  def perform_schedule(config_hash,method, payload = nil,args)
      request_args = {method: method, url: config_hash[:url], headers: config_hash[:header], :timeout => 3}
      request_args.merge!(payload: payload.to_json) if payload
      Rails.logger.info("kairos_request_args: #{request_args}")
      response = RestClient::Request.execute(request_args)
      response
  end
end
