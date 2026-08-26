# frozen_string_literal: true

require 'spec_helper'

describe FdIntegrationController do
  include Catalog::ItemHelper
  include GroupHelper

  setup :activate_authlogic

  before do
    @account.reload
    @account.make_current
    login_admin
    allow(Account).to receive(:current).and_return(@account)
  end

  context '#location_hierarchy' do
    it 'should return location hierarchy with auth' do
      location1 = @account.cmdb_locations.create(name: 'test_loc1')
      @account.cmdb_locations.create(name: 'test_loc2', parent: location1)
      allow_any_instance_of(FdIntegrationController).to receive(:verify_auth).and_return(true)
      get :location_hierarchy, params: {Authorization: 'valid_token'}
      expect(response).to be_successful
      locations = JSON.parse(response.body)
      test_location = locations.find { |loc| loc['metadata']['name'] == 'test_loc1' }
      expect(test_location).to be_present
      expect(test_location['metadata']['name']).to eq('test_loc1')
      expect(test_location['children'].first['metadata']['name']).to eq('test_loc2')
    end

    it 'should throw 401 on location_hierarchy without auth' do
      get :location_hierarchy
      expect(response.status).to eq(401)
    end

    it 'should throw 401 on location_hierarchy with invalid auth' do
      get :location_hierarchy, params: {Authorization: 'invalid'}
      allow_any_instance_of(FdIntegrationController).to receive(:verify_auth).and_return(false)
      expect(JSON.parse(response.body)['payload']['access_denied']).to eq(true)
    end
  end

  context '#business_rules_user_details' do
    let(:user) { User.create!(email: Faker::Internet.email, first_name: Faker::Name.name, account_id: @account.id) }

    before do
      allow(controller).to receive(:check_privilege).and_return(true)
    end

    it 'returns user details for valid user' do
      get :business_rules_user_details, params: { user_email: user.email }
      expect(response).to be_successful
      parsed = JSON.parse(response.body)
      expect(parsed['user']['email']).to eq(user.email)
      expect(parsed['user']['first_name']).to eq(user.first_name)
    end

    it 'returns empty hash for nil user' do
      @account.users.where(email: 'notfound@example.com').destroy_all
      get :business_rules_user_details, params: { user_email: 'notfound@example.com' }
      expect(response).to be_successful
      expect(JSON.parse(response.body)).to eq({})
    end
  end

  context '#lookup_choices' do
    let(:category) { create_service_category(nil, account_id: @account.id) }
    let(:catalog_item) { create_service_item_with_lookup_fields(category.id) }
    let(:mock_search_results) do
      {
        results: [
          { id: 1, name: 'Search Result 1' },
          { id: 2, name: 'Search Result 2' }
        ]
      }
    end
    let(:params) do
      {
        module: 'service_catalog',
        item_id: catalog_item.id,
        field_name: catalog_item.all_lookup_fields.first.name,
        q: 'search'
      }
    end

    before do
      allow(controller).to receive(:lookup_datasource).and_return(mock_search_results)
    end

    it 'returns search results for service_catalog module' do
      get :lookup_choices, params: params
      expect(response).to be_successful
      parsed = JSON.parse(response.body)
      expect(parsed.keys).to include('results')
      expect(parsed['results']).not_to be_empty
      expect(parsed['results'].size).to eq(2)
      expect(parsed['results'].first['name']).to eq('Search Result 1')
    end

    it 'returns empty hash for other modules' do
      allow(controller).to receive(:lookup_datasource).and_return({})
      get :lookup_choices, params: {module: 'other', q: 'search'}
      expect(response).to be_successful
      expect(JSON.parse(response.body)).to eq({})
    end

    context '#catalog_item_scoper' do
      before do
        @agent = create_agent_object(@account)
        @agent.save!
        @agent_group = create_group_with_agents(@account, agent_list: ([@agent.id]))
        @agent2 = create_agent_object(@account)
        @agent2.save!
        @agent2_group = create_group_with_agents(@account, agent_list: ([@agent2.id]))
      end

      it 'returns user-visible active catalog items when user is present' do
        active_category = create_service_category(nil, account_id: @account.id)
        current_user_active_item = create_service_item( active_category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published], agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], agent_group_visibilities: { group_id: @agent_group.id } )
        current_user_inactive_item = create_service_item( active_category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft], agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], agent_group_visibilities: { group_id: @agent_group.id } )
        current_user_inactive_item.deleted = true
        current_user_inactive_item.save!
        agent2_active_item = create_service_item( active_category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published], agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], agent_group_visibilities: { group_id: @agent2_group.id } )
        user_scoped_result = controller.send(:catalog_item_user_scoper, @agent)
        expect(user_scoped_result).to include(current_user_active_item)
        expect(user_scoped_result).not_to include(current_user_inactive_item)
        expect(user_scoped_result).not_to include(agent2_active_item)
      end

      it 'returns only active catalog_items when user is nil' do
        active_category = create_service_category(nil, account_id: @account.id)
        current_user_active_item = create_service_item( active_category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published], agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], agent_group_visibilities: { group_id: @agent_group.id } )
        current_user_inactive_item = create_service_item( active_category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft], agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], agent_group_visibilities: { group_id: @agent_group.id } )
        current_user_inactive_item.deleted = true
        current_user_inactive_item.save!
        agent2_active_item = create_service_item( active_category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published], agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], agent_group_visibilities: { group_id: @agent2_group.id } )
        nil_scoped_result = controller.send(:catalog_item_user_scoper, nil)
        expect(nil_scoped_result).to include(current_user_active_item)
        expect(nil_scoped_result).to include(agent2_active_item)
        expect(nil_scoped_result).not_to include(current_user_inactive_item)
      end
    end
  end
end
