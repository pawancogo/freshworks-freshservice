# frozen_string_literal: true
class AsyncApiJobs::Worker < BaseWorker
  include AsyncApiJobsHelper

  def perform(args)
    args.symbolize_keys!
    account_id = Account.current.id
    update_job_details_in_redis(account_id, args[:request_id], {'status_id': ASYNC_API_JOB_STATUSES['IN_PROGRESS']})
    status, aggregated_response = fetch_request_and_process(args)
    update_job_details_in_redis(account_id, args[:request_id], {'status_id': status})
    store_in_s3('response', args[:request_id], aggregated_response)
  rescue => e
    Rails.logger.error "Failed to perform bulk operation - request id is : #{args[:request_id]} error info :  #{e.class} #{e.message} #{e.backtrace} "
    update_job_details_in_redis(account_id, args[:request_id], {'status_id': ASYNC_API_JOB_STATUSES['FAILED']})
  end

  private

  def fetch_request_and_process(args)
    request = JSON.parse(fetch_from_s3('request', args[:request_id]))
    aggregated_response, success_count = safe_send("process_#{args[:action]}", request)
    status = case success_count
             when 0
               ASYNC_API_JOB_STATUSES['FAILED']
             when aggregated_response[@response_hash_key_name].count
               ASYNC_API_JOB_STATUSES['SUCCESS']
             else
               ASYNC_API_JOB_STATUSES['PARTIAL']
             end
    return status, aggregated_response
  end
end
