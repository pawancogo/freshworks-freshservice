# frozen_string_literal: true
class AsyncApiJobsController < ApiApplicationController
  include AsyncApiJobsHelper

  skip_before_action :before_load_object, :load_object, :after_load_object, :check_privilege, :verify_authenticity_token, :check_day_pass_usage_with_user_time_zone, :set_msg_id, only: [:show]

  # rubocop:disable Metrics/AbcSize
  def show
    request_id = params[:id].to_s
    job_details = job_details_from_redis(Account.current.id, request_id)
    return head(404) if job_details.blank?
    access_denied and return unless valid_user?(job_details['user_id'].to_i)
    response_status = ASYNC_API_JOB_STATUS_CODE_MAPPING[job_details['status_id'].to_i]
    if INTERMEDIATE_STATES.include? response_status
      @response_data = { status: response_status.humanize.downcase}
    else
      @response_data = JSON.parse(fetch_from_s3('response', request_id))
      @response_data['status'] = response_status.humanize.downcase
    end
    render '/response', status: 200
  end
  # rubocop:enable Metrics/AbcSize

  private

  def valid_user?(user_id)
    @current_user.id == user_id
  end
end
