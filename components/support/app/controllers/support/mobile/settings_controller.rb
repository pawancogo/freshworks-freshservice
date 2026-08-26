class  Support::Mobile::SettingsController < ApplicationController
  include ApplicationHelper
  include Mobile::Controllers::Setting
  
  skip_before_action :check_privilege
  before_action  :require_user

# Mobile devices to fetch admin level settings
  def mobile_pre_loader
    render :json => {service_catalog_feature:  current_account.features_included?(:service_catalog), 
      currency_symbol: current_account.currency_symbol}
  end

end
