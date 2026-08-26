# frozen_string_literal: true

require_relative '../../../spec_helper'

module Ams
  module Channel
    RSpec.describe ConfigsController, type: :controller, v2_controller: true do
      routes { Ams::Engine.routes }
      include WorkspaceTestHelper

      let(:workspace) { create_workspace({ state: Workspace::WORKSPACE_STATE[:active], primary: false, template_type: Workspace::TEMPLATE_TYPE[:it] }) }
      let(:workspace_current) { workspace.make_current }

      before do
        request.headers['Authorization'] = "Token #{JWT.encode({ iss: 'ams', exp: 2.days.from_now.to_i }, ::AuthHelper.get_service_secret('ams'))}"
        request.headers['Content-Type'] = 'application/json'
      end

      describe '#configs' do
        context 'when the workspace template type is IT' do
          it 'returns 200' do
            valid_params = construct_workspace_params(workspace_id: workspace_current.display_id)
            post(:create, construct_params(valid_params))
            expect(response).to have_http_status(:ok)
          end
        end
      end

      private

      def construct_workspace_params(workspace_id:)
        {
          workspace_id: workspace_id,
          ams_account_id: rand(1..10),
          secret: Faker::Lorem.characters(number: 32),
          url: Faker::Lorem.characters(number: 32)
        }
      end
    end
  end
end
