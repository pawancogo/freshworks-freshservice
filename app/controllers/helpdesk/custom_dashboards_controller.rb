class Helpdesk::CustomDashboardsController < ApplicationController
  include PathHelper

  skip_before_action :check_account_state
  before_action :check_account_state, :only => [:show,:announcement]
  before_action :redirect_to_ember_dashboard, only: :show
  before_action :redirect_to_ember_announcement, only: :announcement
  before_action :set_selected_tab
  before_action :show_password_expiry_warning, :only => [:show]
  # TODO: change name to singular
  def show
    if session[:onboard_user].present?
      @onboard_user = session.delete :onboard_user
    end
  	render template: "/helpdesk/custom_dashboards/agent_dashboard"
  end

  def announcement
    @announcement_id = params[:id]
    render template: "/helpdesk/custom_dashboards/agent_dashboard"
  end

  private

  def set_selected_tab
    @selected_tab = :dashboard
  end

  def redirect_to_ember_dashboard
    redirect_to(ember_dashboard_path)
  end

  def redirect_to_ember_announcement
    redirect_to "#{Ember::PathConstants::ANNOUNCEMENT_PATH}/#{params[:id]}"
  end
end

