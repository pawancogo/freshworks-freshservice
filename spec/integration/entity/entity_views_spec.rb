# frozen_string_literal: true

require_relative '../../integration_spec_helper'

RSpec.describe 'Entity table views (private API)', type: :request do
  include Integration::Entity::EntityApiHelpers

  describe 'GET /api/_/entity-views/headers' do
    context 'when multi_entity_ui is disabled' do
      before { @account.clear_multi_entity_ui! }

      it 'returns forbidden', testID: 'TC-61821884' do
        get '/api/_/entity-views/headers', headers: entity_headers(@agent)
        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when multi_entity_ui is enabled' do
      before { @account.enable_multi_entity_ui! }

      it 'returns headers for entity list columns', testID: 'TC-61821928' do
        get '/api/_/entity-views/headers', headers: entity_headers(@agent)
        expect(response).to have_http_status(:ok)
        expect(parsed_response).to have_key('headers')

        columns = Entity::Constants::TABLE_UI_COLUMNS
        headers = parsed_response['headers']
        expect(headers.size).to eq(columns.size)
        expect(headers.map { |h| h['name'] }).to eq(columns.map { |c| c[:name].to_s })
        expect(headers.map { |h| h['label'] }).to eq(columns.map { |c| c[:label] })
      end

      it 'returns 200 without workspace-style list context query params', testID: 'TC-61821930' do
        get '/api/_/entity-views/headers', headers: entity_headers(@agent)
        expect(response).to have_http_status(:ok)
      end
    end
  end
end
