# frozen_string_literal: true

require_relative '../../integration_spec_helper'

RSpec.describe 'Entity fields (private API)', type: :request do
  include Integration::Entity::EntityApiHelpers

  describe 'GET /api/_/entity-fields' do
    context 'when multi_entity_ui is disabled' do
      before { @account.clear_multi_entity_ui! }

      it 'returns forbidden', testID: 'TC-61821884' do
        get '/api/_/entity-fields', headers: entity_headers(@agent)
        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when multi_entity_ui is enabled' do
      before do
        @account.enable_multi_entity_ui!
        prepare_entity_fields_integration_account!
      end

      it 'returns entity_form_fields root', testID: 'TC-61821927' do
        get '/api/_/entity-fields', headers: entity_headers(@agent)
        expect(response).to have_http_status(:ok)
        expect(parsed_response).to have_key('entity_form_fields')
      end

      it 'uses hyphenated entity-fields path', testID: 'TC-61821931' do
        get '/api/_/entity-fields', headers: entity_headers(@agent)
        expect(response).to have_http_status(:ok)
        expect(parsed_response['entity_form_fields']).to be_a(Array)
      end

      it 'returns entity-fields payload for seeded accounts', testID: 'TC-61821940' do
        get '/api/_/entity-fields', headers: entity_headers(@agent)
        expect(response).to have_http_status(:ok)
        fields = parsed_response['entity_form_fields']
        expect(fields).to be_a(Array)
        expected_names = FormService::EntityFields.get_default_fields.map { |f| f[:name] }
        expect(fields.map { |f| f['name'] }).to eq(expected_names)
      end
    end
  end
end
