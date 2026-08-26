# frozen_string_literal: true
require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))
module Channel
  module Internal
    RSpec.describe LocationsController, type: :controller, v2_controller: true do
      routes { Cmdb::Engine.routes }
      include JsonPattern
      include Channel::Internal::AuthHelper
      before do
        setup
        stub_private_api
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
      end

      describe '#locations' do
        let(:expected_location_keys) { %w[address ancestry contact_name created_at email id name parent_location_id phone primary_contact_id updated_at workspace_id] }

        it 'returns locations when journeys feature is not present' do
          Account.current.features.journeys.destroy if Account.current.features_included?(:journeys)
          locations = Account.current.cmdb_locations
          get(:index, params: controller_params(ids: [locations.first.id.to_s, locations.second.id.to_s])[:params])
          assert_response(200)
          expect(parsed_response['locations'].size).to eq(2)
        end

        it 'should not return 400 without ids' do
          get(:index, params: controller_params[:params])
          assert_response(200)
          expect(parsed_response['locations'].size).to eq(Account.current.cmdb_locations.size)
          expect(parsed_response['locations'].first.keys).to match_array(expected_location_keys)
        end

        it 'returns list of multiple locations as passed in params' do
          locations = Account.current.cmdb_locations
          first_location_id = locations.first.id
          second_location_id = locations.second.id
          get(:index, params: controller_params(ids: [first_location_id.to_s, second_location_id.to_s])[:params])
          expect(response).to have_http_status(:ok)
          expect(parsed_response['locations'].size).to eq(2)
          expect(parsed_response['locations'].first.keys).to match_array(expected_location_keys)
        end

        it 'returns a particualr location' do
          location_id = Account.current.cmdb_locations.first.id
          get(:show, params: construct_params(id: location_id)[:params])
          expect(response).to have_http_status(:ok)
          expect(parsed_response.size).to eq(1)
          expect(parsed_response['location'].keys).to match_array(expected_location_keys - %w(ancestry)) # ancestry key will not be displayed in show api
        end
      end
    end
  end
end
