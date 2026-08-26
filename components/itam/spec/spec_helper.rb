# frozen_string_literal: true

require_relative '../../../spec/spec_helper'
Dir[Rails.root.join('components/itam/spec/helpers/itam/**/*.rb')].each do |file|
  require file
end

RSpec.configure do |config|
  config.before(:all) do
    @account.reset_feature_from_cache_variable
    @routes = Itam::Engine.routes
  end

  config.after(:all) do
    @account.reset_feature_from_cache_variable
    @routes = Rails.application.routes
  end
end
