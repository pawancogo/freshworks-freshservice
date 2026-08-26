# frozen_string_literal: true
require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))
module Channel
  module Internal
    RSpec.describe VendorsController, type: :controller, v2_controller: true do
      include JsonPattern
      include Channel::Internal::AuthHelper
      before do
        setup
        stub_private_api
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
      end

      describe '#vendors' do
        before(:each) do
          Account.current.features.journeys.create if !Account.current.features_included?(:journeys)
        end

        it 'returns 403 when Jounrney feature is not present' do
          Account.current.features.journeys.destroy
          get(:index, params: controller_params(ids: [Faker::Number.number(digits: 1).to_s, Faker::Number.number(digits: 1).to_s])[:params])
          assert_response(403)
        end

        it 'returns 400 without ids' do
          get(:index, params: controller_params[:params])
          response_data = JSON.parse(response.body)
          assert_response(400)
          expect('blank_vendor_ids').to(eq(response_data['code']))
        end

        it 'returns list of multiple vendors as passed in params' do
          expected_vendor_keys = %w[address id name description contact_name email mobile phone primary_contact_id custom_fields created_at updated_at]
          vendors = Account.current.itil_vendors
          first_vendor_id = vendors.first.id
          second_vendor_id = vendors.second.id
          get(:index, params: controller_params(ids: [first_vendor_id.to_s, second_vendor_id.to_s])[:params])
          expect(response).to have_http_status(:ok)
          expect(parsed_response['vendors'].size).to eq(2)
          expect(parsed_response['vendors'].first.keys).to match_array(expected_vendor_keys)
        end

        it 'returns a particualr vendor' do
          expected_vendor_keys = %w[address id name description contact_name email mobile phone primary_contact_id custom_fields created_at updated_at]
          vendor_id = Account.current.itil_vendors.first.id
          get(:show, params: controller_params(id: vendor_id)[:params])
          expect(response).to have_http_status(:ok)
          expect(parsed_response.size).to eq(1)
          expect(parsed_response['vendor'].keys).to match_array(expected_vendor_keys)
        end
      end
    end
  end
end
