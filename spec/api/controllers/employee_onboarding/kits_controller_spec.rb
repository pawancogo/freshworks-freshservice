# frozen_string_literal: true
require 'spec_helper'
Dir.glob("#{Rails.root}/spec/support/itil/bo_lego_helper.rb") do |file|
  require file
end

module EmployeeOnboarding
  RSpec.describe KitsController, type: :controller, v2_controller: true do
    include EmployeeOnboardingHelper
    include Catalog::ItemHelper
    include JsonPattern
    include Itil::BoLegoHelper
    include ::Admin::EmployeeOnboardingHelper

    def wrap_cname(params)
      { kit: params }
    end
    before do
      setup
      common_setup
    end
    def common_setup
      @account.make_current
      @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
      build_form if @account.employee_onboarding_form.nil?
      @account.onboarding_kits.delete_all
      @category = create_service_category
      @category.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
      @category.save!
      @account.onboarding_kits.destroy
      allow(AssetHelper).to receive(:cdn_url).and_return('dummy_url')
    end
    it 'kit with create with conditions' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      create_onboarding_kit_fields(@account)
      item = create_service_item(@category.id)
      field_id = @account.employee_onboarding_form.actor_form.fields.detect do |f|
        (f.name == 'cf_job_title')
      end.id
      kit_hash = {"name": Faker::Lorem.characters(number: 20), "items": [{"id": item.id.to_s, "required": true}], "conditions": {"data": [{"field": field_id, "value": %w(Developer Director), "operator": 'does_not_include'}]}, "actor_id":1}
      post(:create, params: construct_params(kit_hash)[:params])
      assert_response(200)
      kit = EmployeeOnboarding::Kit.last
      (field_id).should eql kit.field_data['conditions']['data'][0]['field']
      # match_json(kits_json(EmployeeOnboarding::Kit.find_by(id: kit.id)))
    end
    it 'kit with create with invalid operator' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      create_onboarding_kit_fields(@account)
      item = create_service_item(@category.id)
      field_name = 'cf_job_title'
      field_id = @account.employee_onboarding_form.actor_form.fields.detect do |f|
        (f.name == field_name)
      end.id
      operator = 'is'
      kit_hash = { name: Faker::Lorem.characters(number: 20), items: ([{ id: item.id.to_s, required: true }]), conditions: ({ data: ([{ field: field_id, value: (%w[Developer Director]), operator: operator }]) }), actor_id: 1 }
      post(:create, params: construct_params(kit_hash)[:params])
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'], [bad_request_error_pattern(field_name, I18n.t('js_translations.employee_onboarding.errors.unsupported_operator'), operator: operator.to_s)])
    end
    it 'kit with create without conditions' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      item = create_service_item(@category.id)
      kit_hash = { name: Faker::Lorem.characters(number: 20), items: ([{ id: item.id.to_s, required: true }]), conditions: ({ data: ([]) }), actor_id: 1 }
      post(:create, params: construct_params(kit_hash)[:params])
      kit = EmployeeOnboarding::Kit.last
      kit.field_data['conditions']['data'].should eql []
      # match_json(kits_json(EmployeeOnboarding::Kit.find_by(id: kit.id)))
      assert_response(200)
    end
    it 'kit with invalid items' do
      create_actors
      item = create_service_item(@category.id)
      @account.catalog_items.find_by(id: item).destroy
      expect { @account.catalog_items.find(item.id) }.to(raise_error(ActiveRecord::RecordNotFound))
      kit_hash = { name: Faker::Lorem.characters(number: 20), items: ([{ id: item.id.to_s, required: true }]), conditions: ({ data: ([]) }), actor_id: 1 }
      post(:create, params: construct_params(kit_hash)[:params])
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'], [bad_request_error_pattern(:invalid_items, I18n.t('js_translations.employee_onboarding.errors.item_not_present'), item_id: item.id)])
    end
    it 'kit with empty items with empty values' do
      create_actors
      kit_hash = { name: 'sample_kit', items: ([{}]), conditions: ({ data: ([]) }), actor_id: 1 }
      post(:create, params: construct_params(kit_hash)[:params])
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'], [bad_request_error_pattern(:items, I18n.t('js_translations.employee_onboarding.errors.empty_kit_items'))])
    end
    it 'should not allow to create kit with items as nil' do
      create_actors
      kit_hash = { name: 'sample_kit', items: nil, conditions: ({ data: ([]) }), actor_id: 1 }

      post(:create, params: construct_params(kit_hash)[:params])
      actual_response = parse_response(response.body)

      assert_response(400)
      match_custom_json(actual_response['errors'], [bad_request_error_pattern(:items, :invalid_field)])
    end
    it 'kit without name' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      create_onboarding_kit_fields(@account)
      item = create_service_item(@category.id)
      field_id = @account.employee_onboarding_form.actor_form.fields.detect do |f|
        (f.name == 'cf_job_title')
      end.id
      kit_hash = {"name": '', "items": [{"id": item.id.to_s, "required": true}], "conditions": {"data": [{"field": field_id, "value": %w(Developer Director), "operator": 'does_not_include'}]}, "actor_id":1}
      post(:create, params: construct_params(kit_hash)[:params])
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'], [bad_request_error_pattern(:name, :missing_field, code: :missing_field)])
    end
    it 'kit with index' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      get(:index, params: controller_params[:params])
      assert_response(200)
      expect((JSON.parse(response.body).count >= 1)).to be_truthy
      match_json(kits_index_json(@account.onboarding_kits.first(30)))
    end
    it 'kit index without actors' do
      delete_all_actors_with_forms
      get(:index, params: controller_params[:params])
      assert_response(404)
      match_json(request_error_pattern(:inaccessible_api))
    end
    it 'kit with name different data type' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      create_onboarding_kit_fields(@account)
      item = create_service_item(@category.id)
      field_id = @account.employee_onboarding_form.actor_form.fields.detect do |f|
        (f.name == 'cf_job_title')
      end.id
      kit_hash = {"name": 1234, "items": [{"id": item.id.to_s, "required": true}], "conditions": {"data": [{"field": field_id, "value": %w(Developer Director), "operator": 'does_not_include'}]}, "actor_id":1}
      post(:create, params: construct_params(kit_hash)[:params])
      assert_response(400)
      actual_response = parse_response(response.body)
      match_custom_json(actual_response['errors'], [bad_request_error_pattern(:name, :datatype_mismatch, expected_data_type: (String), prepend_msg: :input_received, given_data_type: (Integer))])
    end
    it 'kit with section field' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors(v2_fields(form_default_fields_v2_with_dynamic_sections(true)))
      item = create_service_item(@category.id)
      section_field = @account.employee_onboarding_form.actor_form.fields.select(&:has_section?).first
      sub_section_field = section_field.fields.detect do |field|
        (field.type == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown])
      end
      kit_hash = { name: Faker::Lorem.characters(number: 20), items: ([{ id: item.id.to_s, required: true }]), conditions: ({ data: ([{ field: sub_section_field.id, value: ([sub_section_field.choices_list.sample]), operator: 'includes' }]) }), actor_id: 1 }
      post(:create, params: construct_params(kit_hash)[:params])
      assert_response(200)
      actual_response = JSON.parse(response.body)
      match_json(kits_json(EmployeeOnboarding::Kit.find_by(id: actual_response['onboarding_kit']['id'])))
    end
    it 'kit with delete' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      create_onboarding_kits(@account)
      kit = EmployeeOnboarding::Kit.last
      delete(:destroy, params: construct_params(id: kit.id)[:params])
      assert_response(204)
      expect { EmployeeOnboarding::Kit.find(kit.id) }.to(raise_error(ActiveRecord::RecordNotFound))
    end
    it 'kit with show' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      create_onboarding_kits(@account)
      kit = EmployeeOnboarding::Kit.last
      get(:show, params: construct_params(id: kit.id)[:params])
      assert_response(200)
      match_json(kits_json(EmployeeOnboarding::Kit.find_by(id: kit.id)))
    end
    it 'should successfully create kit with lookup fields as conditions' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      create_onboarding_kit_fields(@account)
      create_onboarding_lookup_field
      item = create_service_item(@category.id)
      field_id_data_source_mapping = @account.reload.employee_onboarding_form.actor_form.lookup_fields.collect do |f|
        [f.id, f.data_source.to_s]
      end.compact
      data_array = []
      field_id_data_source_mapping.each do |id, data_source|
        (data_array << { field: id, value: ([get_lookup_value(data_source.to_i)]), operator: %w[does_not_include includes].sample })
      end
      kit_hash = { name: 'lookup_kits', items: ([{ id: item.id.to_s, required: true }]), conditions: ({ data: data_array }), actor_id: 1 }
      post(:create, params: construct_params(kit_hash)[:params])
      assert_response(200)
      match_json(kits_json(EmployeeOnboarding::Kit.last))
    end
    it 'should not allow to create kit when conditions is nil' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      item = create_service_item(@category.id)
      kit_hash = { name: Faker::Lorem.characters(number: 10), items: ([{ id: item.id.to_s, required: true }]), conditions: nil, actor_id: 1 }

      post(:create, params: construct_params(kit_hash)[:params])
      actual_response = JSON.parse(response.body)

      assert_response(400)
      match_custom_json(actual_response['errors'], [bad_request_error_pattern(:conditions, :invalid_field)])
    end
    it 'should successfully create kit when data hash in conditions is nil' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      item = create_service_item(@category.id)
      kit_hash = { name: Faker::Lorem.characters(number: 10), items: ([{ id: item.id.to_s, required: true }]), conditions: ({ data: nil }), actor_id: 1 }

      post(:create, params: construct_params(kit_hash)[:params])

      assert_response(200)
    end
    it 'should successfully create kit when data hash in conditions is empty' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      item = create_service_item(@category.id)
      kit_hash = {"name": Faker::Lorem.characters(number: 10), "items": [{"id": item.id.to_s, "required": true}], "conditions": {"data": []}, "actor_id":1}

      post :create, params: construct_params(kit_hash)[:params]

      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end
    it 'should successfully create kit when conditions hash is empty' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      item = create_service_item(@category.id)
      kit_hash = { name: Faker::Lorem.characters(number: 10), items: ([{ id: item.id.to_s, required: true }]), conditions: ({}), actor_id: 1 }

      post(:create, params: construct_params(kit_hash)[:params])

      assert_response(200)
    end
    it 'should successfully create kit with condition on bo lookup field' do
      delete_all_actors_with_forms
      create_v2_fields_and_actors_with_bo_lookup
      create_onboarding_kit_fields(@account)
      bo_cond_value = Faker::Number.number(digits: 3).to_i
      bo_lookup_field = @account.reload.employee_onboarding_form.actor_form.lookup_fields.detect do |field|
        field.data_source.to_s.starts_with?('bo_')
      end
      kit_hash = { name: Faker::Lorem.characters(number: 10), items: ([{ id: @account.catalog_items.last.id.to_s, required: true }]), conditions: ({ data: ([{ field: bo_lookup_field.id, value: ([bo_cond_value]), operator: 'includes' }]) }), actor_id: 1 }
      local_records_data = dummy_entity_records_data(data: ({ bo_display_id: bo_cond_value }))
      local_entity_records = LegoRecords.new({ records: ([local_records_data]) }, Lego::LegoRecord, local_records_data['entity_id'].to_i)
      bo_value_stub = [{ id: bo_cond_value, value: Faker::Lorem.characters(number: 10) }]
      allow(Lego::LegoRecord).to receive(:where).and_return(local_entity_records)
      allow_any_instance_of(Account).to receive_message_chain(:business_objects, :find_by).and_return(@account.business_objects.new)
      allow_any_instance_of(EmployeeOnboarding::Kit).to receive(:bo_value).and_return(bo_value_stub)

      post(:create, params: construct_params(kit_hash)[:params])

      assert_response(200)
      json_without_icon_url = kits_json(EmployeeOnboarding::Kit.last).tap do |json|
        json.dig(:onboarding_kit, :items).each do |item|
          item.delete('icon_url')
          item.ignore_extra_keys!
        end
      end
      match_json(json_without_icon_url)
    end

    setup :activate_authlogic

    context 'condition data' do
      before(:each) do
        setup
      end

      it 'test kit with string data type' do
        delete_all_actors_with_forms
        create_v2_fields_and_actors
        create_onboarding_kit_fields(@account)
        item = create_service_item(@category.id)
        field_id = @account.employee_onboarding_form.actor_form.fields.detect { |f| f.name == 'cf_job_title' }.id
        kit_hash = {"name": 'test', "items": [{"id": item.id.to_s, "required": true}], "conditions": {"data": [{"field": field_id, "value": ['Developer', 'Director&amp;'], "operator": 'does_not_include'}]}, "actor_id":1}
        post :create, params: construct_params(kit_hash)[:params]
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'test kit with non string data type' do
        delete_all_actors_with_forms
        create_v2_fields_and_actors
        onboarding_request
        create_onboarding_kit_fields(@account)
        item = create_service_item(@category.id)
        field_id = @account.employee_onboarding_form.actor_form.fields.detect { |f| f.name == 'cf_job_title' }.id
        kit_hash = {"name": 'test', "items": [{"id": item.id.to_s, "required": true}], "conditions": {"data": [{"field": field_id, "value": [1, 2], "operator": 'does_not_include'}]}, "actor_id":1}
        post :create, params: construct_params(kit_hash)[:params]
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'should create service item modal header' do
        delete_all_actors_with_forms
        create_v2_fields_and_actors
        new_service_item_modal_header
        new_service_item_modal_body
        new_service_item_modal_footer
        get_requester_group_options(@account)
        get_agent_group_options(@account)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end
    end
  end
end
