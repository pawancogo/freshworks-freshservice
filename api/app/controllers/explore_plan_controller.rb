# frozen_string_literal: true
class ExplorePlanController < ApiApplicationController
  include ::ExplorePlan::Auth
  skip_before_action :set_current_account, :check_privilege, :ensure_proper_protocol,
                     :set_time_zone, :check_day_pass_usage_with_user_time_zone, :check_session, :set_cache_buster,
                     :set_locale, :verify_authenticity_token, :load_object, :build_object, only: [:upload_url], raise: false
  skip_after_action :set_account_data_version
  before_action :auth_check, prepend: true

  def upload_url
    @response_data = { presigned_url: ExplorePlan.presigned_url }
    render '/response', status: :ok
  end

  private

  def auth_check
    render_error_and_return(:unauthorized_error, 401) unless valid_auth
  end
end
