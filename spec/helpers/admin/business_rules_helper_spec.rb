# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Admin::BusinessRulesHelper, type: :helper do
  include Catalog::ItemHelper

  setup :activate_authlogic

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    @category = create_service_category
  end

  before(:each) do
    login_admin
    @user = @current_user = User.current
  end

  let(:item) { create_service_item(@category.id) }

  let(:service_request) { create_service_request }

  def create_sr_business_rule(option_params = {})
    Account.current.features.business_rules.create unless Account.current.business_rules_enabled?
    @business_rule = Account.current.business_rules.new
    @business_rule.name = Faker::Lorem.words(number: 10).join(' ')
    @business_rule.description = Faker::Lorem.paragraph
    @business_rule.module_type = BusinessRules::Constants::MODULE_TYPE[:service_request]
    @business_rule.user_type = BusinessRules::Constants::USER_TYPE[:both]
    @business_rule.form_type = 3
    @business_rule.rule_data = option_params[:rule_data] || {'action_data': {'action': [{'name': ['attachment_ids'], 'property': 'show'}]}, 'condition_data': {'any': [{'name': 'cost', 'value': '230', 'operator': 'is', 'field_type': 'cost', 'evaluate_on': 'service_request'}, {'name': 'last_name', 'value': 'mail', 'operator': 'is', 'field_type': 'default_last_name', 'evaluate_on': 'requester'}, {'name': 'first_name', 'value': 'sam', 'operator': 'is', 'field_type': 'default_first_name', 'evaluate_on': 'requester'}]}}
    @business_rule.state = 3
    @business_rule.flags = 1
    @business_rule.rule_type = 1
    @business_rule.position = 1
    @business_rule.item_id = option_params[:item_id]
    @business_rule.save!
  end

  it 'should list of catalog categories' do
    category_list = Admin::BusinessRulesHelper.catalog_category_list
    category_count = JSON.parse(category_list).count
    expect(Account.current.catalog_categories.count).to eq(category_count - 1)
  end

  describe '#Business rules' do
    it 'service catalog br with nested field' do
      item = create_service_item(@category.id)
      item.fields = [get_field({type: :nested_field})]
      item.save!
      create_sr_business_rule({item_id: item.id})
      init_service_request_business_rules(:new_form, :agent, item_id: item.id)
      options = service_request_business_rules_options({form_type: :new_form, user_type: :agent})
      expect(options).to be_an_instance_of(Hash)
      item.destroy
    end

    it 'service catalog br with dropdown field' do
      item = create_service_item(@category.id)
      item.fields = [get_field({type: :custom_dropdown})]
      item.save!
      create_sr_business_rule({item_id: item.id})
      init_service_request_business_rules(:new_form, :agent, item_id: item.id)
      options = service_request_business_rules_options({form_type: :new_form, user_type: :agent})
      expect(options).to be_an_instance_of(Hash)
      item.destroy
    end

    it 'service catalog br with dropdown field edit form' do
      @service_request = create_service_request({item: item.id})
      req_item = create_catalog_requested_item(@service_request.id, item.id, 1)
      create_sr_business_rule({item_id: item.id})
      init_service_request_business_rules(:edit_form, :agent, item_id: item.id, req_item_id: req_item.id)
      options = service_request_business_rules_options({form_type: :edit_form, user_type: :agent})
      expect(options).to be_an_instance_of(Hash)
    end

    it 'service catalog br with lookup field' do
      item = create_service_item_with_lookup_fields(@category.id)
      create_sr_business_rule({item_id: item.id})
      init_service_request_business_rules(:new_form, :agent, item_id: item.id)
      options = service_request_business_rules_options({form_type: :new_form, user_type: :agent})
      expect(options).to be_an_instance_of(Hash)
      item.destroy
    end

    it 'service catalog br with dynamic section field' do
      item = create_service_item_with_dynamic_section(@category.id)
      create_sr_business_rule({item_id: item.id})
      init_service_request_business_rules(:new_form, :agent, item_id: item.id)
      options = service_request_business_rules_options({form_type: :new_form, user_type: :agent})
      expect(options).to be_an_instance_of(Hash)
      item.destroy
    end

    it 'service catalog br with additional_items' do
      item = create_service_item_with_additional_items(@category.id)
      create_sr_business_rule({item_id: item.id})
      allow_any_instance_of(Account).to receive(:current_user).and_return(@agent)
      init_service_request_business_rules(:new_form, :agent, item_id: item.id)
      options = service_request_business_rules_options({form_type: :new_form, user_type: :agent})
      expect(options).to be_an_instance_of(Hash)
      item.destroy
    end

    it 'service catalog br with bundled' do
      item = create_multi_select_bundle_item(@category.id)
      create_sr_business_rule({item_id: item.id})
      init_service_request_business_rules(:new_form, :agent, item_id: item.id)
      options = service_request_business_rules_options({form_type: :new_form, user_type: :agent})
      expect(options).to be_an_instance_of(Hash)
      item.destroy
    end

    it 'service catalog br with loaner item' do
      item = create_service_item(@category.id, {item_type: 2})
      create_sr_business_rule({item_id: item.id})
      init_service_request_business_rules(:new_form, :agent, item_id: item.id)
      options = service_request_business_rules_options({form_type: :new_form, user_type: :agent})
      expect(options).to be_an_instance_of(Hash)
      item.destroy
    end

    it 'service catalog br with attachment_ids item' do
      item = create_service_item(@category.id)
      item.attachment_visibility = true
      item.save!
      create_sr_business_rule({item_id: item.id})
      init_service_request_business_rules(:new_form, :agent, item_id: item.id)
      options = service_request_business_rules_options({form_type: :new_form, user_type: :agent})
      expect(options).to be_an_instance_of(Hash)
      item.destroy
    end

    it 'service catalog br with dropdown field edit form with custom fields' do
      @service_request = create_service_request({item: item.id})
      req_item = requested_item_value(item, @service_request)
      create_sr_business_rule({item_id: item.id})
      init_service_request_business_rules(:edit_form, :agent, item_id: item.id, req_item_id: req_item.id)
      options = service_request_business_rules_options({form_type: :edit_form, user_type: :agent})
      expect(options).to be_an_instance_of(Hash)
    end

    it 'eob form br' do
      item = create_service_item(@category.id)
      create_sr_business_rule({item_id: item.id})
      init_service_request_business_rules(:new_form, :agent, item_ids: item.id, context: :employee_onboarding)
      options = service_request_business_rules_options({form_type: :edit_form, user_type: :agent})
      expect(options).to be_an_instance_of(Hash)
      item.destroy
    end
  end
end
