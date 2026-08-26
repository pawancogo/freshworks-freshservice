# frozen_string_literal: true
require_relative '../../spec_helper'
require Rails.root.join('spec/support/roles_helper.rb')
require Rails.root.join('spec/support/users_helper.rb')

RSpec.describe ApiRolesController, type: :controller, v2_controller: true do
  include RolesHelper
  include UsersHelper

  before { setup }

  def wrap_cname(params)
    { api_role: params }
  end

  context 'ESM enabled accounts' do
    before_all do
      RSpec::Mocks.with_temporary_scope do
        allow_any_instance_of(User).to receive(:check_for_agent_role_validity).and_return(nil)
        @account.make_current

      end
    end

    it 'index should not list roles of admin_and_data type' do
      stub_private_api

      agent_role_name = Faker::Name.name
      create_role(role_type: Role::ROLE_TYPES[:data], name: agent_role_name, privilege_list: ['view_ci'])

      admin_role_name = Faker::Name.name
      create_role(role_type: Role::ROLE_TYPES[:admin], name: admin_role_name, privilege_list: ['manage_configuration_settings'])

      combined_role_name = Faker::Name.name
      create_role(role_type: Role::ROLE_TYPES[:admin_and_data],
        name: combined_role_name, privilege_list: %w[view_ci manage_configuration_settings])

      request_params = begin
        remove_wrap_params
        {version: 'v2', format: :json, per_page: 100}
      end

      get(:index, params: request_params)

      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response.body.should =~ Regexp.new(Regexp.escape(agent_role_name), Regexp::IGNORECASE)
      response.body.should =~ Regexp.new(Regexp.escape(admin_role_name), Regexp::IGNORECASE)
      response.body.should_not =~ Regexp.new(Regexp.escape(combined_role_name), Regexp::IGNORECASE)
    ensure
      stub_public_api
    end
  end
end
