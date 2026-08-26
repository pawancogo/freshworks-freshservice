# frozen_string_literal: true
require_relative '../../../../spec_helper'
require_relative '../../shared_examples_vendor_controller_spec.rb'
module Cmdb
  RSpec.describe Channel::Device42::ApiVendorsController, type: :controller, v2_controller: true do
    routes { Cmdb::Engine.routes }
    include(Cmdb::ApiVendorsTestHelper)
    include TestCaseMethods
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

    it('create vendor') do
      name = Faker::Lorem.characters(number: 10)
      params = { name: name, description: Faker::Lorem.paragraph, address_attributes: ({ zip: '2345' }) }
      post(:create, params: request_params.merge(params))
      assert_response(201)
      match_json(vendor_pattern(Account.current.itil_vendors.find_by(name: name)))
    end

    it('create vendor with mandatory field') do
      name = Faker::Lorem.characters(number: 10)
      custom_field = { label: 'Test', type: Itil::VendorForm::FS_CUSTOM_LEGACY_FIELD_TYPES[3][2], default: false, name: 'cf_test', required: true, custom_field_choices_attributes: [] }
      @account.vendor_form.create_field(custom_field)
      params = { name: name, description: Faker::Lorem.paragraph, address_attributes: ({ zip: '12345' }) }
      post(:create, params: request_params.merge(params))
      assert_response(201)
      match_json(vendor_pattern(Account.current.itil_vendors.find_by(name: name)))
    end

    include_examples 'vendor index action'
  end
end
