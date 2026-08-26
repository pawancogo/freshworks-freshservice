require 'spec_helper'

describe Support::SearchV2::SpotlightController do
  include SolutionsHelper
  include Catalog::ItemHelper

  setup :activate_authlogic

  before_all do
    Sidekiq::Testing.inline! do
      @test_category = create_category({ name: Faker::Lorem.characters(number: 30), description: Faker::Lorem.sentence(word_count: 3), is_default: false })
      test_folder = create_folder({ name: Faker::Lorem.characters(number: 30), description: Faker::Lorem.sentence(word_count: 3), visibility: 4,
      category_id: @test_category.id })
      @test_article = create_article({ title: Faker::Lorem.words(number: 1).join, description: Faker::Lorem.sentence(word_count: 3), folder_id: test_folder.id,
      user_id: @agent.id, status: '2', art_type: '1' })
    end
    agent_priv = Role.find_by(name: 'IT Agent')
    @sd_agent = add_agent(@account, { ticket_permission: 3, role_ids: ["#{agent_priv.id}"] })
  end

  describe 'solutions search' do

    it 'does not set article_folder_group_ids if agent can view all solutions' do
      log_in(@sd_agent)
      allow(@sd_agent).to receive(:can_view_all_solutions?).and_return(true)
      get :solutions, params: { term: @test_article.title, web: true, max_matches: 5, format: 'json' }
      expect(response).to be_successful
    end
  end

  describe 'solution article search' do
    context 'when request is Native mobile' do
      context 'when mobile_v2' do
      end

      context 'when not mobile_v2' do
      end
    end
  end

  describe 'catalog items search' do
    context 'with aurora_search enabled' do
      before(:each) do
        allow_any_instance_of(Account).to receive(:aurora_search_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:support_v2_enabled?).and_return(true)
      end

      it 'should return v2 response format with catalog_items and meta when using aurora_search' do
        log_in(@sd_agent)
        category = create_service_category
        item1 = create_service_item(category.id, { name: 'test_empty1', description: 'test_description', visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published] })
        item2 = create_service_item(category.id, { name: 'test_empty2', description: 'test_description' })
        item3 = create_service_item(category.id, { name: 'test_empty3', description: 'test_description' })

        aurora_response = {
          'raw_match_count' => 3,
          'results' => [
            { 'document_id' => item1.id.to_s },
            { 'document_id' => item2.id.to_s },
            { 'document_id' => item3.id.to_s }
          ]
        }.to_json

        stub_request(:post, %r{aurora.*service_catalog/search})
          .to_return(status: 200, body: aurora_response, headers: { 'Content-Type' => 'application/json' })

        get :catalog_items, params: { term: 'test_empty', web: true, max_matches: 5, format: 'json', aurora_search: true }

        expect(response).to be_successful
        response_body = JSON.parse(response.body)
        expect(response_body['meta']['total_entries']).to eq(3)
      end

      it 'should return empty results when no items match search term' do
        log_in(@sd_agent)
        category = create_service_category
        create_service_item(category.id, { name: 'test_item1', description: 'test_description' })

        aurora_response = {
          'raw_match_count' => 0,
          'results' => []
        }.to_json

        stub_request(:post, %r{aurora.*service_catalog/search})
          .to_return(status: 200, body: aurora_response, headers: { 'Content-Type' => 'application/json' })

        get :catalog_items, params: { term: 'nonexistent_search_term', web: true, max_matches: 5, format: 'json', aurora_search: true }

        expect(response).to be_successful
        response_body = JSON.parse(response.body)
        expect(response_body['meta']['total_entries']).to eq(0)
      end
    end
  end

  describe '#construct_es_params' do
    before do
      controller.instance_variable_set(:@size, 10)
      controller.instance_variable_set(:@offset, 0)
      controller.instance_variable_set(:@es_search_term, 'hello')
    end

    it 'assigns journey request freshquery when JourneyRequest is searchable and current_user is present' do
      requester = instance_double(User, id: 123)
      allow(controller).to receive(:current_user).and_return(requester)
      allow(controller).to receive(:searchable_klasses).and_return(['JourneyRequest'])
      allow(controller).to receive(:journey_request_portal_workspace_freshquery_clause?).and_return(false)

      es_params = controller.send(:construct_es_params)

      expect(es_params[:freshquery]).to eq("~@all:'hello' AND requester_id:123 AND is_deleted:false")
    end

    it 'does not assign journey request freshquery when current_user is nil' do
      allow(controller).to receive(:current_user).and_return(nil)
      allow(controller).to receive(:searchable_klasses).and_return(['JourneyRequest'])

      expect(controller).not_to receive(:assign_journey_request_spotlight_freshquery!)
      controller.send(:construct_es_params)
    end
  end
end
