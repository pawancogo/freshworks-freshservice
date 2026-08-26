class JavascriptsController < ApplicationController
  skip_before_action :check_privilege, :verify_authenticity_token, :persist_user_agent, :set_time_zone, :check_session, :check_day_pass_usage, :check_account_state, :check_account_restriction

  def hide_announcement
    session[:announcement_hide_time] = Time.now.utc
  end
end
