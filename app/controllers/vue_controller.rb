# frozen_string_literal: true
class VueController < ApplicationController
  include ModernBaseUiConcern

  layout :choose_layout

  URLS = Vue::Constants::URL_MAPPER.keys.freeze

  before_action :deny_access, unless: -> { Account.current.itam_powered_from_device42? }
  before_action :set_current_workspace, if: :esm_admin_module?

  def index
    @is_vue_page = true
  end

  private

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

  def vue_module_name
    # Find Vue module by matching URL pattern (Regexp or String)
    # Regexp matches for custom_field urls under /itam/core/ (ref lib/vue/constants.rb)
    @module_name ||= Vue::Constants::URL_MAPPER[URLS.detect do |pattern|
      pattern.is_a?(Regexp) ? modern_ui_path.match?(pattern) : modern_ui_path.start_with?(pattern)
    end]
  end

  def choose_layout
    # support for full page layout can be added here.
    pjax_request? ? VUE_CONTENT_LAYOUT : super
  end

  def deny_access
    access_denied and return
  end

  def esm_admin_module?
    ::ApplicationConcern::GLOBAL_MODULES.any? { |mod| request.fullpath.include?(mod) }
  end
end
