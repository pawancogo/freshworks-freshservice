# frozen_string_literal: true
module AsyncApiJobsHelper
  ASYNC_API_JOB_STATUSES = {
    'QUEUED' => 1001,
    'IN_PROGRESS' => 1002,
    'SUCCESS' => 2000,
    'PARTIAL' => 2001,
    'FAILED' => 4000
  }.freeze
  ASYNC_API_JOB_STATUS_CODE_MAPPING = ASYNC_API_JOB_STATUSES.invert
  INTERMEDIATE_STATES = %w(QUEUED IN_PROGRESS).freeze
  INTERNAL_API_JWT_SERVICE_TYPE = 'async_api_secret'

  def make_internal_api(path, request_params, current_user_id, method = :post)
    account = Account.current
    request = ActionDispatch::Integration::Session.new(Rails.application)
    request.https!(!(Rails.env.development? || Rails.env.test?))
    request.host = Account.current.full_domain
    jwt_token = JWT.encode({ iss: INTERNAL_API_JWT_SERVICE_TYPE, exp: Time.now.to_i + 20.minutes}, AuthHelper.get_service_secret(INTERNAL_API_JWT_SERVICE_TYPE), 'HS256')
    headers = {
      'Content-Type' => 'application/json',
      'Accept' => 'application/json',
      'Authorization' => "Token #{jwt_token}",
    }
    headers['run-as-user'] = current_user_id if current_user_id
    response_code = request.public_send(method, path, params: request_params.to_json, headers: headers)
    account.make_current
    response = JSON.parse(request.response.body)
    [response_code, response]
  end

  def s3_path(type, request_id)
    "async_api/#{Rails.env}/#{Account.current.id}/#{request_id}/#{type}"
  end

  def store_in_s3(type, request_id, params)
    CloudAdapter::Storage.store(s3_path(type, request_id), params.to_json, S3_CONFIG[:async_api_bucket], { content_type: 'application/json' })
  end

  def fetch_from_s3(type, request_id)
    CloudAdapter::Storage.read(s3_path(type, request_id), S3_CONFIG[:async_api_bucket])
  end

  def update_job_details_in_redis(account_id, request_id, job_details)
    BaseRedis.save_full_hash_in_key(redis_key(account_id, request_id), job_details)
    BaseRedis.set_expiry(redis_key(account_id, request_id), 3600)
  end

  def job_details_from_redis(account_id, request_id)
    BaseRedis.get_full_hash(redis_key(account_id, request_id))
  end

  def redis_key(account_id, request_id)
    Itil::RedisKeys::ASYNC_JOB_STATUS_V2 % { account_id: account_id, request_id: request_id }
  end
end
