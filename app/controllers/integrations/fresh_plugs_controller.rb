# frozen_string_literal: true
class Integrations::FreshPlugsController < Admin::AdminController
  include Integrations::AppsUtil
  include Marketplace::ApiHelper

  def index
    installed_extensions = installed_mkp_apps(:integrations_list)
    @installed_mkp_apps = installed_extensions[:installed_mkp_apps]
    @installed_custom_apps = installed_extensions[:installed_custom_apps]
    @custom_applications = Integrations::Application.freshplugs(current_account)
  end
end
