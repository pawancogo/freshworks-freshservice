# frozen_string_literal: true

require_relative '../../integration_spec_helper'

RSpec.shared_context 'search v2 entity autocomplete fixture' do
  let(:search_token) do
    "#{Faker::Verb.base.parameterize(separator: '_')}_#{Faker::Alphanumeric.alphanumeric(number: 8).downcase}"
  end
  let!(:autocomplete_fixture_entity) do
    create_test_entity(name: "#{search_token} #{Faker::Company.name}", status: :active)
  end
end

RSpec.shared_examples 'search v2 entity autocomplete success request' do |description, test_id, extra_params = {}|
  it description, testID: test_id do
    get '/search/autocomplete/entities',
        params: { q: search_token }.merge(extra_params),
        headers: entity_headers(@agent)
    expect(response).to have_http_status(:ok)
    expect(parsed_response).to have_key('results')
    expect(parsed_response['results']).to include(
      a_hash_including(
        'id' => autocomplete_fixture_entity.display_id,
        'name' => autocomplete_fixture_entity.name
      )
    )
  end
end

RSpec.describe 'Search V2 autocomplete', type: :request do
  include Integration::Entity::EntityApiHelpers
  include EntityHelpers

  describe 'GET /search/autocomplete/entities' do
    let(:autocomplete_query) { Faker::Alphanumeric.alpha(number: 3).downcase }
    let(:autocomplete_invalid_state) { "#{Faker::Internet.uuid.delete('-')}_not_status" }

    describe 'when multi_entity_ui is disabled' do
      before { @account.clear_multi_entity_ui! }

      it 'returns 403 for autocomplete', testID: 'TC-61821884' do
        get '/search/autocomplete/entities',
            params: { q: autocomplete_query },
            headers: entity_headers(@agent)
        expect(response).to have_http_status(:forbidden)
      end
    end

    describe 'with multi_entity_ui enabled' do
      before { @account.enable_multi_entity_ui! }

      it 'handles empty q', testID: 'TC-61821934' do
        get '/search/autocomplete/entities',
            params: { q: '' },
            headers: entity_headers(@agent)
        expect(response).to have_http_status(:bad_request)
      end

      it 'returns 400 when q is missing', testID: 'TC-61821936' do
        get '/search/autocomplete/entities', headers: entity_headers(@agent)
        expect(response).to have_http_status(:bad_request)
      end

      it 'returns 400 when q is whitespace-only', testID: 'TC-61821936' do
        whitespace_only_query = "#{' ' * Faker::Number.between(from: 2, to: 6)}\t#{' ' * Faker::Number.between(from: 1, to: 4)}"
        get '/search/autocomplete/entities', params: { q: whitespace_only_query }, headers: entity_headers(@agent)
        expect(response).to have_http_status(:bad_request)
      end

      it 'returns 400 when state filter is not a valid Entity status', testID: 'TC-61821937' do
        get '/search/autocomplete/entities',
            params: { q: autocomplete_query, state: autocomplete_invalid_state },
            headers: entity_headers(@agent)
        expect(response).to have_http_status(:bad_request)
      end

      context 'when a searchable entity exists' do
        include_context 'search v2 entity autocomplete fixture'

        include_examples 'search v2 entity autocomplete success request',
                         'returns matching entities in results when q matches a name',
                         'TC-61821933',
                         {}

        include_examples 'search v2 entity autocomplete success request',
                         'returns 200 when state filter is a valid Entity status',
                         'TC-61821937',
                         { state: Entity::Constants::API_ALLOWED_ENTITY_STATUSES.last }

        include_examples 'search v2 entity autocomplete success request',
                         'returns 200 when q is present and qf is omitted',
                         'TC-61821935',
                         {}

        include_examples 'search v2 entity autocomplete success request',
                         'returns 200 when q is present and qf is blank',
                         'TC-61821935',
                         { qf: '' }

        include_examples 'search v2 entity autocomplete success request',
                         'returns 200 when q is present and qf is id',
                         'TC-61821935',
                         { qf: 'id' }

        include_examples 'search v2 entity autocomplete success request',
                         'returns 200 when q is present and qf is name',
                         'TC-61821935',
                         { qf: 'name' }
      end
    end
  end
end
