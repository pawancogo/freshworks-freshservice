# frozen_string_literal: true

require_relative '../../../spec_helper'

module Ams
  module Channel
    RSpec.describe ServicesController, type: :controller, v2_controller: true do
      routes { Ams::Engine.routes }

      include JsonPattern
      include WorkspaceTestHelper
      include ChannelAuthHelper
      include Cmdb::CmdbTestHelper

      before(:each) do
        @account.features.service_awareness.create
      end

      describe '#index' do
        context 'with successful authentication' do

          before do
            request.headers['Authorization'] = "Token #{JWT.encode({ iss: 'ams', exp: 2.days.from_now.to_i }, ::AuthHelper.get_service_secret('ams'))}"
          end

          let(:primary_ws) { Workspace.primary_workspace }
          let(:services) { create_config_item_list(2, {workspace_id: primary_ws.display_id, ci_type_id: Cmdb::CiType.services.id}) }
          let(:expected_ids) { services.map { |asset| asset.display_id }.sort }

          it 'lists the services' do
            get :index, controller_params({ ids: expected_ids.join(','), include: 'type_fields'})
            expect(response).to have_http_status(:ok)
            index_response = JSON.parse(response.body)
            index_response['services'].each do |service|
              expect(expected_ids.include?(service['display_id'])).to be(true)
            end
          end
        end
      end
    end
  end
end
