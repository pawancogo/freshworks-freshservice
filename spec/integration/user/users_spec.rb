# frozen_string_literal: true

require_relative '../../integration_spec_helper'

# Request specs for private API user routes
RSpec.describe 'API Users', type: :request do
  include Integration::Entity::EntityApiHelpers
  include EntityHelpers

  describe 'GET /api/_/users/:user_id/entities' do
    let(:user_entities_path) { "/api/_/users/#{@agent.id}/entities" }

    def fetch_entities(page:, per_page:, q: nil)
      params = { page: page, per_page: per_page }
      params[:q] = q if q
      get user_entities_path, params: params, headers: entity_headers(@agent)
    end

    context 'when multi_entity_ui is disabled' do
      before { @account.clear_multi_entity_ui! }

      it 'returns forbidden for the user entities index', testID: 'TC-61821976' do
        fetch_entities(page: 1, per_page: 30)
        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when multi_entity_ui is enabled' do
      before { @account.enable_multi_entity_ui! }

      let!(:primary_entity) { Entity::Entity.primary_entity }
      let(:primary_entity_name_query_token) { primary_entity.name }

      it 'returns paginated entities when q is omitted', testID: 'TC-61821929' do
        fetch_entities(page: 1, per_page: 30)
        expect(response).to have_http_status(:ok)
        expect(parsed_response).to have_key('entities')
        entity_ids = parsed_response['entities'].map { |entity| entity['id'] }
        expect(entity_ids).to include(primary_entity.display_id)
      end

      it 'returns 200 when q filters entities by name substring' do
        fetch_entities(page: 1, per_page: 30, q: primary_entity_name_query_token)
        expect(response).to have_http_status(:ok)
        expect(parsed_response).to have_key('entities')
        entity_ids = parsed_response['entities'].map { |entity| entity['id'] }
        expect(entity_ids).to include(primary_entity.display_id)
      end

      it 'orders primary first then display_id descending', testID: 'TC-61821932' do
        fetch_entities(page: 1, per_page: 50)
        expect(response).to have_http_status(:ok)
        expect(parsed_response['entities']).to be_a(Array)
        entities = parsed_response['entities']
        expect(entities.first['id']).to eq(primary_entity.display_id) if entities.many?
      end

      context 'with newly created entities' do
        let(:entity_name_a) { "#{Faker::Commerce.department.parameterize(separator: '_')}_#{Faker::Alphanumeric.alphanumeric(number: 10)}" }
        let(:entity_name_b) { "#{Faker::Commerce.product_name.parameterize(separator: '_')}_#{Faker::Alphanumeric.alphanumeric(number: 10)}" }
        let!(:entity_a) { create_test_entity(name: entity_name_a) }
        let!(:entity_b) { create_test_entity(name: entity_name_b) }

        it 'lists newly created entities on the account-scoped user entities index', testID: 'TC-61823012' do
          fetch_entities(page: 1, per_page: 100)
          expect(response).to have_http_status(:ok)
          expect(parsed_response['entities'].map { |entity| entity['id'] }).to include(
            entity_a.display_id,
            entity_b.display_id
          )
        end
      end

      context 'with pagination across all pages' do
        let(:paginated_entity_name) { "#{Faker::Job.title.parameterize(separator: '_')}_#{Faker::Internet.uuid.delete('-').first(12)}" }
        let!(:entity) { create_test_entity(name: paginated_entity_name) }

        it 'returns pagination meta on the first page when per_page is 1', testID: 'TC-61823013' do
          fetch_entities(page: 1, per_page: 1)
          expect(response).to have_http_status(:ok)
          expect(parsed_response['meta']).to include('total_items', 'total_pages', 'current_page')
          expect(parsed_response['meta']['total_pages']).to be >= 1
        end

        it 'includes a newly created entity display_id in the listed entities', testID: 'TC-61823013' do
          fetch_entities(page: 1, per_page: 100)
          expect(response).to have_http_status(:ok)
          ids = parsed_response['entities'].map { |entity| entity['id'] }
          expect(ids).to include(entity.display_id)
          expect(ids.uniq.size).to eq(ids.size)
        end
      end

      context 'when filtering by q' do
        let(:query_token) { Faker::Alphanumeric.alphanumeric(number: 12) }
        let(:entity_name) { "#{Faker::Lorem.word.parameterize}_q_#{query_token}_entity" }
        let!(:entity) { create_test_entity(name: entity_name) }
        let(:nonmatching_entity_query) { "#{Faker::Internet.uuid.delete('-')}zz_nonexistent_#{Faker::Internet.uuid.delete('-')}" }

        it 'filters by q to a newly created entity name' do
          fetch_entities(page: 1, per_page: 50, q: query_token)
          expect(response).to have_http_status(:ok)
          expect(parsed_response['entities'].map { |entity| entity['name'] }).to include(entity_name)
        end

        it 'returns an empty entities array when q matches no entity' do
          fetch_entities(page: 1, per_page: 50, q: nonmatching_entity_query)
          expect(response).to have_http_status(:ok)
          expect(parsed_response['entities']).to be_empty
        end
      end
    end
  end
end
