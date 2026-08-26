# frozen_string_literal: true
require_relative '../../../../spec_helper'
require_relative '../../shared_examples_products_controller_spec.rb'

module Cmdb
  RSpec.describe Channel::Device42::ApiProductsController, type: :controller, v2_controller: true do
    routes { Cmdb::Engine.routes }
    include(Cmdb::ApiProductsTestHelper)
    include(JsonPattern)
    before do
      setup
      common_setup
    end
    @@before_all_run = false
    def common_setup
      return if @@before_all_run
      Account.current.itil_products.delete_all
      Account.current.itil_vendors.delete_all
      Account.current.purchase_orders.delete_all
      5.times { create_itil_product }
      @@before_all_run = true
    end

    before_all do
      secret = Psych.load_file(
        Rails.root.join('config/service_configs.yml')
      )[Rails.env]['service_configs']['device_42']
      body = {
        "iss": 'device_42',
        "iat": (Time.now.utc.to_f * 1000).to_i,
        "exp": ((Time.now.utc + 7.days).to_f * 1000).to_i,
        "aud": 'Freshservice'
      }
      @token = JWT.encode(body, secret)
    end

    include_examples 'product index action'
    include_examples 'product create action'
    include_examples 'product update action'
  end
end
