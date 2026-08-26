# frozen_string_literal: true
require Rails.root.join('spec/spec_helper.rb')
RSpec.configure do |config|

  config.before(:all) do
    @routes = Ams::Engine.routes
  end

  config.after(:all) do
    @routes = Rails.application.routes
  end
end
