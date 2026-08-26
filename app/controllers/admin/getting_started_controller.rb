# frozen_string_literal: true
class Admin::GettingStartedController < Admin::AdminController
  include Itil::RouteHelper
  include Admin::GettingStartedHelper
  helper Admin::GettingStartedHelper
  helper ApplicationHelper

  before_action :validate_completed_item, only: [:save_progress]
  before_action :load_email_application, only: [:load_ws_onboarding_modal]

  def index
    @email_configs = current_account.all_email_configs
    @email_config = current_account.primary_email_config
    @account = current_account

    render '/itil/getting_started/index', layout: false
  end

  def load_get_started_page
    # redirect to get-started page if new user is onboarded
    # otherwise redirect to user activation page / onboarding guide page
    if signup_user_activation_pending?
      redirect_to SIGNUP_USER_ACTIVATION_URL
    elsif questionnaire_pending?
      render_get_started_page(:ws_onboarding)
    else
      redirect_to Account.current.personalized_onboarding? ? Ember::PathConstants::ONBOARDING_GUIDE_PATH : Ember::PathConstants::DASHBOARD_PATH
    end
  end

  def load_user_activation_page
    if signup_user_activation_pending?
      render_get_started_page(:onboard_user_activation)
    elsif questionnaire_setup_pending?
      redirect_to GET_STARTED_URL
    else
      redirect_to Account.current.personalized_onboarding? ? Ember::PathConstants::ONBOARDING_GUIDE_PATH : Ember::PathConstants::DASHBOARD_PATH
    end
  end

  def load_ws_onboarding_modal
    render partial: "#{partial_path}/ws_onboarding"
  end

  def onboarding_template
    load_dependencies(params[:element])
  end

  def onboarding_progress
    onboarding_data = onboarding_progress_config
    onboarding_data = nil if onboarding_data.length == 0
    if(params[:request_for] == "template")
      load_onboarding_dependencies(onboarding_data)
    elsif params[:request_for].eql?("oauth_setup_email_template")
      load_dependencies('ws_setup_email')
    else
      render json: progress_data(onboarding_data)
    end
  end

  def get_started_progress
    render json: {percentage_completed: percent_completed}
  end

  def progress
    progress_score = { basic_setup: config_progress }
    progress_score.merge!({ percentage_completed: percent_completed, current_workspace_id: Workspace.current.display_id }) if show_progress_banner?
    render json: progress_score, status: :ok
  end

  def save_progress
    save_basic_setup_progress
    render json: { status: 'success' }
  end

  private

  def onboarding_key
    @onboarding_key ||= params[:completed_item].to_sym
  end

  def questionnaire_pending?
    Account.current.esm_cloud_type? ? !Account.current.account_additional_settings_from_cache.additional_settings.key?(:single_workspace_mode) : questionnaire_setup_pending?
  end

  def validate_completed_item
    render json: { completed_item: 'Invalid Option' }, status: :bad_request unless ws_setup_items.key?(onboarding_key) || onboarding_key.eql?(:personalization)
  end

  def progress_data(onboarding_data)
    { onboarding_data: onboarding_data, total: ws_setup_items.keys.length, completed: onboarding_data.length,
      completed_text: I18n.t('user_onboarding.getting_started.progress', completed: onboarding_data.length, total: ws_setup_items.length)
      }
  end

  def load_onboarding_dependencies(onboarding_data)
    if onboarding_data.nil?
      ele = ws_setup_items.keys[0]
    else
      ws_setup_items.each do |key, val|
        if(!onboarding_data.key?(key))
          ele = val[:class_name]
          break
        end
      end
    end
    load_dependencies(ele)
  end

  def load_dependencies(ele)
    ele = ele.downcase

    case ele.to_sym
   when :ws_setup_email
      ws_setup_email_dependencies
    when :ws_service_catalog, :ticket_form_manager, :automate_workflow, :publish_workspace, :create_workspace, :knowledge_base, :publish_workspace_v2, :personalization, :publish_workspace_insetup_v2, :create_workspace_insetup
      @account = current_account
    when :invite_team
      @agent = current_account.agents.new
    end
    render partial: "#{partial_path}/#{ele}"
  end

  def ws_setup_email_dependencies
    @email_config = current_account.ws_email_config
    email_onboarding_data = Config.onboarding_progress_ws_config(Workspace.current)&.dig(:ws_setup_email)
    @configured_email = (email_onboarding_data.nil? || email_onboarding_data == true) ? nil : current_account.all_email_configs.find_by(reply_email: email_onboarding_data)
  end

  def render_get_started_page(element)
    @partial_element = element
    render '/itil/getting_started/new/index', layout: false
  end

  def load_email_application
    @gmail_app = Integrations::Application.find_by(name: Integrations::Constants::APP_NAMES[:gmail])
    @outlook_app = Integrations::Application.find_by(name: Integrations::Constants::APP_NAMES[:outlook])
  end

  def collect_workspace_id
    workspace = WorkspaceStrategies::Helpers::Workspace.fetch('default_admin_workspace')
    workspace.nil? ? super : workspace
  end
end
