# frozen_string_literal: true

require 'spec_helper'

describe Support::V2::Catalog::ItemsController, type: :controller do
  include Catalog::ItemHelper
  include APIAuthHelper
  include UsersHelper
  include ClientHelper
  setup :activate_authlogic

  before_all do
    @account.features.service_catalog.create
    @category = create_service_category
    @business_rules_key = %w[business_rules user items_data]
  end

  before(:each) do
    allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
  end

  describe '#business_rules' do
    describe 'transform_field_names cases' do
      context 'when esm_jnys_br_for_sr_items flag is disabled' do
        it 'does not transform field names when form_type is new_form' do
          log_in(create_dummy_customer)
          item = create_service_item(@category.id)
          rule_data = {
            'action_data': { 'action': [{ 'name': ['cf_test_field'], 'property': 'unmandate' }] },
            'condition_data': { 'any': nil }
          }
          business_rule = FactoryBot.build(:business_rule,
            rule_data: rule_data,
            flags: BusinessRules::Constants::FLAGS[:is_reversible],
            module_type: BusinessRules::Constants::MODULE_TYPE[:service_request],
            form_type: BusinessRules::Constants::FORM_TYPE[:new_form],
            item_id: item.display_id
          )
          business_rule.save(validate: false)

          get :business_rules, params: { form_type: 'new_form', item_id: item.display_id }, format: :json

          expect(response).to have_http_status(:ok)
          parsed = JSON.parse(response.body)
          expect(parsed.keys).to match_array(@business_rules_key)
          expect(parsed['business_rules'].length).to eq(2)
          expect(parsed['business_rules'].first['action_data']).to eq('action' => [{ 'name' => ['cf_test_field'], 'property' => 'unmandate' }])
        end

        it 'transforms field names when form_type is edit_form' do
          log_in(create_dummy_customer)
          item = create_service_item(@category.id)
          rule_data = {
            'action_data': { 'action': [{ 'name': ['cf_test_field'], 'property': 'unmandate' }] },
            'condition_data': { 'any': nil }
          }
          business_rule = FactoryBot.build(:business_rule,
            rule_data: rule_data,
            flags: BusinessRules::Constants::FLAGS[:is_reversible],
            module_type: BusinessRules::Constants::MODULE_TYPE[:service_request],
            form_type: BusinessRules::Constants::FORM_TYPE[:both],
            item_id: item.display_id
          )
          business_rule.save(validate: false)

          get :business_rules, params: { form_type: 'edit_form', item_id: item.display_id }, format: :json

          expect(response).to have_http_status(:ok)
          parsed = JSON.parse(response.body)
          expect(parsed.keys).to match_array(@business_rules_key)
          expect(parsed['business_rules'].length).to eq(2)
          expect(parsed['business_rules'].first['action_data']).to have_key('action')
          expect(parsed['business_rules'].first['action_data']['action'].first['property']).to eq('unmandate')
        end

        it 'Verify if business rule is not executed and rerun emplty response on edit form when only new form is selected in the business rules TC-61803014' do
          log_in(create_dummy_customer)
          item = create_service_item(@category.id)
          rule_data = {
            'action_data': { 'action': [{ 'name': ['cf_test_field'], 'property': 'unmandate' }] },
            'condition_data': { 'any': nil }
          }
          business_rule = FactoryBot.build(:business_rule,
            rule_data: rule_data,
            flags: BusinessRules::Constants::FLAGS[:is_reversible],
            module_type: BusinessRules::Constants::MODULE_TYPE[:service_request],
            form_type: BusinessRules::Constants::FORM_TYPE[:new_form],
            item_id: item.display_id
          )
          business_rule.save(validate: false)

          get :business_rules, params: { form_type: 'edit_form', item_id: item.display_id }, format: :json

          expect(response).to have_http_status(:ok)
          parsed = JSON.parse(response.body)
          expect(parsed.keys).to match_array(@business_rules_key)
          expect(parsed['business_rules']).to eq([])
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
          log_in(create_dummy_customer)
          item = create_service_item(@category.id)
          rule_data = {
            'action_data': { 'action': [{ 'name': ['cf_test_field'], 'property': 'unmandate' }] },
            'condition_data': { 'any': nil }
          }
          business_rule = FactoryBot.build(:business_rule,
            rule_data: rule_data,
            flags: BusinessRules::Constants::FLAGS[:is_reversible],
            module_type: BusinessRules::Constants::MODULE_TYPE[:service_request],
            form_type: BusinessRules::Constants::FORM_TYPE[:new_form],
            item_id: item.display_id
          )
          business_rule.save(validate: false)

          get :business_rules, params: { form_type: 'new_form', item_id: item.display_id, transform_field_names: 'true' }, format: :json

          expect(response).to have_http_status(:ok)
          parsed = JSON.parse(response.body)
          expect(parsed.keys).to match_array(@business_rules_key)
          expect(parsed['business_rules'].length).to eq(2)
          expect(parsed['business_rules'].first['action_data']).to have_key('action')
          expect(parsed['business_rules'].first['action_data']['action'].first['property']).to eq('unmandate')
        end

        it 'does not transform field names when transform_field_names param is absent' do
          log_in(create_dummy_customer)
          item = create_service_item(@category.id)
          rule_data = {
            'action_data': { 'action': [{ 'name': ['cf_test_field'], 'property': 'unmandate' }] },
            'condition_data': { 'any': nil }
          }
          business_rule = FactoryBot.build(:business_rule,
            rule_data: rule_data,
            flags: BusinessRules::Constants::FLAGS[:is_reversible],
            module_type: BusinessRules::Constants::MODULE_TYPE[:service_request],
            form_type: BusinessRules::Constants::FORM_TYPE[:new_form],
            item_id: item.display_id
          )
          business_rule.save(validate: false)

          get :business_rules, params: { form_type: 'new_form', item_id: item.display_id }, format: :json

          expect(response).to have_http_status(:ok)
          parsed = JSON.parse(response.body)
          expect(parsed.keys).to match_array(@business_rules_key)
          expect(parsed['business_rules'].length).to eq(2)
          expect(parsed['business_rules'].first['action_data']).to eq('action' => [{ 'name' => ['cf_test_field'], 'property' => 'unmandate' }])
        end

        it 'does not transform field names for edit_form when transform_field_names is not true' do
          log_in(create_dummy_customer)
          item = create_service_item(@category.id)
          rule_data = {
            'action_data': { 'action': [{ 'name': ['cf_test_field'], 'property': 'unmandate' }] },
            'condition_data': { 'any': nil }
          }
          business_rule = FactoryBot.build(:business_rule,
            rule_data: rule_data,
            flags: BusinessRules::Constants::FLAGS[:is_reversible],
            module_type: BusinessRules::Constants::MODULE_TYPE[:service_request],
            form_type: BusinessRules::Constants::FORM_TYPE[:both],
            item_id: item.display_id
          )
          business_rule.save(validate: false)

          get :business_rules, params: { form_type: 'edit_form', item_id: item.display_id }, format: :json

          expect(response).to have_http_status(:ok)
          parsed = JSON.parse(response.body)
          expect(parsed.keys).to match_array(@business_rules_key)
          expect(parsed['business_rules'].length).to eq(2)
          expect(parsed['business_rules'].first['action_data']).to eq('action' => [{ 'name' => ['cf_test_field'], 'property' => 'unmandate' }])
        end
      end
    end
  end
end
