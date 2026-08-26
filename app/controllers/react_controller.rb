# frozen_string_literal: true
class ReactController < ApplicationController
  include ModernBaseUiConcern

  layout :choose_layout

  URLS = React::Constants::URL_MAPPER.keys.freeze

  before_action :set_current_workspace, if: :esm_admin_module?
  before_action :set_selected_tab
  before_action :verify_ai_agents_access, if: :ai_agents_module?

  def index
    @is_react_page = true
  end

  private

  def set_selected_tab
    @selected_tab = react_module_name
  end

  def check_privilege
    redirect_to_support
    performed? ? return : super
  end

  def redirect_to_support
    # go to support login if user session not present
    return redirect_to store_location_and_login_url unless current_user

    # return when it's agent.
    return if current_user.agent?

    redirect_to support_home_path
  end

  def react_module_name
    @module_name ||= React::Constants::URL_MAPPER[URLS.detect { |pattern| modern_ui_path.match?(pattern) }]
  end

  def choose_layout
    return REACT_FULL_PAGE_LAYOUT if react_full_page?(modern_ui_path)
    pjax_request? ? REACT_CONTENT_LAYOUT : super
  end

  def esm_admin_module?
    esm_local_module = React::Constants::WS_URL_SUPPORTED_MODULES.any? { |mod| modern_ui_path.include?(mod) }
    global_module = ::ApplicationConcern::GLOBAL_MODULES.any? { |mod| request.fullpath.include?(mod) }
    esm_local_module || global_module
  end

  def ai_agents_module?
    react_module_name == :ai_agents
  end

  def verify_ai_agents_access
    redirect_to root_path unless current_user.show_ai_agents?
  end
end
