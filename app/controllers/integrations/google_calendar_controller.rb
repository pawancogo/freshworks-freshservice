# frozen_string_literal: true

class Integrations::GoogleCalendarController < Integrations::OauthController
  include Integrations::Marketplace::LayoutHelper

  before_action :load_installed_app, only: [:edit, :update]
  before_action :build_app_configs, only: [:update]

  APP_NAME = APP_NAMES[:google_calendar]

  def edit
    render :google_calendar_settings
  end

  def update
    super
  end

  private

  def build_app_configs
    params_hash(params["configs"]).map { |k,v| @installed_app["configs"][:inputs][k] = v.to_bool }
  end
end
