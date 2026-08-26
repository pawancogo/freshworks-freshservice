# frozen_string_literal: true
module ModernBaseUiConcern
  extend ActiveSupport::Concern

  include ModernUiHelper

  included do
    before_action :set_selected_tab, :redirect_to_support
  end

  private

  def set_selected_tab
    @selected_tab = safe_send("#{cname}_module_name")
  end

  def cname
    @cname ||= controller_name
  end

  def store_location_and_login_url
    store_location
    login_url
  end

  def modern_ui_path
    @path ||= request.env['PATH_INFO']
  end
end
