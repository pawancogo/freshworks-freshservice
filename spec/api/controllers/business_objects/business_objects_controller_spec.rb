# frozen_string_literal: true
require 'spec_helper'
Dir.glob("#{Rails.root}/api/app/controllers/itil/api_changes_controller.rb") do |file|
  require file
end
Dir.glob("#{Rails.root}/spec/support/itil/bo_lego_helper.rb") do |file|
  require file
end
module Itil
  RSpec.describe BusinessObjectsController, type: :controller, v2_controller: true do
    include Itil::BusinessObject::Helpers
    include ::Itil::BusinessObject::BoConstants
    include ::Itil::BusinessObject::LegoUtil
    include ::Itil::BoLegoHelper
    include ::Catalog::ItemHelper
    include ContactFieldsHelper
    include WorkspaceHelper
    include ::Ticket::TicketFieldsTestHelper
    include ::ItilFieldsHelper
    include ::Catalog::ItemHelper
    include ::ContactFieldsHelper
    include ItamSpecHelper

    before do
      setup
      stub_private_api
      Account.current.features.business_object.create
    end

    after do
      stub_public_api
    end

    def wrap_cname(params = {})
      { business_object: params }
    end

    def create_business_object(**overrides)
      Account.current.business_objects.new.tap do |business_object|
        business_object.lego_entity_id = (overrides[:lego_entity_id] or Faker::Number.number(digits: 6))
        business_object.title = (overrides[:title] or Faker::Lorem.characters(number: 10))
        business_object.id_field = true
        business_object.last_updated_user_id = Account.current.users.first.id
        business_object.workspace_id = overrides[:workspace_id] if overrides[:workspace_id]
        business_object.save
      end
    end
    def create_entity_with_autocomplete_and_section
      entity_field_data = [{ name: "look_group", type: "AUTO_COMPLETE", field_options: ({ field_type: "1", source_id: "5" }) }, { name: "tkt_drop", type: "AUTO_COMPLETE", field_options: ({ field_id: "7", source_id: "0", field_type: "2" }) }, { name: "tkt_custom_dd", type: "AUTO_COMPLETE", field_options: ({ field_id: "{}", source_id: "0", field_type: "2" }) }, { name: "change_custom_dd", type: "AUTO_COMPLETE", field_options: ({ field_id: "{}", source_id: "2", field_type: "2" }) }, { name: "look_catalog", type: "AUTO_COMPLETE", field_options: ({ field_type: "1", source_id: "4" }) }, { name: "look_catalog1", type: "AUTO_COMPLETE", field_options: ({ field_type: "1", source_id: "4" }) }, { name: "test_object_priority_field", type: "AUTO_COMPLETE", field_options: ({ field_id: "8", source_id: "0", field_type: "2" }) }, { name: "test_object_group_field", type: "AUTO_COMPLETE", field_options: ({ field_id: "9", source_id: "0", field_type: "1" }) }, { name: "test_object_category_field", type: "SECTION", field_options: ({ field_id: "13", source_id: "0", field_type: "4" }) }]
      local_ent_data = dummy_lego_entity_data
      local_ent_data["fields"] = []
      entity_field_data.each do |entity_val|
        entity_val[:field_options].with_indifferent_access
        local_ent_data["fields"].push(dummy_entity_field_data(**entity_val))
      end
      Lego::LegoEntity.new(local_ent_data)
    end

    def create_entity_with_dropdown_and_lookup
      entity_field_data = [{ name: 'look_group', type: 'RELATIONSHIP', field_options: ({ field_type: '1', source_id: '5', 'lego_related_object_type' => 'NATIVE' })}, { name: 'custom_dropdown', type: 'AUTO_COMPLETE', field_options: ({ field_type: '2', source_id: '0' }) }, { name: 'look_custom_object', type: 'RELATIONSHIP', field_options: ({ field_type: '1', source_id: '-1', custom_object_id: '1' })}]
      local_ent_data = dummy_lego_entity_data
      local_ent_data['fields'] = []
      entity_field_data.each do |entity_val|
        entity_val[:field_options].with_indifferent_access
        local_ent_data['fields'].push(dummy_entity_field_data(**entity_val))
      end
      Lego::LegoEntity.new(local_ent_data)
    end

    it "custom object create" do
      allow_any_instance_of(Account).to receive(:bo_analytics_enabled?).and_return(true)
      section_field = dummy_entity_field_data(type: "SECTION")
      section_field.except!("name")
      local_ent_data = dummy_lego_entity_data(fields: ([section_field]))
      local_ent_data.except!("id", "prefix", "name", "deleted")
      post :create, params: controller_params({ business_object: local_ent_data }, false)[:params]
      id = JSON.parse(response.body)['business_objects']['id']
      new_record = Account.current.business_objects.find(id)
      assert_response(201)
      expect(true).to(eq(new_record.present?))
      new_record&.delete

    end

    it 'custom object create in global ws' do
      gl_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]).make_current
      allow(Workspace).to(receive(:current).and_return(gl_ws))
      bo_name = Faker::Lorem.words(number: 10).join(' ')
      entity_id = Faker::Number.number(digits: 5)
      section_field = dummy_entity_field_data(type: 'SECTION')
      section_field.except!('name')
      local_ent_data = dummy_lego_entity_data(fields: ([section_field]), title: bo_name)
      local_ent_data.except!('id', 'prefix', 'name', 'deleted')
      local_ent_data[:workspace_id] = gl_ws.display_id
      allow_any_instance_of(Lego::LegoEntity).to receive(:save).and_return(true)
      allow_any_instance_of(Lego::LegoEntity).to receive(:id).and_return(entity_id)
      post :create, params: controller_params({ business_object: local_ent_data.except(:workspace_id), title: 'Bo 1' }, false)[:params]
      assert_response(201)
    end

    it 'should not create co in local ws when co with same name exists in global ws' do
      it_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:it]).make_current
      gl_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      allow(Workspace).to(receive(:current).and_return(it_ws))
      section_field = dummy_entity_field_data(type: 'SECTION')
      section_field.except!('name')
      local_ent_data = dummy_lego_entity_data(fields: ([section_field]), title: 'Bo 1')
      local_ent_data.except!('id', 'prefix', 'name', 'deleted')
      local_ent_data[:workspace_id] = it_ws.display_id
      post :create, params: controller_params({ business_object: local_ent_data, title: 'Bo 1' }, false)[:params]
      local_ent_data[:workspace_id] = gl_ws.display_id
      post :create, params: controller_params({ business_object: local_ent_data, title: 'Bo 1' }, false)[:params]
      expect(response).not_to be_successful
    end

    it 'should not create custom object more than its limit' do
      stub_const('Itil::BusinessObject::BoConstants::CUSTOM_OBJECT_LIMIT', 2)
      Itil::BusinessObject::BoConstants::CUSTOM_OBJECT_LIMIT.times do |count|
        local_ent_data = dummy_lego_entity_data(form_options: ({ 'fs_identity_fields' => Faker::Lorem.characters(number: 5), 'unique_attributes' => 'name' }))
        local_ent_data['fields'] ||= []
        local_ent_data['fields'].push(dummy_entity_field_data)
        local_entity = Lego::LegoEntity.new(local_ent_data)
        create_business_object(lego_entity_id: local_entity.id, title: "#{local_entity.title}_#{count}")
      end
      entity_id = Faker::Number.number(digits: 5)
      section_field = dummy_entity_field_data(type: 'SECTION')
      section_field.except!('name')
      local_ent_data = dummy_lego_entity_data(fields: ([section_field]))
      local_ent_data.except!('id', 'prefix', 'name', 'deleted')
      post :create, params: controller_params({ business_object: local_ent_data }, false)[:params]
      assert_response(400)
      actual_response = parse_response(response.body)
      expect(actual_response['errors'][0]['code']).to(eq('max_bo_limit_exceed'))
    end

    it "esm bo 1" do
      begin
        primary_workspace = Account.current.workspaces.find_by(primary: true).make_current
        bo_name = Faker::Lorem.words(number: 10).join(" ")
        entity_id = Faker::Number.number(digits: 5)
        section_field = dummy_entity_field_data(type: "SECTION")
        section_field.except!("name")
        local_ent_data = dummy_lego_entity_data(fields: ([section_field]), title: bo_name)
        local_ent_data.except!("id", "prefix", "name", "deleted")
        post :create, params: controller_params({ business_object: local_ent_data }, false)[:params]
        assert_response(201)
        post :create, params: controller_params({ business_object: local_ent_data }, false)[:params]
        assert_response(400)
            end
    end
    it "esm bo 2" do
      begin
        primary_workspace = Account.current.workspaces.find_by(primary: true).make_current
        bo_name = Faker::Lorem.words(number: 10).join(" ")
        entity_id = Faker::Number.number(digits: 5)
        section_field = dummy_entity_field_data(type: "SECTION")
        section_field.except!("name")
        local_ent_data = dummy_lego_entity_data(fields: ([section_field]), title: bo_name)
        local_ent_data.except!("id", "prefix", "name", "deleted")
        local_ent_data[:workspace_id] = primary_workspace.display_id
        post :create, construct_params(local_ent_data, local_ent_data.except(:workspace_id))
        assert_response(201)
        post :create, construct_params(local_ent_data, local_ent_data.except(:workspace_id))
        assert_response(400)
            end
    end
    it "custom object update" do
      local_ent_data = dummy_lego_entity_data(form_options: ({ "fs_identity_fields" => Faker::Lorem.characters(number: 5), "unique_attributes" => "name" }))
      local_ent_data["fields"] ||= []
      local_ent_data["fields"].push(dummy_entity_field_data)
      local_entity = Lego::LegoEntity.new(local_ent_data)
      dummy_bo = create_business_object(lego_entity_id: local_entity.id, title: local_entity.title)
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      put :update, params: controller_params({ id: dummy_bo.id, fields: local_ent_data["fields"], business_object: ({ title: local_ent_data["title"], fields: local_ent_data["fields"] }) }, false)[:params]
      assert_response(200)
      dummy_bo.delete
    end

    it 'it should create new type dropdown fields' do
      allow_any_instance_of(Account).to receive(:co_lookup_field_type?).and_return(true)
      dropdown_field = create_custom_field_dropdown('custom_dropdown_1')
      priority_field = Account.current.ticket_fields_from_cache.detect { |field| field.field_type.eql?('default_priority') }
      status_field = Account.current.ticket_fields_from_cache.detect { |field| field.field_type.eql?('default_status') }
      source_field = Account.current.ticket_fields_from_cache.detect { |field| field.field_type.eql?('default_source') }
      workspace_field = Account.current.ticket_fields_from_cache.detect { |field| field.field_type.eql?('default_workspace') }
      category_field = Account.current.ticket_fields_from_cache.detect { |field| field.field_type.eql?('default_category') }
      problem_field = create_custom_field('problem', { name: 'custom_problem_dropdown_1' })
      change_field = create_custom_field('change', { name: 'custom_change_dropdown_1' })
      release_field = create_custom_field('release', { name: 'custom_release_dropdown_1' })
      user_field = create_contact_field(cf_params(custom_field_params.last))
      item = create_service_item_with_custom_dropdown_fields(Account.current.catalog_categories.first.id)
      catalog_item_field = item.active_fields.first
      local_ent_data = dummy_lego_entity_data(form_options: ({ 'fs_identity_fields' => Faker::Lorem.characters(number: 5), 'unique_attributes' => 'name' }))
      local_ent_data['fields'] ||= []
      local_ent_data['fields'].push(dummy_entity_field_data(name: 'bo_display_id', label: 'Record ID', type: 'NUMBER', visible: false)) # default field
      local_ent_data['fields'].push(dummy_entity_field_data(type: 'AUTO_COMPLETE', field_options: ({ source_id: 0, field_type: 2, field_id: dropdown_field.id }), editable: true)) # drop_down field
      local_ent_data['fields'].push(dummy_entity_field_data(type: 'AUTO_COMPLETE', field_options: ({ source_id: 0, field_type: 2, field_id: status_field.id }), editable: true)) # status field
      local_ent_data['fields'].push(dummy_entity_field_data(type: 'AUTO_COMPLETE', field_options: ({ source_id: 0, field_type: 2, field_id: source_field.id }), editable: true)) # source field
      local_ent_data['fields'].push(dummy_entity_field_data(type: 'AUTO_COMPLETE', field_options: ({ source_id: 0, field_type: 2, field_id: workspace_field.id }), editable: true)) # workspace field
      local_ent_data['fields'].push(dummy_entity_field_data(type: 'SECTION', fields: [dummy_entity_field_data(type: 'AUTO_COMPLETE', position: 1), dummy_entity_field_data(type: 'AUTO_COMPLETE', position: 2), dummy_entity_field_data(type: 'AUTO_COMPLETE', position: 3)], field_options: ({ source_id: 0, field_type: 4, field_id: category_field.id }), editable: true)) # category field
      local_ent_data['fields'].push(dummy_entity_field_data(type: 'AUTO_COMPLETE', field_options: ({ source_id: 1, field_type: 2, field_id: problem_field.id }), editable: true)) # problem field
      local_ent_data['fields'].push(dummy_entity_field_data(type: 'AUTO_COMPLETE', field_options: ({ source_id: 2, field_type: 2, field_id: change_field.id }), editable: true)) # change field
      local_ent_data['fields'].push(dummy_entity_field_data(type: 'AUTO_COMPLETE', field_options: ({ source_id: 3, field_type: 2, field_id: release_field.id }), editable: true)) # release field
      local_ent_data['fields'].push(dummy_entity_field_data(type: 'AUTO_COMPLETE', field_options: ({ source_id: 0, field_type: 2, field_id: 0 }), editable: true)) # invalid field
      local_ent_data['fields'].push(dummy_entity_field_data(type: 'AUTO_COMPLETE', field_options: ({ source_id: 10, field_type: 2, field_id: 0 }), editable: true)) # invalid field
      local_ent_data['fields'].push(dummy_entity_field_data(type: 'AUTO_COMPLETE', field_options: ({ source_id: 5, field_type: 2, field_id: catalog_item_field.id }), editable: true)) # catalog item field
      local_ent_data['fields'].push(dummy_entity_field_data(type: 'AUTO_COMPLETE', field_options: ({ source_id: 4, field_type: 2, field_id: user_field.id }), editable: true)) # catalog item field
      local_ent_data['fields'].push(dummy_entity_field_data(type: 'DROPDOWN', field_options: ({ source_id: 0, field_type: 1, field_id: priority_field.id }), choices: priority_field.api_choices, editable: true)) # enum dropdown field
      local_entity = Lego::LegoEntity.new(local_ent_data)
      dummy_bo = create_business_object(lego_entity_id: local_entity.id, title: local_entity.title)
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      put :update, params: controller_params({ id: dummy_bo.id, fields: local_ent_data['fields'], business_object: ({ title: local_ent_data['title'], fields: local_ent_data['fields'] }) }, false)[:params]
      assert_response(200)
      dummy_bo.delete
      dropdown_field.destroy
      item.destroy
    end

    it 'it should create fields if within their maximum limit per custom object' do
      local_ent_data = dummy_lego_entity_data(form_options: ({ 'fs_identity_fields' => Faker::Lorem.characters(number: 5), 'unique_attributes' => 'name' }))
      local_ent_data['fields'] ||= []
      local_ent_data['fields'].push(dummy_entity_field_data(name: 'bo_display_id', label: 'Record ID', type: 'NUMBER', visible: false)) # default field
      local_ent_data['fields'].push(dummy_entity_field_data(type: 'AUTO_COMPLETE', field_options: ({ source_id: 1, field_type: 2 }), editable: true)) # drop_down field
      local_ent_data['fields'].push(dummy_entity_field_data(type: 'AUTO_COMPLETE', field_options: ({ source_id: 1, field_type: 1 }), editable: true)) # lookup field
      local_entity = Lego::LegoEntity.new(local_ent_data)
      dummy_bo = create_business_object(lego_entity_id: local_entity.id, title: local_entity.title)
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      put :update, params: controller_params({ id: dummy_bo.id, fields: local_ent_data['fields'], business_object: ({ title: local_ent_data['title'], fields: local_ent_data['fields'] }) }, false)[:params]
      assert_response(200)
      dummy_bo.delete
    end

    it 'it should not create lookup fields after maximum limit for lookup fields per custom object is reached' do
      local_ent_data = dummy_lego_entity_data(form_options: ({ 'fs_identity_fields' => Faker::Lorem.characters(number: 5), 'unique_attributes' => 'name' }))
      local_ent_data['fields'] ||= []
      Itil::BusinessObject::BoConstants::BO_CUSTOM_FIELD_LIMIT[:AUTO_COMPLETE].times do |count|
        local_ent_data['fields'].push(dummy_entity_field_data(name: "auto_complete_field_#{count}", type: 'AUTO_COMPLETE', field_options: ({ source_id: 1, field_type: 1 }), editable: true))
      end
      local_entity = Lego::LegoEntity.new(local_ent_data)
      dummy_bo = create_business_object(lego_entity_id: local_entity.id, title: local_entity.title)
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      local_ent_data['fields'].push(dummy_entity_field_data(name: 'auto_complete_field_last', type: 'AUTO_COMPLETE', field_options: ({ source_id: 1, field_type: 1 }), editable: true))
      put :update, params: controller_params({ id: dummy_bo.id, fields: local_ent_data['fields'], business_object: ({ title: local_ent_data['title'], fields: local_ent_data['fields'] }) }, false)[:params]
      assert_response(400)
      actual_response = parse_response(response.body)
      expect(actual_response['errors'][0]['message']).to(eq('You have reached the limit for Lookup field in this custom object'))
      expect(actual_response['errors'][0]['code']).to(eq('max_bo_field_limit_exceed'))
      dummy_bo.delete
    end

    it 'it should not create any fields after maximum limit for filterable fields per custom object is reached' do
      local_ent_data = dummy_lego_entity_data(form_options: ({ 'fs_identity_fields' => Faker::Lorem.characters(number: 5), 'unique_attributes' => 'name' }))
      local_ent_data['fields'] ||= []
      Itil::BusinessObject::BoConstants::BO_CUSTOM_FIELD_LIMIT[:TEXT].times do |count|
        local_ent_data['fields'].push(dummy_entity_field_data(name: "text_#{count}", type: 'TEXT', editable: true))
      end
      local_entity = Lego::LegoEntity.new(local_ent_data)
      dummy_bo = create_business_object(lego_entity_id: local_entity.id, title: local_entity.title)
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      local_ent_data['fields'].push(dummy_entity_field_data(name: 'filterable_field_last', type: 'TEXT', editable: true))
      put :update, params: controller_params({ id: dummy_bo.id, fields: local_ent_data['fields'], business_object: ({ title: local_ent_data['title'], fields: local_ent_data['fields'] }) }, false)[:params]
      assert_response(400)
      actual_response = parse_response(response.body)
      expect(actual_response['errors'][0]['message']).to(eq('You have reached the overall field limit for this custom object'))
      expect(actual_response['errors'][0]['code']).to(eq('max_bo_field_limit_exceed'))
      dummy_bo.delete
    end

    it "custom object update with validation" do
      @account.enable_ticket_custom_lookup!
      local_ent_data = dummy_lego_entity_data(form_options: ({ "fs_identity_fields" => Faker::Lorem.characters(number: 5), "unique_attributes" => "name" }))
      local_ent_data["fields"] ||= []
      local_ent_data["fields"].push(dummy_entity_field_data)
      begin
        local_entity = Lego::LegoEntity.new(local_ent_data)
        dummy_bo = create_business_object(lego_entity_id: local_entity.id, title: local_entity.title)
        allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
        put :update, params: controller_params({ id: dummy_bo.id, business_object: ({ title: local_ent_data["title"], fields: local_ent_data["fields"], form_options: ({ "fs_identity_fields" => Faker::Lorem.characters(number: 5), "unique_attributes" => "name" }) }) }, false)[:params]
        assert_response(400)
      ensure
        dummy_bo.delete
        @account.clear_ticket_custom_lookup!

      end
    end
    it "custom object update with identity field mandatory" do
      @account.enable_ticket_custom_lookup!
      identity_field_name = Faker::Lorem.characters(number: 5)
      local_ent_data = dummy_lego_entity_data(form_options: ({ "fs_identity_fields" => identity_field_name, "unique_attributes" => "name" }))
      local_ent_data["fields"] ||= []
      local_ent_data["fields"].push(dummy_entity_field_data(name: identity_field_name, label: Faker::Lorem.characters(number: 10), required: true))
      begin
        local_entity = Lego::LegoEntity.new(local_ent_data)
        dummy_bo = create_business_object(lego_entity_id: local_entity.id, title: local_entity.title)
        allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
        local_ent_data["fields"] = [dummy_entity_field_data(name: identity_field_name, label: Faker::Lorem.characters(number: 10), required: true)]
        put :update, params: controller_params({ id: dummy_bo.id, fields: local_ent_data["fields"], business_object: ({ title: local_ent_data["title"], fields: local_ent_data["fields"], form_options: ({ "fs_identity_fields" => identity_field_name, "unique_attributes" => "name" }) }) }, false)[:params]
        assert_response(200)
      ensure
        dummy_bo.delete
        @account.clear_ticket_custom_lookup!

      end
    end
    it "custom object update with mandatory validation" do
      @account.enable_ticket_custom_lookup!
      identity_field_name = Faker::Lorem.characters(number: 5)
      local_ent_data = dummy_lego_entity_data(form_options: ({ "fs_identity_fields" => identity_field_name, "unique_attributes" => "name" }))
      local_ent_data["fields"] ||= []
      local_ent_data["fields"].push(dummy_entity_field_data(name: identity_field_name, label: Faker::Lorem.characters(number: 10), required: true))
      begin
        local_entity = Lego::LegoEntity.new(local_ent_data)
        dummy_bo = create_business_object(lego_entity_id: local_entity.id, title: local_entity.title)
        allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
        local_ent_data["fields"] = [dummy_entity_field_data]
        local_ent_data["fields"].push(dummy_entity_field_data(name: identity_field_name, label: Faker::Lorem.characters(number: 10), required: false))
        put :update, params: controller_params({ id: dummy_bo.id, business_object: ({ title: local_ent_data["title"], fields: local_ent_data["fields"], form_options: ({ "fs_identity_fields" => identity_field_name, "unique_attributes" => "name" }) }) }, false)[:params]
        assert_response(400)
      ensure
        dummy_bo.delete
        @account.clear_ticket_custom_lookup!

      end
    end

    it 'should not create custom object with shared fields when flag is disabled' do
      allow_any_instance_of(Account).to receive(:itsm_custom_object_shared_fields?).and_return(false)

      section_field = dummy_entity_field_data(type: 'SECTION')
      section_field.except!('name')
      shared_field = dummy_entity_field_data(
        type: 'AUTO_COMPLETE',
        field_options: { 'source_id' => '6', 'field_type' => '2', 'field_id' => 'shared-field-uuid' }
      )
      local_ent_data = dummy_lego_entity_data(fields: [section_field, shared_field])
      local_ent_data.except!('id', 'prefix', 'name', 'deleted')

      post :create, params: controller_params({ business_object: local_ent_data }, false)[:params]

      assert_response(400)
      actual_response = JSON.parse(response.body)
      expect(actual_response['errors'][0]['code']).to eq('feature_not_enabled')
      expect(actual_response['errors'][0]['message']).to eq(I18n.t('admin.business_object.shared_fields_disabled'))
    end

    it 'should allow creation when itsm_custom_object_shared_fields flag is enabled' do
      allow_any_instance_of(Account).to receive(:itsm_custom_object_shared_fields?).and_return(true)

      section_field = dummy_entity_field_data(type: 'SECTION')
      section_field.except!('name')
      shared_field = dummy_entity_field_data(
        type: 'AUTO_COMPLETE',
        field_options: { 'source_id' => '6', 'field_type' => '2', 'field_id' => 'shared-field-uuid' }
      )
      local_ent_data = dummy_lego_entity_data(fields: [section_field, shared_field])
      local_ent_data.except!('id', 'prefix', 'name', 'deleted')

      # The validation should pass (early return when feature flag is enabled)
      # Mock Lego::LegoEntity to avoid actual entity creation
      allow(Lego::LegoEntity).to receive(:post).and_return({ 'id' => 999 }.to_json)
      allow_any_instance_of(Itil::BusinessObjectsController).to receive(:render)

      expect do
        post :create, params: controller_params({ business_object: local_ent_data }, false)[:params]
      end.not_to raise_error
    end

    it 'validates and rejects shared fields when feature flag is disabled' do
      allow_any_instance_of(Account).to receive(:itsm_custom_object_shared_fields?).and_return(false)

      # Create entity data with field_options containing source_id = 6 (shared fields)
      shared_field = dummy_entity_field_data(
        type: 'AUTO_COMPLETE',
        field_options: { 'source_id' => '6', 'field_id' => 'test-shared-uuid', 'field_type' => '2' }
      )

      local_ent_data = dummy_lego_entity_data(fields: [shared_field])
      local_ent_data.except!('id', 'prefix', 'name', 'deleted')

      post :create, params: controller_params({ business_object: local_ent_data }, false)[:params]

      assert_response(400)
      actual_response = JSON.parse(response.body)
      expect(actual_response['errors'][0]['code']).to eq('feature_not_enabled')
    end

    it 'allows creation with non-shared fields when feature flag is disabled' do
      allow_any_instance_of(Account).to receive(:itsm_custom_object_shared_fields?).and_return(false)

      # Create entity data with regular fields (source_id != 6, e.g., ticket fields)
      regular_field = dummy_entity_field_data(
        type: 'AUTO_COMPLETE',
        field_options: { 'source_id' => '0', 'field_id' => '123', 'field_type' => '2' }
      )

      local_ent_data = dummy_lego_entity_data(fields: [regular_field])
      local_ent_data.except!('id', 'prefix', 'name', 'deleted')

      # Mock Lego::LegoEntity to avoid actual entity creation
      allow(Lego::LegoEntity).to receive(:post).and_return({ 'id' => 999 }.to_json)
      allow_any_instance_of(Itil::BusinessObjectsController).to receive(:render)

      # Should pass validation since no shared fields are present
      expect do
        post :create, params: controller_params({ business_object: local_ent_data }, false)[:params]
      end.not_to raise_error
    end

    it "custom object delete" do
      dummy_bo = create_business_object
      allow(Lego::LegoEntity).to receive(:delete).and_return(true)
      delete :destroy, params: controller_params(id: dummy_bo.id)[:params]
      assert_response(204)

    end
    it "index" do
      dummy_bo = create_business_object
      get :index, params: controller_params(id: dummy_bo.id)[:params]
      assert_response(200)
      dummy_bo.delete
    end
    it 'index when global_bo is enabled' do
      primary_workspace = Account.current.workspaces.find_by(primary: true).make_current
      dummy_bo = create_business_object(workspace_id: primary_workspace.display_id)
      get :index, params: controller_params(id: dummy_bo.id, workspace_id: primary_workspace.display_id)[:params]
      stub_public_api
      get :index, params: controller_params(id: dummy_bo.id)[:params]
      assert_response(200)
      dummy_bo.delete
    end
    it 'index for gl ws without manage_dispatch_rules' do
      allow_any_instance_of(User).to(receive(:ws_global_access?).and_return(false))
      gl_workspace = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]).make_current
      dummy_bo = create_business_object(workspace_id: gl_workspace.display_id)
      get :index, params: controller_params(id: dummy_bo.id, workspace_id: gl_workspace.display_id)[:params]
      assert_response(200)
      dummy_bo.delete
    end
    it "esm index" do

      primary_workspace = Account.current.workspaces.find_by(primary: true).make_current
      dummy_bo = create_business_object(workspace_id: primary_workspace.display_id)
      get :index, params: controller_params(id: dummy_bo.id, workspace_id: primary_workspace.display_id)[:params]
      assert_response(200)
      dummy_bo.delete

    end
    it "esm service catalog fields" do

      primary_workspace = Account.current.workspaces.find_by(primary: true).make_current
      category = create_service_category(nil, workspace_id: primary_workspace.display_id)
      item = create_service_item(category.id, workspace_id: primary_workspace.display_id)
      get :service_catalog_fields, params: controller_params(item_id: item.id, workspace_id: primary_workspace.display_id)[:params]
      assert_response(200)

    end
    it "show" do
      dummy_bo = create_business_object
      local_ent_data = dummy_lego_entity_data
      local_ent_data["fields"] = []
      local_ent_data["fields"].push(dummy_entity_field_data)
      allow(Lego::LegoEntity).to receive(:find).and_return(Lego::LegoEntity.new(local_ent_data))
      allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
      get :show, params: controller_params(id: dummy_bo.id)[:params]
      assert_response(200)
      dummy_bo.delete

    end
    it "show with ticket dropdown field" do
      begin
        dummy_bo = create_business_object
        local_ent_data = dummy_lego_entity_data
        local_ent_data["fields"] = []
        label = "lego_ticket_custom_dropdown"
        flexifield_def_entry = FactoryBot.build(:flexifield_def_entry, flexifield_def_id: @account.flexi_field_defs.find_by(module: "Ticket").id, flexifield_alias: ("#{label.downcase}_#{@account.id}"), flexifield_name: "ffs_04", flexifield_order: 5, flexifield_coltype: "dropdown", account_id: @account.id)
        flexifield_def_entry.save
        dropdown_field = FactoryBot.build(:ticket_field, account_id: @account.id, name: ("#{label.downcase}_#{@account.id}"), label: label, label_in_portal: label, field_type: "custom_dropdown", flexifield_def_entry_id: flexifield_def_entry.id)
        dropdown_field.save
        local_ent_data["fields"].push(dummy_entity_field_data(type: "SECTION", field_options: ({ field_id: dropdown_field.id, source_id: 0, field_type: 3 })))
        allow(Lego::LegoEntity).to receive(:find).and_return(Lego::LegoEntity.new(local_ent_data))
        allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
        get :show, params: controller_params(id: dummy_bo.id)[:params]
        assert_response(200)
        dummy_bo.delete

      ensure
        dropdown_field.destroy!
      end
    end

    it "show with user custom dropdown field" do
      begin
        dummy_bo = create_business_object
        local_ent_data = dummy_lego_entity_data
        local_ent_data['fields'] = []
        contact_dropdown_field = create_contact_field(cf_params({ type: 'dropdown', field_type: 'custom_dropdown', label: 'New dropdown & field', custom_field_choices_attributes:
            [ {'value': 'opt & 1', 'position': 1, '_destroy': 0},
            {'value': 'opt & 2', 'position': 2, '_destroy': 0},
            {'value': 'opt & 3', 'position': 3, '_destroy': 0},
            {'value': 'opt & 4', 'position': 4, '_destroy': 0}]}))
        @account.contact_form.clear_contact_fields_cache
        local_ent_data['fields'].push(dummy_entity_field_data(type: 'AUTO_COMPLETE', field_options: ({ field_id: contact_dropdown_field.id, source_id: 4, field_type: 2 })))
        allow(Lego::LegoEntity).to receive(:find).and_return(Lego::LegoEntity.new(local_ent_data))
        allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
        get :show, params: controller_params(id: dummy_bo.id)[:params]
        assert_response(200)
        dummy_bo.delete
      ensure
        @account.contact_form.fields.find_by(id: contact_dropdown_field.id)&.destroy
        @account.contact_form.clear_contact_fields_cache
      end
    end

    it "show with user default dropdown field" do
      dummy_bo = create_business_object
      local_ent_data = dummy_lego_entity_data
      local_ent_data["fields"] = []
      contact_dropdown_field = @account.contact_form.fields.find_by(name: 'language')
      local_ent_data["fields"].push(dummy_entity_field_data(type: "AUTO_COMPLETE", field_options: ({ field_id: contact_dropdown_field.id, source_id: 4, field_type: 2 }), editable: false))
      allow(Lego::LegoEntity).to receive(:find).and_return(Lego::LegoEntity.new(local_ent_data))
      allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
      get :show, params: controller_params(id: dummy_bo.id)[:params]
      assert_response(200)
      dummy_bo.delete
    end

    it "show with problem dropdown field" do
      begin
        dummy_bo = create_business_object
        local_ent_data = dummy_lego_entity_data
        local_ent_data["fields"] = []
        dropdown_field = create_custom_field("problem")
        local_ent_data["fields"].push(dummy_entity_field_data(type: "SECTION", field_options: ({ field_id: dropdown_field.id, source_id: 1, field_type: 3 })))
        allow(Lego::LegoEntity).to receive(:find).and_return(Lego::LegoEntity.new(local_ent_data))
        allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
        get :show, params: controller_params(id: dummy_bo.id)[:params]
        assert_response(200)
        dummy_bo.delete
      ensure

        dropdown_field.destroy!
      end
    end
    it "show object not present" do
      get :show, params: controller_params(id: -1)[:params]
      assert_response(404)
    end
    it "list fields" do
      get :list_fields, params: controller_params({})[:params]
      assert_response(200)
    end
    it "service catalog fields" do
      get :service_catalog_fields, params: controller_params(item_id: Account.current.catalog_items.last.id)[:params]
      assert_response(200)
    end
    it "asset fields" do
      get :asset_fields, params: controller_params({})[:params]
      assert_response(200)
    end
    it 'should render meta for local ws' do
      primary_ws = Workspace.primary_workspace
      allow(Workspace).to receive(:current).and_return(primary_ws)
      stub_private_api
      get :meta, params: controller_params({})[:params]
      assert_response 200
    end
    it 'should not render meta for local ws for public API' do
      primary_ws = Workspace.primary_workspace
      allow(Workspace).to receive(:current).and_return(primary_ws)
      stub_public_api
      get :meta, params: controller_params({})[:params]
      assert_response 403
    end
    it 'index if global_bo flag is enabled without manage_dispatch_rules privilege' do
      gl_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]).make_current
      allow(Workspace).to receive(:current).and_return(gl_ws)
      allow_any_instance_of(User).to(receive(:ws_global_access?).and_return(false))
      stub_private_api
      dummy_bo = create_business_object
      get :index, params: controller_params(id: dummy_bo.id)[:params]
      assert_response 200
    end
    it 'filter_records for public api for global ws' do
      gl_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]).make_current
      allow(Workspace).to receive(:current).and_return(gl_ws)
      dummy_bo = create_business_object
      local_ent_data = dummy_lego_entity_data
      local_ent_data['fields'] = []
      local_ent_data['fields'].push(dummy_entity_field_data)
      local_entity = Lego::LegoEntity.new(local_ent_data)
      local_records_data = [dummy_entity_records_data(data: ({ local_entity.fields.first.name => Faker::Lorem.characters(number: 10) }))]
      local_records = LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:where).and_return(local_records)
      allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
      stub_public_api
      get :filter_records, params: controller_params({ id: dummy_bo.id, query: ("#{local_entity.fields.first.name} : '#{Faker::Lorem.characters(number: 10)}'") }, false)[:params]
    ensure
      dummy_bo.delete
    end
    it "record add" do
      local_ent_data = dummy_lego_entity_data
      local_ent_data["fields"] = []
      local_ent_data["fields"].push(dummy_entity_field_data)
      allow(Lego::LegoEntity).to receive(:find).and_return(Lego::LegoEntity.new(local_ent_data))
      allow_any_instance_of(Lego::LegoRecord).to receive(:save).and_return(true)
      record_params = { data: ({ text: Faker::Lorem.characters(number: 20), date: "2021-12-04", date_time: "2021-12-04T00:00:00" }) }
      dummy_bo = create_business_object
      post :add_record, params: controller_params({ id: dummy_bo.id, business_object: record_params }, false)[:params]
      assert_response(200)
      dummy_bo.delete

    end
    it "custom object delete" do
      dummy_bo = create_business_object
      allow(Lego::LegoEntity).to receive(:delete).and_return(true)
      delete :destroy, params: controller_params(id: dummy_bo.id)[:params]
      assert_response(204)

    end
    it "index" do
      dummy_bo = create_business_object
      get :index, params: controller_params(id: dummy_bo.id)[:params]
      assert_response(200)
      dummy_bo.delete
    end
    it "esm index" do
      begin
        primary_workspace = Account.current.workspaces.find_by(primary: true).make_current
        dummy_bo = create_business_object(workspace_id: primary_workspace.display_id)
        get :index, params: controller_params(id: dummy_bo.id, workspace_id: primary_workspace.display_id)[:params]
        assert_response(200)
        dummy_bo.delete
            end
    end
    it "esm service catalog fields" do
      begin
        primary_workspace = Account.current.workspaces.find_by(primary: true).make_current
        category = create_service_category(nil, workspace_id: primary_workspace.display_id)
        item = create_service_item(category.id, workspace_id: primary_workspace.display_id)
        get :service_catalog_fields, params: controller_params(item_id: item.id, workspace_id: primary_workspace.display_id)[:params]
        assert_response(200)
            end
    end
    it "show" do
      dummy_bo = create_business_object
      local_ent_data = dummy_lego_entity_data
      local_ent_data["fields"] = []
      local_ent_data["fields"].push(dummy_entity_field_data)
      allow(Lego::LegoEntity).to receive(:find).and_return(Lego::LegoEntity.new(local_ent_data))
      allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
      get :show, params: controller_params(id: dummy_bo.id)[:params]
      assert_response(200)
      dummy_bo.delete

    end
    it "show with ticket dropdown field" do
      begin
        dummy_bo = create_business_object
        local_ent_data = dummy_lego_entity_data
        local_ent_data["fields"] = []
        label = "lego_ticket_custom_dropdown"
        flexifield_def_entry = FactoryBot.build(:flexifield_def_entry, flexifield_def_id: @account.flexi_field_defs.find_by(module: "Ticket").id, flexifield_alias: ("#{label.downcase}_#{@account.id}"), flexifield_name: "ffs_04", flexifield_order: 5, flexifield_coltype: "dropdown", account_id: @account.id)
        flexifield_def_entry.save
        dropdown_field = FactoryBot.build(:ticket_field, account_id: @account.id, name: ("#{label.downcase}_#{@account.id}"), label: label, label_in_portal: label, field_type: "custom_dropdown", flexifield_def_entry_id: flexifield_def_entry.id)
        dropdown_field.save
        local_ent_data["fields"].push(dummy_entity_field_data(type: "SECTION", field_options: ({ field_id: dropdown_field.id, source_id: 0, field_type: 3 })))
        allow(Lego::LegoEntity).to receive(:find).and_return(Lego::LegoEntity.new(local_ent_data))
        allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
        get :show, params: controller_params(id: dummy_bo.id)[:params]
        assert_response(200)
        dummy_bo.delete

      ensure
        dropdown_field.destroy!
      end
    end
    it "show with problem dropdown field" do
      begin
        dummy_bo = create_business_object
        local_ent_data = dummy_lego_entity_data
        local_ent_data["fields"] = []
        dropdown_field = create_custom_field("problem")
        local_ent_data["fields"].push(dummy_entity_field_data(type: "SECTION", field_options: ({ field_id: dropdown_field.id, source_id: 1, field_type: 3 })))
        allow(Lego::LegoEntity).to receive(:find).and_return(Lego::LegoEntity.new(local_ent_data))
        allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
        get :show, params: controller_params(id: dummy_bo.id)[:params]
        assert_response(200)
        dummy_bo.delete
      ensure

        dropdown_field.destroy!
      end
    end
    it "show object not present" do
      get :show, params: controller_params(id: -1)[:params]
      assert_response(404)
    end
    it "list fields" do
      get :list_fields, params: controller_params({})[:params]
      assert_response(200)
    end
    it "service catalog fields" do
      get :service_catalog_fields, params: controller_params(item_id: Account.current.catalog_items.last.id)[:params]
      assert_response(200)
    end
    it "asset fields" do
      get :asset_fields, params: controller_params({})[:params]
      assert_response(200)
    end
    it "record add" do
      local_ent_data = dummy_lego_entity_data
      local_ent_data['fields'] = []
      local_ent_data['fields'].push(dummy_entity_field_data)

      allow(Lego::LegoEntity).to receive(:find).and_return(Lego::LegoEntity.new(local_ent_data))
      allow_any_instance_of(Lego::LegoRecord).to receive(:save).and_return(true)
      record_params = {
          data: {
              "text": Faker::Lorem.characters(number: 20),
              "date": '2021-12-04',
              "date_time": '2021-12-04T00:00:00'
          }
      }
      dummy_bo = create_business_object

      post :add_record, params: controller_params({ id: dummy_bo.id, business_object: record_params }, false)[:params]
      assert_response 200

      dummy_bo.delete
    end

    it 'record add with translation other than default' do
      allow_any_instance_of(Account).to(receive(:co_lookup_field_type?).and_return(true))
      urgency_field = Account.current.ticket_fields_from_cache.detect { |x| x.name.eql?('urgency') }
      local_ent_data = dummy_lego_entity_data
      local_ent_data['fields'] = []
      local_ent_data['fields'].push(dummy_entity_field_data(field_options: {
        "field_id": urgency_field.id,
        "source_id": 0,
        "catalog_item_id": nil,
        "field_name": 'Urgency',
        "source_name": 'ticket',
        "field_type": 2,
        "lego_related_object_type": nil,
        "_primary": nil
      }.with_indifferent_access,
                                                            name: 'drops',
                                                            type: 'DROPDOWN'))

      lego_record = Lego::LegoEntity.new(local_ent_data)
      lego_field = lego_record.fields[0]
      allow(Lego::LegoEntity).to receive(:find).and_return(lego_record)
      allow_any_instance_of(Lego::LegoRecord).to receive(:save).and_return(true)
      create_business_object(**{ lego_entity_id: lego_record.id })
      val = enum_dropdown_values(lego_field.field_options, '2', 'value')
      assert_equal(val, 'Medium')

      I18n.with_locale(:es) do
        val = enum_dropdown_values(lego_field.field_options, '2', 'value')
        assert_equal(val, 'Medium')
      end
    end

    it "show records with next link" do
      begin
        dummy_bo = create_business_object
        local_ent_data = dummy_lego_entity_data
        local_ent_data["fields"] = []
        local_ent_data["fields"].push(dummy_entity_field_data)
        local_entity = Lego::LegoEntity.new(local_ent_data)
        local_records_data = [dummy_entity_records_data(data: ({ local_entity.fields.first.name => Faker::Lorem.characters(number: 10) }))]
        local_records = LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
        next_page_link = "https://lego.domain.com/v1/entities/1234/records?page_size=50&next_token=abcd&sort_by=bo_updated_at;DESC"
        allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
        allow(Lego::LegoRecord).to receive(:where).and_return(local_records)
        allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
        expect(Lego::LegoRecord).to receive(:fetch_records).with(dummy_bo.lego_entity_id, next_page_link).and_return(local_records)
        get :show_records, params: controller_params(id: dummy_bo.id, next_page_link: next_page_link)[:params]
        assert_response(200)
        dummy_bo.delete
      ensure
      end
    end
    it "show records with wrong next link" do
      begin
        dummy_bo = create_business_object
        local_ent_data = dummy_lego_entity_data
        local_ent_data["fields"] = []
        local_ent_data["fields"].push(dummy_entity_field_data)
        local_entity = Lego::LegoEntity.new(local_ent_data)
        local_records_data = [dummy_entity_records_data(data: ({ local_entity.fields.first.name => Faker::Lorem.characters(number: 10) }))]
        local_records = LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
        next_page_link = "https://lego.domain.com/v1/entities/1234/records?page_size=50&next_token=abcd&sort_by=bo_updated_at;DESC"
        allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
        allow(Lego::LegoRecord).to receive(:where).and_return(local_records)
        allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
        expect(Lego::LegoRecord).to receive(:fetch_records).with(dummy_bo.lego_entity_id, next_page_link).and_return(nil)
        get :show_records, params: controller_params(id: dummy_bo.id, next_page_link: next_page_link)[:params]
        assert_response(200)
        dummy_bo.delete
      ensure

      end
    end
    it "show records" do
      dummy_bo = create_business_object
      local_ent_data = dummy_lego_entity_data
      local_ent_data["fields"] = []
      local_ent_data["fields"].push(dummy_entity_field_data)
      local_entity = Lego::LegoEntity.new(local_ent_data)
      local_records_data = [dummy_entity_records_data(data: ({ local_entity.fields.first.name => Faker::Lorem.characters(number: 10) }))]
      local_records = LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:where).and_return(local_records)
      allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
      get :show_records, params: controller_params(id: dummy_bo.id)[:params]
      assert_response(200)
      dummy_bo.delete

    end
    it "delete record" do
      dummy_bo = create_business_object
      allow_any_instance_of(Lego::LegoRecord).to receive(:delete).and_return(true)
      delete_records_params = { record_ids: ([1, 2]) }
      put :delete_records, params: controller_params({ id: dummy_bo.id, business_object: delete_records_params }, false)[:params]
      assert_response(200)
      dummy_bo.delete

    end

    it 'private update record' do
      stub_private_api
      dummy_bo = create_business_object
      local_ent_data = dummy_lego_entity_data(form_options: { 'fs_identity_fields' => 'date_time' }, id: dummy_bo.lego_entity_id)
      local_ent_data['fields'] = []
      local_ent_data['fields'].push(dummy_entity_field_data(name: 'bo_display_id', type: 'NUMBER'))
      local_ent_data['fields'].push(dummy_entity_field_data(name: 'date', type: 'DATE'))
      local_ent_data['fields'].push(dummy_entity_field_data(name: 'date_time', type: 'DATE_TIME'))
      local_entity = Lego::LegoEntity.new(local_ent_data)
      local_records_data = [dummy_entity_records_data(data: { local_entity.fields.last.name => '2021-04-07T00:00:00Z' }, entity_id: dummy_bo.lego_entity_id)]
      local_records = LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow_any_instance_of(Lego::LegoRecord).to receive(:save).and_return(true)
      allow_any_instance_of(Itil::BusinessObjectsController).to receive(:load_record).and_return(local_records.data.first)
      update_params = { data: ({ date: '2021-04-17', date_time: '2021-04-17T00:00:00Z' }), id: 1 }
      put :update_record, params: controller_params({ id: dummy_bo.id, record_id: update_params[:id], business_object: update_params }, false)[:params]
      assert_response(200)
      dummy_bo.delete
    end

    it "business object export" do
      dummy_bo = create_business_object
      post :export_object_records, params: controller_params(id: dummy_bo.id, business_object: ({ look_up_fields: true }))[:params]
      assert_response(200)
      dummy_bo.delete
    end
    it "workspace export should send workspace id in export params" do
      begin
        dummy_bo = create_business_object(workspace_id: Workspace.primary_workspace.display_id)
        post :export_object_records, params: controller_params(workspace_id: Workspace.primary_workspace.display_id, id: dummy_bo.id, business_object: ({ look_up_fields: true }))[:params]
        assert_response(200)
      ensure

        dummy_bo.try(:delete)
      end
    end
    it "filter records" do
      dummy_bo = create_business_object
      local_ent_data = dummy_lego_entity_data
      local_ent_data["fields"] = []
      local_ent_data["fields"].push(dummy_entity_field_data)
      local_entity = Lego::LegoEntity.new(local_ent_data)
      local_records_data = [dummy_entity_records_data(data: ({ local_entity.fields.first.name => Faker::Lorem.characters(number: 10) }))]
      local_records = LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:where).and_return(local_records)
      allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
      stub_public_api
      get :filter_records, params: controller_params({ id: dummy_bo.id, query: ("#{local_entity.fields.first.name} : '#{Faker::Lorem.characters(number: 10)}'") }, false)[:params]
      assert_response(200)
      dummy_bo.delete

    end
    it "public add record" do
      stub_public_api
      dummy_bo = create_business_object
      local_ent_data = dummy_lego_entity_data
      local_ent_data["fields"] = []
      local_ent_data["fields"].push(dummy_entity_field_data)
      local_ent_data["fields"].push(dummy_entity_field_data(name: "date_time", type: "DATE_TIME"))
      local_entity = Lego::LegoEntity.new(local_ent_data)
      local_records_data = [dummy_entity_records_data(data: ({ local_entity.fields.first.name => Faker::Lorem.characters(number: 10) }))]
      local_records = LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:new).and_return(local_records.data.first)
      allow_any_instance_of(Lego::LegoRecord).to receive(:save).and_return(true)
      record_params = { data: ({ date_time: "2021-04-07T00:00:00Z" }) }
      post :add_record, params: controller_params({ id: dummy_bo.id, business_object: record_params }, false)[:params]
      assert_response(200)
      dummy_bo.delete

    end

    it 'public add record with invalid data type' do
      stub_public_api
      dummy_bo = create_business_object
      local_ent_data = dummy_lego_entity_data
      local_ent_data['fields'] = []
      local_ent_data['fields'].push(dummy_entity_field_data)
      local_ent_data['fields'].push(dummy_entity_field_data(name: 'user_name', type: 'TEXT'))
      local_ent_data['fields'].push(dummy_entity_field_data(name: 'age', type: 'NUMBER'))
      local_entity = Lego::LegoEntity.new(local_ent_data)
      local_records_data = [dummy_entity_records_data(data: ({ local_entity.fields.first.name => Faker::Lorem.characters(number: 10) }))]
      local_records = LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:new).and_return(local_records.data.first)
      allow_any_instance_of(Lego::LegoRecord).to receive(:save).and_return(false)
      allow_any_instance_of(ActiveModel::Errors).to receive(:messages).and_return({ entity_record: [{ error_type: 'INVALID_INPUT', message: 'Invalid input', errors: [{ name: 'name', message: 'Incorrect field type (given: UNKNOWN, expected: TEXT)'} ] }]})
      record_params = { data: ({ user_name: [123, 345], age: 23 }) }
      post :add_record, params: controller_params({ id: dummy_bo.id, business_object: record_params }, false)[:params]
      assert_response(400)
      expect(JSON.parse(response.body)['error']['error_type']).to eq('INVALID_INPUT')
      dummy_bo.delete
    end

    it 'add record throws 403 if account is in grace period' do
      dummy_bo = create_business_object
      local_ent_data = dummy_lego_entity_data
      local_ent_data['fields'] = []
      local_ent_data['fields'].push(dummy_entity_field_data)
      local_ent_data['fields'].push(dummy_entity_field_data(name: 'date_time', type: 'DATE_TIME'))
      local_entity = Lego::LegoEntity.new(local_ent_data)
      local_records_data = [dummy_entity_records_data(data: ({ local_entity.fields.first.name => Faker::Lorem.characters(number: 10) }))]
      local_records = LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:new).and_return(local_records.data.first)
      allow_any_instance_of(Lego::LegoRecord).to receive(:save).and_return(true)
      record_params = { data: ({ date_time: '2021-04-07T00:00:00Z' }) }
      allow_any_instance_of(Account).to receive(:in_bo_grace_period?).and_return(true)
      post :add_record, params: controller_params({ id: dummy_bo.id, business_object: record_params }, false)[:params]
      assert_response(403)
      dummy_bo.delete
    end

    it "public update record" do
      stub_public_api
      dummy_bo = create_business_object
      local_ent_data = dummy_lego_entity_data(form_options: { 'fs_identity_fields' => 'date_time' }, id: dummy_bo.lego_entity_id)
      local_ent_data["fields"] = []
      local_ent_data["fields"].push(dummy_entity_field_data(name: "bo_display_id", type: "NUMBER"))
      local_ent_data["fields"].push(dummy_entity_field_data(name: "date", type: "DATE"))
      local_ent_data["fields"].push(dummy_entity_field_data(name: "date_time", type: "DATE_TIME"))
      local_entity = Lego::LegoEntity.new(local_ent_data)
      local_records_data = [dummy_entity_records_data(data: { local_entity.fields.last.name => '2021-04-07T00:00:00Z' }, entity_id: dummy_bo.lego_entity_id)]
      local_records = LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow_any_instance_of(Lego::LegoRecord).to receive(:save).and_return(true)
      allow_any_instance_of(Itil::BusinessObjectsController).to receive(:load_record_by_display_id).and_return(local_records.data.first)
      update_params = { data: ({ date: '2021-04-17', date_time: '2021-04-17T00:00:00Z' }), id: 1 }
      put :update_record, params: controller_params({ id: dummy_bo.id, record_id: update_params[:id], business_object: update_params }, false)[:params]
      assert_response(200)
      dummy_bo.delete

    end
    it "public delete records" do
      stub_public_api
      dummy_bo = create_business_object
      local_ent_data = dummy_lego_entity_data
      local_ent_data["fields"] = []
      local_ent_data["fields"].push(dummy_entity_field_data)
      local_entity = Lego::LegoEntity.new(local_ent_data)
      local_records_data = [dummy_entity_records_data(data: ({ local_entity.fields.first.name => Faker::Lorem.characters(number: 10) }))]
      local_records = LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
      allow_any_instance_of(Itil::BusinessObjectsController).to receive(:load_record_by_display_id).and_return(local_records.data.first)
      allow(SidekiqWorker).to receive(:enqueue).and_return(true)
      delete :delete_records, params: controller_params({ id: dummy_bo.id, record_id: 1 }, false)[:params]
      assert_response(202)
      dummy_bo.delete

    end
    it "public show" do
      stub_public_api
      dummy_bo = create_business_object
      local_ent_data = dummy_lego_entity_data
      local_ent_data["fields"] = []
      local_ent_data["fields"].push(dummy_entity_field_data)
      local_entity = Lego::LegoEntity.new(local_ent_data)
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
      get :show, params: controller_params({ id: dummy_bo.id }, false)[:params]
      assert_response(200)
      dummy_bo.delete

    end
    it "public format error" do
      dummy_instance = Object.new.extend(PublicBusinessObjectsControllerHelper)
      input = { entity_record: ([{ errors: ({ message: "failure message" }) }]) }
      res = dummy_instance.safe_send("format_record_error", input)
      expect(res.dig(:error, :errors).present?).to(eq(true))
    end
    it "public format error default" do
      dummy_instance = Object.new.extend(PublicBusinessObjectsControllerHelper)
      res = dummy_instance.safe_send("format_record_error", nil)
      expect(res.dig(:error, :errors).present?).to(eq(true))
    end
    it "get dropdown keys" do
      begin
        obj = Itil::BusinessObject::DropdownValueResolver.new(create_entity_with_autocomplete_and_section)
        allow_any_instance_of(Itil::BusinessObject::DropdownValueResolver).to receive(:custom_dropdown_field?).and_return(true)
        allow_any_instance_of(Itil::BusinessObject::DropdownValueResolver).to receive(:tpcr_dropdown?).and_return(true)
        allow_any_instance_of(Itil::BusinessObject::DropdownValueResolver).to receive(:requester_dropdown?).and_return(false)
        v, di = obj.safe_send(:get_dropdown_keys, "dummy_value")
        expect(:value).to(eq(v))
        expect(:display_id).to(eq(di))
      ensure

      end
    end
    it "get dropdown keys req dd" do
      begin
        obj = Itil::BusinessObject::DropdownValueResolver.new(create_entity_with_autocomplete_and_section)
        allow_any_instance_of(Itil::BusinessObject::DropdownValueResolver).to receive(:custom_dropdown_field?).and_return(false)
        allow_any_instance_of(Itil::BusinessObject::DropdownValueResolver).to receive(:requester_dropdown?).and_return(true)
        v_key, id_key = obj.safe_send(:get_dropdown_keys, "dummy_value")
        expect(:name).to(eq(v_key))
        expect(:value).to(eq(id_key))
      ensure

      end
    end
    it "get matching option" do
      obj = Itil::BusinessObject::DropdownValueResolver.new(create_entity_with_autocomplete_and_section)
      res = obj.safe_send(:get_matching_option, [{ id: "1" }], %w[1 2], :id)
      expect("1").to(eq(res[:id]))
    end
    it "valid service item?" do
      obj = Itil::BusinessObject::DropdownValueResolver.new(create_entity_with_autocomplete_and_section)
      res = obj.safe_send(:valid_service_item?, @account.catalog_items.first.id)
      expect(true).to(eq(res))
    end
    it "valid location?" do
      obj = Itil::BusinessObject::DropdownValueResolver.new(create_entity_with_autocomplete_and_section)
      res = obj.safe_send(:valid_location?, @account.cmdb_locations.first.id)
      expect(true).to(eq(res))
    end
    it "valid cab?" do
      lego_obj = Lego::LegoEntity.new
      allow_any_instance_of(Lego::LegoEntity).to receive(:fields).and_return([])
      obj = Itil::BusinessObject::DropdownValueResolver.new(lego_obj)
      res = obj.safe_send(:valid_cab?, @account.cabs.first.id)

      expect(true).to(eq(res))
    end
    it "valid department?" do
      obj = Itil::BusinessObject::DropdownValueResolver.new(create_entity_with_autocomplete_and_section)
      res = obj.safe_send(:valid_department?, @account.departments.first.id)
      expect(true).to(eq(res))
    end
    it "valid agent?" do
      obj = Itil::BusinessObject::DropdownValueResolver.new(create_entity_with_autocomplete_and_section)
      res = obj.safe_send(:valid_agent?, @account.technicians.first.id)
      expect(true).to(eq(res))
    end
    it "valid requester?" do
      obj = Itil::BusinessObject::DropdownValueResolver.new(create_entity_with_autocomplete_and_section)
      res = obj.safe_send(:valid_requester?, @account.users.first.id)
      expect(true).to(eq(res))
    end
    it "valid group?" do
      obj = Itil::BusinessObject::DropdownValueResolver.new(create_entity_with_autocomplete_and_section)
      res = obj.safe_send(:valid_group?, @account.groups.first.id)
      expect(true).to(eq(res))
    end
    it "public add record with missing dd fld" do
      begin
        allow_any_instance_of(Itil::BusinessObject::DropdownValueResolver).to receive(:dropdown_hash_cache).and_return(nil)
        allow_any_instance_of(Lego::LegoRecord).to receive(:save).and_return(false)
        allow(Lego::LegoEntity).to receive(:find).and_return(create_entity_with_autocomplete_and_section)
        dummy_bo = create_business_object
        stub_public_api
        record_params = { data: ({ test_object_priority_field: "High" }) }
        post :add_record, params: controller_params({ id: dummy_bo.id, business_object: record_params }, false)[:params]
        assert_response(400)
      ensure
        dummy_bo.delete

      end
    end
    it "public add record with missing dep dd fld" do
      begin
        allow_any_instance_of(Itil::BusinessObject::DropdownValueResolver).to receive(:dep_hash_cache).and_return(nil)
        allow_any_instance_of(Lego::LegoRecord).to receive(:save).and_return(false)
        allow(Lego::LegoEntity).to receive(:find).and_return(create_entity_with_autocomplete_and_section)
        dummy_bo = create_business_object
        stub_public_api
        record_params = { data: ({ test_object_category_field_dd1: "Hardware" }) }
        post :add_record, params: controller_params({ id: dummy_bo.id, business_object: record_params }, false)[:params]
        assert_response(400)
      ensure
        dummy_bo.delete

      end
    end
    it "public add validation with missing dep dd fld" do
      begin
        allow_any_instance_of(Itil::BusinessObject::DropdownValueResolver).to receive(:dep_hash_cache).and_return(nil)
        allow_any_instance_of(Itil::BusinessObject::DropdownValueResolver).to receive(:service_item_dropdown?).and_return(true)
        le = create_entity_with_autocomplete_and_section
        obj = Itil::BusinessObject::DropdownValueResolver.new(le)
        obj.safe_send(:valid_dep_dd?, le.fields.first, dummy_param2: 1)
        expect(obj.errors[:errors].present?).to(eq(true))
      ensure

      end
    end
    it "filter records with in clause" do
      dummy_bo = create_business_object
      local_entity = create_entity_with_autocomplete_and_section
      local_records_data = [dummy_entity_records_data(data: ({ local_entity.fields.first.name => "High" }))]
      local_records = LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:where).and_return(local_records)
      allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
      stub_public_api
      get :filter_records, params: controller_params({ id: dummy_bo.id, query: ("#{local_entity.fields.first.name} : ['High', 'Low']") }, false)[:params]
      assert_response(200)
      dummy_bo.delete

    end

    it 'filter records with invalid params' do
      dummy_bo = create_business_object
      local_entity = create_entity_with_autocomplete_and_section
      local_records_data = [dummy_entity_records_data(data: ({ local_entity.fields.first.name => 'High' }))]
      local_records = LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:where).and_return(local_records)
      allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
      stub_public_api
      get :filter_records, params: controller_params({ id: dummy_bo.id, query: ("#{local_entity.fields.first.name}::'1'")}, false)[:params]
      assert_response(400)
      dummy_bo.delete
    end

    it 'filter records with in clause with relationship' do
      allow_any_instance_of(Account).to receive(:co_lookup_field_type?).and_return(true)
      dummy_bo = create_business_object
      local_entity = create_entity_with_dropdown_and_lookup
      local_records_data = [dummy_entity_records_data(data: ({ local_entity.fields.first.name => 'High', local_entity.fields.last.name => '14-1' }))]
      local_records = LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:where).and_return(local_records)
      allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
      stub_public_api
      get :filter_records, params: controller_params({ id: dummy_bo.id, query: ("#{local_entity.fields.first.name} : '1' AND #{local_entity.fields.last.name} : '14-1'") }, false)[:params]
      assert_response(200)
      dummy_bo.delete
    end

    it 'filter records with in clause with invalid relationship values' do
      allow_any_instance_of(Account).to receive(:co_lookup_field_type?).and_return(true)
      dummy_bo = create_business_object
      local_entity = create_entity_with_dropdown_and_lookup
      res_data = { records: ([{ data: ({ local_entity.fields.first.name => Faker::Lorem.characters(number: 10) }) }])}
      allow_any_instance_of(Itil::BusinessObjectsController).to receive(:fetch_lego_records).and_return(res_data)
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:where).and_return(false)
      stub_public_api
      get :filter_records, params: controller_params({ id: dummy_bo.id, query: ("#{local_entity.fields.first.name} : ['1'] AND #{local_entity.fields.last.name} : '1'") }, false)[:params]
      assert_response(200)
      dummy_bo.delete
    end

    it "public add record with invalid nested vals" do
      allow_any_instance_of(Lego::LegoRecord).to receive(:save).and_return(false)
      allow(Lego::LegoEntity).to receive(:find).and_return(create_entity_with_autocomplete_and_section)
      dummy_bo = create_business_object
      stub_public_api
      record_params = { data: ({ test_object_category_field_dd2: "Computer" }) }
      post :add_record, params: controller_params({ id: dummy_bo.id, business_object: record_params }, false)[:params]
      assert_response(400)
      stub_public_api
      record_params = { data: ({ test_object_category_field_dd1: "Software", test_object_category_field_dd2: "Chrome", test_object_category_field_dd3: "PC" }) }
      post :add_record, params: controller_params({ id: dummy_bo.id, business_object: record_params }, false)[:params]
      assert_response(400)
      stub_public_api
      record_params = { data: ({ test_object_category_field_dd1: "Hardware", test_object_category_field_dd2: "computer", test_object_category_field_dd3: "Switch" }) }
      post :add_record, params: controller_params({ id: dummy_bo.id, business_object: record_params }, false)[:params]
      assert_response(400)
      stub_public_api
      record_params = { data: ({ test_object_category_field_dd1: "Chrome" }) }
      post :add_record, params: controller_params({ id: dummy_bo.id, business_object: record_params }, false)[:params]
      assert_response(400)
      dummy_bo.delete

    end
    it "filter records with multiple pages" do
      dummy_bo = create_business_object
      local_ent_data = dummy_lego_entity_data
      local_ent_data["fields"] = []
      local_ent_data["fields"].push(dummy_entity_field_data)
      local_entity = Lego::LegoEntity.new(local_ent_data)
      next_page_link = "https://lego.domain.com/v1/entities/1234/records?page_size=50&next_token=abcd&sort_by=bo_updated_at;DESC"
      res_data = { records: ([{ data: ({ local_entity.fields.first.name => Faker::Lorem.characters(number: 10) }) }]), next_page_link: next_page_link }
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow_any_instance_of(Itil::BusinessObjectsController).to receive(:fetch_lego_records).and_return(res_data)
      stub_public_api
      get :filter_records, params: controller_params({ id: dummy_bo.id, query: ("#{local_entity.fields.first.name} : '#{Faker::Lorem.characters(number: 10)}'") }, false)[:params]
      expect(response.headers["Link"].present?).to(eq(true))
      expect(response.headers["Link"].match(/<.*>; rel="next"/)).to be_truthy
      dummy_bo.delete

    end
    it "filter records with invalid query" do
      allow_any_instance_of(Itil::BusinessObjectsController).to receive(:load_entity).and_return(create_entity_with_autocomplete_and_section)
      dummy_bo = create_business_object
      random_string = Faker::Lorem.characters(number: 5)
      get :filter_records, params: controller_params({ id: dummy_bo.id, query: ("#{random_string} : 'High'") }, false)[:params]
      assert_response(400)
      expect(response.body.match(Regexp.new(random_string))).to be_truthy
      dummy_bo.delete

    end

    context 'itam reader fields' do

      before do
        stub_private_api
      end

      context 'when itam_powered_from_d42 flag is disabled' do

        before_all do
          additional_settings_flags = @account.account_additional_settings_from_cache.flags
          additional_settings_flags.delete(:itam_powered_from_device42)
          @account.account_additional_settings.update(flags: additional_settings_flags)
        end

        it 'should render 403 when flag is disabled' do
          get :inventory_asset_fields, params: controller_params({})[:params]
          assert_response(403)
        end

      end

      context 'when itam_powered_from_d42 flag is enabled' do

        before_all do
          additional_settings_flags = @account.account_additional_settings_from_cache.flags
          @account.account_additional_settings.update(flags: additional_settings_flags.merge({ itam_powered_from_device42: true }))
        end

        it 'should return inventory_asset fields' do
          stub_fields_response('asset', stubbed_asset_fields_from_itam)
          get :inventory_asset_fields, params: controller_params({})[:params]
          actual_response = parse_response(response.body)
          assert_response(200)
          assert_reader_fields(JSON.parse(expected_asset_reader_fields.to_json), actual_response['fields'])
        end

        it 'should return inventory_device fields' do
          stub_fields_response('device', stubbed_device_fields_from_itam)
          get :inventory_device_fields, params: controller_params({})[:params]
          actual_response = parse_response(response.body)
          assert_response(200)
          assert_reader_fields(JSON.parse(expected_device_reader_fields.to_json), actual_response['fields'])
        end

        it 'should return inventory_resource fields' do
          stub_fields_response('resource', stubbed_resource_fields_from_itam)
          get :inventory_resource_fields, params: controller_params({})[:params]
          actual_response = parse_response(response.body)
          assert_response(200)
          assert_reader_fields(JSON.parse(expected_resource_reader_fields.to_json), actual_response['fields'])
        end

      end

    end
  end
end
