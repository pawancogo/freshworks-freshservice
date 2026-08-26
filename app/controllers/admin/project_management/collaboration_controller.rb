# frozen_string_literal: true

class Admin::ProjectManagement::CollaborationController < Admin::AdminController
  include GlobalOnlyModuleValidationConcern
  before_action :check_new_gen_pm

  ERROR = {
    'already_linked' => 'integrations.service_bot.slack.already_linked',
    'access_denied' => 'integrations.service_bot.slack.oauth_incomplete',
    'unknown' => 'integrations.service_bot.slack.unknown'
  }
  ERROR.default = 'integrations.service_bot.slack.unknown'

  def index
    redirect_to setup_admin_project_management_collaboration_index_path if current_account.installed_app_data(:service_bot_slack).blank?
  end

  def setup
    flash[:error] = ERROR.key?(params[:error_code]) ? t(ERROR[params[:error_code]]) : t('integrations.slack_v2.message.no_app_found') if params[:error_code].present?
    redirect_to admin_project_management_collaboration_index_path if current_account.installed_app_data(:service_bot_slack).present?
  end

  private

  def check_new_gen_pm
    wrong_portal and return if !current_account.fr_pm_enabled?
  end
end
