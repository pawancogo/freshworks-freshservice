# frozen_string_literal: true
class FrProjectsController < ApplicationController
  include FreshreleaseConfig
  include RequesterPmHelper
  include Freshrelease::SlackHelper
  include ApplicationHelper # TODO [CLEANUP_CLASSIC_UI]: added only for classic_ui_enabled? - check and remove during cleanup

  before_action :check_account_state, only: [:index, :new]

  def index
    @selected_tab = :fr_projects_analytics
    response = make_api(:reports_session, freshrelease_domain, {}, {user_email: User.current.email})
    if response[:status] == 200
      @projects_reports_url = response[:body]['url']
      theme_params = "&mode=#{classic_ui_enabled? ? 'classic' : 'dew'}&theme=#{current_user.theme_preference}"
      @projects_reports_url << "#{theme_params}" if theme_params.present?
      extension = request.path.split('project_management/analytics/')[1]
      @projects_reports_url << "&route=#{CGI.escape(extension)}" if extension.present?
    else
      flash[:error] = I18n.t('common.something_went_wrong')
    end
  end

  def new
    init_slack_channel_list
  end
end
