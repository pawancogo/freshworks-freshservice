# frozen_string_literal: true

require 'spec_helper'

module ServiceBot
  module Channel
    module A3
      RSpec.describe UserFieldsController, type: :controller, v2_controller: true do
        routes { ServiceBot::Engine.routes }
        include JsonPattern
        include ::ServiceBot::AuthHelper
        include ::ServiceBot::ServiceBotHelper

        before do
          setup
          stub_private_api
          @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
        end

        def request_params
          { version: '_', format: :json }
        end

        it 'returns contact fields excluding agent_only fields' do
          user = user_requester_scope
          set_run_as_user(user.email)
          get(:index, controller_params)
          assert_response(:ok)
          response_body = JSON.parse(response.body)
          field_names = response_body.map { |f| f['name'] }
          agent_only_fields = @account.contact_form.contact_fields.filter_map { |f| f.name if f.field_group == ContactField::FIELD_GROUPS_ENUM[:agent_only] }
          agent_only_fields.each do |name|
            expect(field_names).not_to include(name)
          end
        end
      end
    end
  end
end
