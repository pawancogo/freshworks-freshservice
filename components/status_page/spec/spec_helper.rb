# frozen_string_literal: true

require_relative '../../../spec/spec_helper'
require_relative 'helpers/status_page/request_helper'
require_relative 'helpers/status_page/configs_helper'

RSpec.configure do |config|
  config.include StatusPage::RequestHelper
  config.include StatusPage::ConfigsHelper
  config.before(:all) do
    @account.features.status_page.create
    @account.reset_feature_from_cache_variable
    @routes = StatusPage::Engine.routes
  end

  config.after(:all) do
    @account.features.status_page.destroy
    @account.reset_feature_from_cache_variable
    @routes = Rails.application.routes
  end
end
