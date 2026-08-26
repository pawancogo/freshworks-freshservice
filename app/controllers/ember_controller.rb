# frozen_string_literal: true
class EmberController < ApplicationController
  include EmberValidation
  include ModernBaseUiConcern

  layout :choose_layout

  URLS = Ember::Constants::URL_MAPPER.keys.freeze

  private_constant :URLS

  before_action :redirect_to_advanced_itam, if: -> { current_account.itam_powered_from_device42? }
  before_action :set_current_workspace, if: :ws_url_supported_module?
  verify_workspace_access! mod: :admin, if: -> { params['rest']&.include?('surveys') }
  before_action :access_module?, if: :local_module?
  before_action :validate_route, only: [:index]
  before_action :access_forbidden, if: -> { can_access_msp_workspace? }
  before_action :render_404, unless: -> { can_access_im_sb? }

  def index
    @is_ember_page = true
  end

  private

  def redirect_to_advanced_itam
    itam_module = ItamPathHelper::FS_ITAM_URL_MAP.find { |_key, base| request.path == base || request.path.start_with?("#{base}/") }&.first
    return if itam_module.blank?

    redirect_config = ItamPathHelper::D42_ITAM_URL_MAP[itam_module]
    access_forbidden and return unless current_account.public_send(redirect_config[:feature_to_redirect])

    redirect_to(redirect_config[:url], allow_other_host: false)
  end

  def check_privilege
    redirect_to_support
    return if performed?
    super unless current_user&.requester_with_pm_access?
  end

  def redirect_to_support
    # go to support login if user session not present
    return redirect_to store_location_and_login_url unless current_user

    # return if user is agent or have pm access
    return if current_user.agent? || (current_user.requester_with_pm_access? && Ember::Constants::ALLOWED_REQUERSTER_PM_URLS.any? { |url| request.path.start_with?(url) })

    # Only customer usecase comes here
    support_redirect_path = if ember_module_name.eql?(:solutions)
      support_solutions_link
    elsif Ember::Constants::EMBER_SUPPORTED_MODULES.include?(ember_module_name&.to_s)
      support_tc_link
    else
      support_home_path
    end
    redirect_to support_redirect_path
  end

  def ember_module_name
    @module_name ||= Ember::Constants::URL_MAPPER[URLS.detect { |url| modern_ui_path.include?(url) }]
  end

  def support_solutions_link
    id = modern_ui_path.split("/").last
    if modern_ui_path.include?("articles") && id.integer?
      support_solutions_article_path(id)
    elsif modern_ui_path.include?("folders")
      support_solutions_folder_path(id)
    elsif modern_ui_path.include?("categories")
      support_solution_path(id)
    else
      support_solutions_path
    end
  end

  def support_tc_link
    id = modern_ui_path.split('/').last
    id.integer? ? send("support_#{ember_module_name.to_s.singularize}_path", id) : send("support_#{ember_module_name}_path")
  end

  def choose_layout
    return EMBER_FULL_PAGE_LAYOUT if ember_full_page?(modern_ui_path)
    pjax_request? ? EMBER_CONTENT_LAYOUT : super
  end

  def validate_route
    redirect_to Ember::PathConstants::DASHBOARD_PATH if !valid_ws_setup_page?
  end

  def valid_ws_setup_page?
    return true if params[:rest] != 'signup/ws-setup'
    current_account.esm_cloud_type? && !current_account.account_additional_settings_from_cache.additional_settings.key?(:single_workspace_mode)
  end

  def can_access_msp_workspace?
    modern_ui_path.include?('workspaces') && (Account.current.msp_enabled? || Account.current.multi_account_msp_enabled?)
  end

  def access_forbidden
    flash[:notice] = t('flash.general.access_denied') and return redirect_to safe_send(Helpdesk::ACCESS_DENIED_ROUTE)
  end

  def can_access_im_sb?
    return true unless modern_ui_path.include?('sandbox')
    Account.current.can_show_im?
  end

  def access_module?
    access_forbidden unless params[:workspace_id] != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s
  end

  def ws_url_supported_module?
    local_module_found = WorkspaceStrategies::Helpers::Ember.fetch(:ws_url_supported_modules).any? { |mod| modern_ui_path.include?(mod) }
    local_module_found || ::ApplicationConcern::GLOBAL_MODULES.any? { |mod| request.fullpath.include?(mod) }
  end

  def local_module?
    Account.current.old_sandbox? ? Ember::Constants::ESM_LOCAL_MODULES_WITH_BO.include?(modern_ui_path.split("/").last) : Ember::Constants::ESM_LOCAL_MODULES.include?(modern_ui_path.split("/").last)
  end
end
