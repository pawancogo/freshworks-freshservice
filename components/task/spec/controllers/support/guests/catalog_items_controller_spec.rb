# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Support::Guests::CatalogItemsController, type: :controller do
  include Catalog::ItemHelper

  describe '#current_user' do
    before do
      allow(controller).to receive(:set_user_from_token).and_return('mock_user')
      controller.instance_variable_set(:@current_user, 'default_user')
    end

    context 'when referer contains a token' do
      it 'calls set_user_from_token with the token' do
        request.headers['Referer'] = 'http://example.com?token=valid_token'
        expect(controller.current_user).to eq('mock_user')
        expect(controller).to have_received(:set_user_from_token).with('valid_token')
      end
    end

    context 'when referer does not contain a token' do
      it 'calls super to get the user' do
        request.headers['Referer'] = 'http://example.com'
        expect(controller.current_user).to eq('default_user')
        expect(controller).not_to have_received(:set_user_from_token)
      end
    end

    context 'when referer is nil' do
      it 'calls super to get the user' do
        request.headers['Referer'] = nil
        expect(controller.current_user).to eq('default_user')
        expect(controller).not_to have_received(:set_user_from_token)
      end
    end
  end

  describe '#business_rules' do
    routes { Task::Engine.routes }
    setup :activate_authlogic

    before(:each) do
      log_in(@agent)
      @account.features.service_catalog.create
    end

    let(:category) { create_service_category }
    let(:item) { create_service_item(category.id) }

    context 'when business rule exists for the item' do
      it 'Verify Business Rule execution on service item conditions in guest user portal TC-61803005' do
        business_rule = create_item_business_rule(item)

        get :business_rules, params: { form_type: 'new_form', item_id: item.id }, format: :json

        expect(response).to have_http_status(:ok)
        parsed = JSON.parse(response.body)
        expect(parsed.keys).to match_array(%w[business_rules user items_data])

        expect(parsed['business_rules']).to be_an(Array)
        expect(parsed['business_rules'].length).to eq(2)

        rule = parsed['business_rules'].first
        expect(rule['id']).to eq(business_rule.id)
        expect(rule['name']).to eq(business_rule.name)
        expect(rule['action_data']).to eq('action' => [{ 'name' => ['cf_test_field'], 'property' => 'unmandate' }])

        expect(parsed['items_data']['costs']).to have_key(item.id.to_s)
        expect(parsed['items_data']['delivery_times']).to have_key(item.id.to_s)
        expect(parsed['items_data']['display_ids'][item.id.to_s]).to eq(item.display_id.to_s)

        expect(parsed['user']).to be_a(Hash)
      end
    end

    context 'when esm_jnys_br_for_sr_items flag is disabled' do
      it 'transforms field names when form_type is edit_form' do
        create_item_business_rule(item)

        get :business_rules, params: { form_type: 'edit_form', item_id: item.id }, format: :json

        expect(response).to have_http_status(:ok)
        parsed = JSON.parse(response.body)
        expect(parsed['business_rules']).to be_an(Array)
        expect(parsed['business_rules'].length).to eq(2)
        expect(parsed['business_rules'].first['action_data']).to have_key('action')
        expect(parsed['business_rules'].first['action_data']['action'].first['property']).to eq('unmandate')
      end

      it 'does not transform field names when form_type is new_form' do
        create_item_business_rule(item)

        get :business_rules, params: { form_type: 'new_form', item_id: item.id }, format: :json

        expect(response).to have_http_status(:ok)
        parsed = JSON.parse(response.body)
        expect(parsed['business_rules']).to be_an(Array)
        expect(parsed['business_rules'].length).to eq(2)
        expect(parsed['business_rules'].first['action_data']).to eq('action' => [{ 'name' => ['cf_test_field'], 'property' => 'unmandate' }])
      end
    end

    context 'when esm_jnys_br_for_sr_items flag is enabled' do
      before do
        @account.enable_esm_jnys_br_for_sr_items!
      end

      after do
        @account.clear_esm_jnys_br_for_sr_items!
      end

      it 'transforms field names when transform_field_names param is true' do
        create_item_business_rule(item)

        get :business_rules, params: { form_type: 'new_form', item_id: item.id, transform_field_names: 'true' }, format: :json

        expect(response).to have_http_status(:ok)
        parsed = JSON.parse(response.body)
        expect(parsed['business_rules']).to be_an(Array)
        expect(parsed['business_rules'].length).to eq(2)
        expect(parsed['business_rules'].first['action_data']).to have_key('action')
        expect(parsed['business_rules'].first['action_data']['action'].first['property']).to eq('unmandate')
      end

      it 'does not transform field names when transform_field_names param is absent' do
        create_item_business_rule(item)

        get :business_rules, params: { form_type: 'new_form', item_id: item.id }, format: :json

        expect(response).to have_http_status(:ok)
        parsed = JSON.parse(response.body)
        expect(parsed['business_rules']).to be_an(Array)
        expect(parsed['business_rules'].length).to eq(2)
        expect(parsed['business_rules'].first['action_data']).to eq('action' => [{ 'name' => ['cf_test_field'], 'property' => 'unmandate' }])
      end
    end

    context 'when item_id does not match any catalog item' do
      it 'returns empty business rules' do
        get :business_rules, params: { form_type: 'new_form', item_id: -1 }, format: :json

        expect(response).to have_http_status(:ok)
        parsed = JSON.parse(response.body)
        expect(parsed['business_rules']).to eq([])
      end
    end

    context 'when no business rules exist for the item' do
      it 'returns empty business rules with items_data' do
        get :business_rules, params: { form_type: 'new_form', item_id: item.id }, format: :json

        expect(response).to have_http_status(:ok)
        parsed = JSON.parse(response.body)
        expect(parsed['business_rules']).to eq([])
        expect(parsed['items_data']['display_ids'][item.id.to_s]).to eq(item.display_id.to_s)
      end
    end
  end

  private

  def create_item_business_rule(item, option_params = {})
    rule_data = option_params[:rule_data] || {
      action_data: { action: [{ name: ['cf_test_field'], property: 'unmandate' }] },
      condition_data: { any: nil }
    }

    defaults = {
      name: option_params[:name] || Faker::Lorem.words(number: 5).join(' '),
      description: option_params[:description] || Faker::Lorem.paragraph,
      module_type: BusinessRules::Constants::MODULE_TYPE[:service_request],
      user_type: BusinessRules::Constants::USER_TYPE[:both],
      form_type: BusinessRules::Constants::FORM_TYPE[:both],
      state: BusinessRules::Constants::STATE[:active],
      rule_type: BusinessRules::Constants::RULE_TYPE[:client_side],
      flags: BusinessRules::Constants::FLAGS[:is_reversible],
      rule_data: rule_data,
      item_id: item.id
    }

    business_rule = @account.business_rules.build(defaults.merge(option_params.except(:name, :description, :rule_data)))
    business_rule.position = option_params[:position] || 1
    business_rule.workspace_id = option_params[:workspace_id] || Workspace.primary_workspace_display_id
    business_rule.save(validate: false)
    business_rule
  end
end
