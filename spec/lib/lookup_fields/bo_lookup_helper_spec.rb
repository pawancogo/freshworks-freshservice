# frozen_string_literal: true
require 'spec_helper'

RSpec.describe LookupFields::BoLookupHelper do
  include Catalog::ItemHelper
  include Itil::BoLegoHelper
  include Ticket::TicketFieldsSpecHelper
  include ContactFieldsHelper
  include TicketHelper
  include EmployeeOnboardingHelper
  include WorkspaceHelper

  context 'Business object lookup helper' do
    before(:each) do
      @test_instance = Object.new.extend(LookupFields::BoLookupHelper)
      @account = Account.current
      create_nested_field_ticket({labels: %w(custom_parent custom_sub_child custom_item_child)})
      cus_tkt_field = create_dropdown_field({field_alias: "custom_dropdown", choices: ['Get Smart', 'Pursuit of Happiness', 'Armaggedon']}) # missing key - Armaggedon
      field_choices = cus_tkt_field.picklist_values.pluck(:display_id)
      @req_drop_field = create_contact_field(cf_params({ type: 'dropdown', field_type: 'custom_dropdown', label: 'sample_dropdown', custom_field_choices_attributes:
                                               [ { 'value': 'choice1', 'position': 1, '_destroy': 0 },
                                                 { 'value': 'choice2', 'position': 2, '_destroy': 0 },
                                                 { 'value': 'choice3', 'position': 3, '_destroy': 0 },
                                                 { 'value': 'choice4', 'position': 4, '_destroy': 0 }] }))
      Account.current.contact_form.clear_contact_fields_cache
      create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{cus_tkt_field.name}" => field_choices[0] } }, @group)
      @bo, @local_entity, @lego_entity_records = create_test_bo
      @bo_id = @bo.id
      allow(@test_instance).to receive(:load_bo).and_return(@local_entity)
      allow(@test_instance).to receive(:load_entity).and_return(@local_entity)
      allow(@test_instance).to receive(:fetch_paginated_lego_records).and_return(@lego_entity_records)
      allow(@test_instance).to receive(:fetch_multiple_lego_records).and_return(@lego_entity_records)
      allow(@test_instance).to receive(:search_lego_records_by_cond).and_return(@lego_entity_records)
      allow(@test_instance).to receive(:load_records_by_lego_display_id).and_return(@lego_entity_records)
    end

    it 'should business object lookup value' do
      bo_hash = {@bo_id => {'field_1' => 1}}
      response = @test_instance.safe_send(:bo_values, bo_hash)
      expect(response.dig('field_1', :value)).to eql('identity_field_text')
    end

    it 'should return empty hash in business object lookup value' do
      bo_hash = {@bo_id => {'from' => Va::WfAutomationDefinition::BLANK_VALUE}}
      response = @test_instance.safe_send(:bo_values, bo_hash)
      expect(response).to eql({})
    end

    it 'should business object lookup value if temp flag is enabled' do
      Account.current.enable_co_lookup_filtering!
      bo_hash = {@bo_id => {'field_1' => 1}}
      response = @test_instance.safe_send(:bo_values, bo_hash)
      expect(response.dig('field_1', :value)).to eql('identity_field_text')
    ensure
      Account.current.clear_co_lookup_filtering!
    end

    it 'should business object lookup value if temp flag is enabled - case 1' do
      Account.current.enable_co_lookup_filtering!
      Account.current.enable_co_lookup_field_type!
      bo_hash = {@bo_id => {'field_1' => 1}}
      response = @test_instance.safe_send(:bo_values, bo_hash)
      expect(response.dig('field_1', :value)).to eql('identity_field_text')
    ensure
      Account.current.clear_co_lookup_filtering!
      Account.current.clear_co_lookup_field_type!
    end

    it 'should business object lookup value if temp flag is enabled - case 2' do
      Account.current.enable_co_lookup_field_type!
      bo_hash = {@bo_id => {'field_1' => 1}}
      response = @test_instance.safe_send(:bo_values, bo_hash)
      expect(response.dig('field_1', :value)).to eql('identity_field_text')
    ensure
      Account.current.clear_co_lookup_field_type!
    end

    it 'should handle business object lookup value as array' do
      bo_hash = {@bo_id => {'field_1' => [1]}}
      response = @test_instance.safe_send(:bo_values, bo_hash)
      expect(response.dig('field_1').first[:value]).to eql('identity_field_text')
    end

    it 'should business object lookup fetch reader' do
      allow(@test_instance).to receive(:custom_object).and_return([])
      response = @test_instance.safe_send(:fetch_co_choices, {'bo_id' => @bo_id}, {}, {}, nil, 'catalog_item')
      expect(response).to be_empty
    end

    it 'should business object lookup fetch reader for eob with actor' do
      allow(@test_instance).to receive(:custom_object).and_return([])
      delete_all_actors_with_forms
      create_v2_fields_and_actors
      response = @test_instance.safe_send(:fetch_co_choices, {'bo_id' => @bo_id}, {}, {}, 1, 'employee_onboarding')
      expect(response).to be_empty
    end

    it 'should business object lookup fetch reader for eob' do
      allow(@test_instance).to receive(:custom_object).and_return([])
      response = @test_instance.safe_send(:fetch_co_choices, {'bo_id' => @bo_id}, {}, {}, nil, 'employee_onboarding')
      expect(response).to be_empty
    end

    it 'should business object lookup search reader' do
      allow(Lego::LegoRecord).to receive(:search).and_return(@lego_entity_records)
      response = @test_instance.safe_send(:fetch_co_choices, {'bo_id' => @bo_id}, {}, {}, nil, 'catalog_item', 'identity')
      expect(response.length).to eq(2)
    end

    it '#fetch_co_choices should silently handle exceptions' do
      allow(@test_instance).to receive(:custom_object).and_return('invalid_value')
      response = @test_instance.safe_send(:fetch_co_choices, {'bo_id' => @bo_id}, {}, {}, nil, 'catalog_item', 'dummy')
      expect(response).to eq([])
    end

    it 'should correctly store lego_entity_data in the map for the BO' do
      # Test that custom_object stores lego_entity_data in the lego_entity_data_map
      lego_entity_data_map = {}
      field_options = {'bo_id' => @bo_id}
      condition = []
      field_values = {}

      # Call custom_object with the map
      @test_instance.safe_send(:custom_object, field_options, condition, field_values, '', lego_entity_data_map)

      # Verify that the map now contains the entity data for this BO
      expect(lego_entity_data_map).to have_key(@bo_id)
      expect(lego_entity_data_map[@bo_id]).to eq(@local_entity)
      expect(lego_entity_data_map[@bo_id].form_options.dig('fs_identity_fields')).to eq('identity')
    end

    it 'should maintain separate lego_entity_data for multiple BOs to prevent overwrites' do
      # Create a second Business Object
      second_bo_data = dummy_lego_entity_data(
        form_options: {
          'fs_identity_fields' => 'city_name',
          'unique_attributes' => 'city_name'
        }
      )
      second_bo = create_business_object(second_bo_data)
      second_bo_id = second_bo.id

      # Create entity for second BO
      city_identity_field = dummy_entity_field_data(name: 'city_name', label: 'City', type: 'TEXT', position: 1)
      city_display_id_field = dummy_entity_field_data(name: 'bo_display_id', label: 'Record ID', type: 'NUMBER', position: 2)
      second_bo_data['fields'] = [city_identity_field, city_display_id_field]
      second_local_entity = Lego::LegoEntity.new(second_bo_data)

      # Create mock records for second BO
      second_lego_records_data = [
        dummy_entity_records_data(
          entity_id: second_bo_data['id'],
          id: 1,
          data: { 'bo_display_id' => 1, 'city_name' => 'San Francisco' }
        )
      ]
      second_lego_entity_records = LegoRecords.new(
        { records: second_lego_records_data },
        Lego::LegoRecord,
        second_local_entity.id.to_i
      )

      # Mock field_hash method to return appropriate values for each BO
      # field_hash returns: [lego_field_hash, field_hash, lego_entity_id, lego_entity]
      first_field_hash = { 'bo_display_id' => 1, 'identity' => 0 }
      second_field_hash = { 'bo_display_id' => 1, 'city_name' => 0 }

      allow(@test_instance).to receive(:field_hash).with(@bo_id).and_return([{}, first_field_hash, @bo.lego_entity_id, @local_entity])
      allow(@test_instance).to receive(:field_hash).with(second_bo_id).and_return([{}, second_field_hash, second_bo.lego_entity_id, second_local_entity])
      allow(@test_instance).to receive(:fetch_paginated_lego_records).and_return(@lego_entity_records, second_lego_entity_records)

      # Create a shared map
      lego_entity_data_map = {}

      # Call custom_object for first BO
      first_field_options = {'bo_id' => @bo_id}
      @test_instance.safe_send(:custom_object, first_field_options, [], {}, '', lego_entity_data_map)

      # Call custom_object for second BO (this would have overwritten @lego_entity_data in the old implementation)
      second_field_options = {'bo_id' => second_bo_id}
      @test_instance.safe_send(:custom_object, second_field_options, [], {}, '', lego_entity_data_map)

      # Verify that both BOs have their own entity data in the map
      expect(lego_entity_data_map).to have_key(@bo_id)
      expect(lego_entity_data_map).to have_key(second_bo_id)

      # Verify first BO's identity field is still correct (not overwritten)
      expect(lego_entity_data_map[@bo_id].form_options.dig('fs_identity_fields')).to eq('identity')

      # Verify second BO's identity field is correct
      expect(lego_entity_data_map[second_bo_id].form_options.dig('fs_identity_fields')).to eq('city_name')

      # Verify they are different objects
      expect(lego_entity_data_map[@bo_id]).not_to eq(lego_entity_data_map[second_bo_id])

      # Clean up
      second_bo.delete
    end

    it 'should business object lookup multiselect value' do
      values = [1]
      allow(@test_instance).to receive(:bo_value).and_return('identity_field_text')
      response = @test_instance.safe_send(:bo_source_values, @bo_id, values)
      expect(response[0][1]).to eql('identity_field_text')
    end

    it 'should get query values for item fields' do
      condition = {parent_value: 'item_fields', value: 'field_1'}
      field_values = {'field_1' => '1'}
      service_item = create_service_item(Account.current.catalog_categories.first.id)
      @test_instance.instance_variable_set(:@service_item, service_item)
      @test_instance.instance_variable_set(:@form_fields, service_item.fs_visible_fields)
      response = @test_instance.safe_send(:query_value, condition, field_values, 2)
      expect(response[0]).to eql('1')
      service_item.destroy
    end

    it 'should get query values for contact fields' do
      Account.current.users.first.make_current
      condition = {parent_value: 'current_user', value: 'name'}
      response = @test_instance.safe_send(:query_value, condition, {}, 'NUMBER')
      expect(response).to eql(Account.current.users.first.id)
    end

    it 'should get query values for contact fields 2' do
      Account.current.users.first.make_current
      cf = create_contact_field(cf_params(type: 'text', field_type: 'custom_dropdown', label: 'sample_dropdown', editable_in_signup: 'true'))
      allow(User).to receive(:cf_sample_dropdown).and_return(cf)
      condition = {parent_value: 'current_user', value: cf.name, field_type: 'custom_dropdown'}
      response = @test_instance.safe_send(:query_value, condition, {}, 2)
      expect(response).to be(nil)
    end

    it 'should get query values for nested fields' do
      field_hash = {'category' => ['category_1']}
      condition = {name: 'category', operator: 'is', field_type: 'default_category', value: '39', rule_type: 'nested_rule', nested_rules: [{name: 'sub_category', value: '40', column_name: 'sub_category'}]}
      response = @test_instance.safe_send(:co_filter_query, condition, {}, field_hash, {})
      expect(response.dig('category_1')).to eql('39')
    end

    it 'should get query values for resolve nested fields' do
      field_hash = {'category_1' => 'category 1', 'sub_category' => 'subcategory 1'}
      service_item = create_service_item_with_custom_nested_fields(Account.current.catalog_categories.last.id)
      @test_instance.instance_variable_set(:@service_item, service_item)
      allow(@test_instance).to receive(:catalog_item_field).and_return(service_item.fields.last)
      condition = {name: 'category', operator: 'is', field_type: 'default_category', value: 'category_1', rule_type: 'nested_rule', nested_rules: [{name: 'sub_category', value: '40', column_name: 'sub_category'}]}
      response = @test_instance.safe_send(:resolve_nested_values, condition, field_hash)
      service_item.destroy
      id = service_item.fields.last.choices.first.id
      expect(response.dig(:value)).to eql(id)
    end

    it 'should get query field for fields' do
      service_item = create_service_item_with_custom_nested_fields(Account.current.catalog_categories.last.id)
      @test_instance.instance_variable_set(:@service_item, service_item)
      @test_instance.instance_variable_set(:@form_fields, service_item.fs_visible_fields)
      response = @test_instance.safe_send(:catalog_item_field, Faker::Lorem.sentence(word_count: 2))
      expect(response).to be(nil)
      service_item.destroy
    end

    it 'should get query values for resolve dropdown fields' do
      service_item = create_service_item_with_custom_dropdown_fields(Account.current.catalog_categories.last.id)
      @test_instance.instance_variable_set(:@service_item, service_item)
      @test_instance.instance_variable_set(:@form_fields, service_item.fs_visible_fields)
      response = @test_instance.safe_send(:catalog_item_field, service_item.fs_visible_fields.last.name)
      expect(response.name).to eql(service_item.fs_visible_fields.last.name)
      service_item.destroy
    end

    it 'should get query values for resolve dropdown section fields' do
      service_item = create_service_item_with_one_dynamic_section(Account.current.catalog_categories.last.id)
      @test_instance.instance_variable_set(:@service_item, service_item)
      @test_instance.instance_variable_set(:@form_fields, service_item.fs_visible_fields)
      response = @test_instance.safe_send(:catalog_item_field, service_item.fs_visible_fields.last.name)
      expect(response.name).to eql(service_item.fs_visible_fields.last.name)
      service_item.destroy
    end

    it 'should get query values for resolve custom dropdown fields' do
      service_item = create_service_item_with_custom_dropdown_fields(Account.current.catalog_categories.last.id)
      @test_instance.instance_variable_set(:@service_item, service_item)
      @test_instance.instance_variable_set(:@form_fields, service_item.fs_visible_fields)
      values = service_item.fs_visible_fields.last.choices.first.value
      field_name = service_item.fs_visible_fields.last.name
      condition = {parent_value: 'item_fields', value: field_name, field_type: 'custom_dropdown'}
      response = @test_instance.safe_send(:catalog_field_value, field_name, [values], condition, 2)
      id = service_item.fs_visible_fields.last.choices.first.id
      expect(response.first).to eql(id)
      service_item.destroy
    end

    it 'should not get query values for resolve custom dropdown fields' do
      service_item = create_service_item_with_custom_dropdown_fields(Account.current.catalog_categories.last.id)
      @test_instance.instance_variable_set(:@service_item, service_item)
      @test_instance.instance_variable_set(:@form_fields, service_item.fs_visible_fields)
      field_name = service_item.fs_visible_fields.last.name
      allow_any_instance_of(Catalog::ItemFormField).to receive(:choices).and_return(nil)
      condition = { parent_value: 'item_fields', value: field_name, field_type: 'custom_dropdown' }
      response = @test_instance.safe_send(:catalog_field_value, field_name, ['abc'], condition, 2)
      expect(response.first).to be(nil)
      service_item.destroy
    end

    it 'should get query values for resolve non custom dropdown fields' do
      service_item = create_service_item_with_custom_dropdown_fields(Account.current.catalog_categories.last.id)
      @test_instance.instance_variable_set(:@service_item, service_item)
      @test_instance.instance_variable_set(:@form_fields, service_item.fs_visible_fields)
      field_name = service_item.fs_visible_fields.last.name
      condition = { parent_value: 'item_fields', value: field_name, field_type: 'custom_dropdown' }
      response = @test_instance.safe_send(:catalog_field_value, field_name, ['abc'], condition, 2)
      expect(response.first).to be(nil)
      service_item.destroy
    end

    it 'should get query values for resolve non custom dropdown fields' do
      service_item = create_service_item_with_custom_dropdown_fields(Account.current.catalog_categories.last.id)
      @test_instance.instance_variable_set(:@service_item, service_item)
      @test_instance.instance_variable_set(:@form_fields, service_item.fs_visible_fields)
      field_name = service_item.fs_visible_fields.last.name
      allow(@test_instance).to receive(:catalog_item_field).and_return(nil)
      condition = { parent_value: 'item_fields', value: field_name, field_type: 'custom_dropdown' }
      response = @test_instance.safe_send(:catalog_field_value, field_name, ['abc'], condition, 2)
      expect(response.first).to be(nil)
      service_item.destroy
    end

    it 'should get query values for date fields' do
      field_hash = {'date' => 'DATE'}
      condition = {name: 'date', operator: 'is', value: '12-1-1000'}
      allow(@test_instance).to receive(:set_lego_query_context).and_return(true)
      allow(@test_instance).to receive(:lego_query_for_date_and_date_time_field).and_return({})
      @test_instance.safe_send(:co_filter_query, condition, {}, field_hash, {})
    end

    it '#validate_bo_lookup should validate BO lookup value' do
      response = @test_instance.safe_send(:validate_bo_lookup, '1', [1])
      expect(response).to be(true)
    end

    it '#validate_bo_lookup should validate multiselect BO lookup value' do
      response = @test_instance.safe_send(:validate_bo_lookup, '1,2', [1, 2])
      expect(response).to be(true)
    end

    it '#validate_bo_lookup should validate incorrect BO lookup value' do
      response = @test_instance.safe_send(:validate_bo_lookup, '2', [])
      expect(response).to be(false)
    end

    it '#validate_bo_lookup should validate incorrect multiselect BO lookup value' do
      response = @test_instance.safe_send(:validate_bo_lookup, '1,2', [1])
      expect(response).to be(false)
    end

    describe 'ticket lookup fields' do

      before do
        allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)
      end

      it 'should business object lookup search for ticket module' do
        response = @test_instance.safe_send(:fetch_co_choices, {'bo_id' => @bo_id}, {}, {}, nil, 'ticket', 'identity')
        expect(response.length).to eq(2)
      end

      it 'should invalid business object lookup search for ticket module' do
        response = @test_instance.safe_send(:fetch_co_choices, {'bo_id' => Faker::Number.number(digits: 3).to_i}, {}, {}, nil, 'ticket', 'identity')
        expect(response).to be_empty
      end

      it 'should get query values for resolve ticket dropdown fields' do
        @test_instance.instance_variable_set(:@form_fields, @account.all_ticket_fields)
        response = @test_instance.safe_send(:catalog_item_field, @account.all_ticket_fields.last.name)
        expect(response.name).to eql(@account.all_ticket_fields.last.name)
      end

      it 'should get query values for ticket custom dropdown fields' do
        dropdown_field = create_dropdown_field
        values = dropdown_field.picklist_values.first.value
        field_name = dropdown_field.name
        condition = { parent_value: 'ticket_fields', value: field_name, field_type: 'custom_dropdown' }
        response = @test_instance.safe_send(:form_field_value, dropdown_field, [values], condition, 2)
        expect(response.first).to eql(dropdown_field.picklist_values.first.display_id)
        dropdown_field.destroy
      end

      it 'should not get query values for invalid ticket custom dropdown fields' do
        dropdown_field = create_dropdown_field
        values = dropdown_field.picklist_values.first.value
        condition = { parent_value: 'ticket_fields', value: dropdown_field, field_type: 'custom_dropdown' }
        response = @test_instance.safe_send(:form_field_value, nil, [values], condition, 2)
        dropdown_field.destroy
        expect(response.first).to eql(values)
      end

      it 'should not get query values for invalid ticket custom dropdown field values' do
        dropdown_field = create_dropdown_field
        values = Faker::Lorem.characters(number: 5)
        condition = { parent_value: 'ticket_fields', value: dropdown_field, field_type: 'custom_dropdown' }
        response = @test_instance.safe_send(:form_field_value, dropdown_field, [values], condition, 2)
        dropdown_field.destroy
        expect(response.first).to be(nil)
      end

      it 'should get query values for ticket multiselect fields' do
        multi_select_field = create_multiselect_dropdown_field
        condition = { parent_value: 'ticket_fields', value: multi_select_field.name }
        field_values = { multi_select_field.name => multi_select_field.picklist_values.map(&:id) }
        @test_instance.instance_variable_set(:@form_fields, @account.all_ticket_fields)
        response = @test_instance.safe_send(:query_value, condition, field_values, 2)
        expect(response[0]).to eql(multi_select_field.picklist_values.map(&:id)[0])
        multi_select_field.destroy
      end

      it 'should get query values for ticket default dropdown fields' do
        priorty_hash = TicketConstants::PRIORITY_NAMES_BY_KEY
        priorty_field = @account.ticket_fields.select { |field| field.name == 'priority' }.last
        condition = { parent_value: 'ticket_fields', value: 'priority' }
        response = @test_instance.safe_send(:form_field_value, priorty_field, [priorty_hash.keys[0]], condition, 'TEXT')
        expect(response).to eql(priorty_hash.values[0])
      end

      it 'should get query values for ticket default department fields' do
        department_field = @account.ticket_fields.select { |field| field.name == 'department' }.last
        condition = { parent_value: 'ticket_fields', value: 'department_id' }
        response = @test_instance.safe_send(:form_field_value, department_field, [@account.departments.first.id], condition, 'TEXT')
        invalid_response = @test_instance.safe_send(:form_field_value, department_field, [Faker::Number.number(digits: 5).to_i], condition, 'TEXT')
        expect(response).to eql(@account.departments.first.name)
        expect(invalid_response).to be(nil)
      end

      it 'should get query values for ticket default fields' do
        subject_field = @account.ticket_fields.detect { |field| field.name == 'subject' }
        condition = { parent_value: 'ticket_fields', value: 'subject' }
        response = @test_instance.safe_send(:form_field_value, subject_field, 'subject text', condition, 'TEXT')
        expect(response).to eql('subject text')
      end

      it 'should get query values for ticket default email field' do
        requester_field = @account.ticket_fields.detect { |field| field.name == 'requester' }
        condition = { parent_value: 'ticket_fields', value: 'email' }
        user_email = @account.user_emails.first
        allow(@test_instance).to receive(:parse_email).and_return({ email: user_email.email, name: user_email.user.name })
        response = @test_instance.safe_send(:form_field_value, requester_field, [user_email.email], condition, 1)
        expect(response).to eql(user_email.user_id)
      end

      it 'should get query values for ticket invalid email field' do
        requester_field = @account.ticket_fields.detect { |field| field.name == 'requester' }
        condition = { parent_value: 'ticket_fields', value: 'email' }
        allow(@test_instance).to receive(:parse_email).and_return({})
        response = @test_instance.safe_send(:form_field_value, requester_field, ['testemail@yopmail'], condition, 1)
        expect(response).to be(nil)
      end

      it 'should get query values for ticket email field' do
        requester_field = @account.ticket_fields.detect { |field| field.name == 'requester' }
        condition = { parent_value: 'ticket_fields', value: 'email' }
        user_email = @account.user_emails.first
        allow(@test_instance).to receive(:parse_email).and_return({ email: user_email.email, name: user_email.user.name })
        response = @test_instance.safe_send(:form_field_value, requester_field, [@account.user_emails.first.email], condition, 'TEXT')
        expect(response).to eql(@account.user_emails.first.email)
      end

      it 'should get query values for ticket default fields' do
        text_field = create_custom_text_field
        condition = { parent_value: 'ticket_fields', value: text_field.name }
        response = @test_instance.safe_send(:form_field_value, text_field, 'custom text', condition, 'TEXT')
        expect(response).to eql('custom text')
        text_field.destroy
      end

      it 'should get query values for ticket lookup fields' do
        lookup_field = create_ticket_lookup_field
        condition = { parent_value: 'ticket_fields', value: lookup_field.name }
        response = @test_instance.safe_send(:form_field_value, lookup_field, [@account.agents.last.user_id], condition, 'TEXT')
        expect(response.first).to eql(@account.agents.last.name)
        lookup_field.destroy
      end

      it 'should get query values for ticket multiselect fields' do
        multiselect_field = create_multiselect_dropdown_field
        condition = { parent_value: 'ticket_fields', value: multiselect_field.name }
        @test_instance.instance_variable_set(:@module_record, create_ticket)
        response = @test_instance.safe_send(:form_field_value, multiselect_field, [multiselect_field.picklist_values.first.display_id], condition, 'TEXT')
        expect(response.first).to eql(multiselect_field.picklist_values.first.value)
        multiselect_field.destroy
      end
    end

    describe 'lookup fields - after analytics migration' do

      it 'should resolve ticket lookup field values in condition for text' do
        allow_any_instance_of(Account).to receive(:co_lookup_field_type?).and_return(true)
        allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)
        lookup_field = create_ticket_lookup_field({ data_source: "bo_#{@bo.id}", bo_id: @bo.id })
        response = @test_instance.safe_send(:form_field_value, lookup_field, [1], {}, 'TEXT')
        expect(response.first).to eql(@lego_entity_records.data[0].data[:identity_value])
      end

      it 'should resolve ticket lookup field values in condition for dropdown' do
        allow_any_instance_of(Account).to receive(:co_lookup_field_type?).and_return(true)
        allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)
        lookup_field = create_ticket_lookup_field({ data_source: "bo_#{@bo.id}", bo_id: @bo.id })
        response = @test_instance.safe_send(:form_field_value, lookup_field, ['Incident'], {}, 2)
        expect(response.first).to eql('Incident')
      end

      it 'should resolve value for enum dropdown choices' do
        allow_any_instance_of(Account).to receive(:co_lookup_field_type?).and_return(true)
        conditions = [{ name: 'priority', value: 'priority', parent_value: 'ticket_fields'}, { name: 'text', value: 'text 1'}]
        filter = { 'priority' => ['1'] }
        @test_instance.safe_send(:change_dropdown_filter_query, conditions, filter , @local_entity)
        expect(filter['priority']).to eq(['Low'])
      end

      it 'should resolve value for enum dropdown choices for choices not present' do
        allow_any_instance_of(Account).to receive(:co_lookup_field_type?).and_return(true)
        conditions = [{ name: 'priority', value: 'priority', parent_value: 'ticket_fields'}, { name: 'text', value: 'text 1'}]
        filter = { 'priority' => ['9'] }
        @test_instance.safe_send(:change_dropdown_filter_query, conditions, filter , @local_entity)
        expect(filter['priority']).to eq([nil])
      end

      it 'should resolve value for enum dropdown choices for choices present for requester' do
        allow_any_instance_of(Account).to receive(:co_lookup_field_type?).and_return(true)
        choice_value = @req_drop_field.choices.first[:value]
        conditions = [{ name: @req_drop_field.name, value: choice_value, parent_value: 'requester'}]
        filter = { @req_drop_field.name.to_s => [choice_value] }
        @test_instance.safe_send(:change_dropdown_filter_query, conditions, filter , @local_entity)
        expect(filter[@req_drop_field.name.to_s]).to eq([choice_value])
      end

      it 'should resolve value for enum dropdown choices for choices not present for requester' do
        allow_any_instance_of(Account).to receive(:co_lookup_field_type?).and_return(true)
        choice_value = Faker::Lorem.word
        conditions = [{ name: @req_drop_field.name, value: choice_value, parent_value: 'requester'}]
        filter = { @req_drop_field.name.to_s => [choice_value] }
        @test_instance.safe_send(:change_dropdown_filter_query, conditions, filter , @local_entity)
        expect(filter[@req_drop_field.name.to_s]).to eq([nil])
      end

      it 'should resolve value for lookup records' do
        allow_any_instance_of(Account).to receive(:co_lookup_field_type?).and_return(true)
        conditions = [{ name: 'relationship_custom_object_lookup', value: 'lookup', parent_value: 'ticket_fields'}, { name: 'text', value: 'text 1'}]
        filter = { 'relationship_custom_object_lookup' => [1] }
        @test_instance.safe_send(:change_dropdown_filter_query, conditions, filter , @local_entity)
        result_ids = @lego_entity_records.data.map { |rec| rec.id }
        expect(filter['relationship_custom_object_lookup']).to eq(result_ids)
      end

      it 'should resolve value for lookup records for invalid records' do
        allow_any_instance_of(Account).to receive(:co_lookup_field_type?).and_return(true)
        conditions = [{ name: 'relationship_custom_object_lookup', value: 'lookup', parent_value: 'ticket_fields'}, { name: 'text', value: 'text 1'}]
        filter = { 'relationship_custom_object_lookup' => [1] }
        allow(@test_instance).to receive(:fetch_multiple_lego_records).and_return([])
        @test_instance.safe_send(:change_dropdown_filter_query, conditions, filter , @local_entity)
        expect(filter['relationship_custom_object_lookup']).to eq([1])
      end
    end
  end
  # rubocop:disable  Metrics/AbcSize
  # rubocop:disable Metrics/MethodLength
  def create_test_bo
    local_ent_data = dummy_lego_entity_data(
      form_options: {
        'fs_identity_fields' => 'identity',
        'unique_attributes' => 'name'
      }
    )
    dummy_bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = local_ent_data['id']
      business_object.title = local_ent_data['title']
      business_object.id_field = true
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.save
    end

    identity_field = dummy_entity_field_data(
    name: 'identity',
    label: 'identity',
    type: 'TEXT',
    position: 2
    )
    number_field = dummy_entity_field_data(
      name: 'bo_display_id',
      label: 'Record ID',
      type: 'NUMBER',
      position: 1
    )
    priorty_field = dummy_entity_field_data(
      name: 'priority',
      label: 'priority',
      type: 'DROPDOWN',
      position: 3,
      field_options: {
        'field_type' => '2',
        'field_id' => Account.current.ticket_fields.detect { |field| field.name.eql?('priority') }.id,
        'source_id' => '0'
      }
    )
    requester_drop_field = dummy_entity_field_data(
      name: @req_drop_field.name,
      label: @req_drop_field.name,
      type: 'DROPDOWN',
      position: 3,
      field_options: {
        'field_type' => '2',
        'field_id' => @req_drop_field.id,
        'source_id' => '4'
      }
    )
    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(
      identity_field,
      number_field,
      priorty_field,
      requester_drop_field
    )
    Itil::BusinessObject::BoConstants::LOOKUP_NAME_BY_ID.each do |id, name|
      lookup_field = dummy_entity_field_data(
        name: "#{name}_lookup",
        label: "#{name}_lookup",
        type: 'AUTO_COMPLETE',
        position: 2,
        field_options: {
          'custom_object_id' => dummy_bo.id.to_s,
          'field_type' => '1',
          'source_id' => id.to_s
        }
      )
      local_ent_data['fields'].push(lookup_field)
    end
    lookup_legoid_by_id = {}.tap { |h| Itil::BusinessObject::BoConstants::LOOKUP_SOURCE.each { |f| h[f[:id]] = f[:lego_id] } }
    Itil::BusinessObject::BoConstants::LOOKUP_NAME_BY_ID.each do |id, name|
      lookup_field = dummy_entity_field_data(
        name: "relationship_#{name}_lookup",
        label: "relationship_#{name}_lookup",
        type: 'RELATIONSHIP',
        position: 2,
        related_entity_id: (id == -1) ? dummy_bo.lego_entity_id : lookup_legoid_by_id[id],
        relationship_name: "relationship_#{name}_lookup",
        child_relationship_name: "inv_relationship_#{name}_lookup",
        field_options: {
          'custom_object_id' => dummy_bo.id.to_s,
          'field_type' => '1',
          'source_id' => id.to_s
        }
      )
      local_ent_data['fields'].push(lookup_field)
    end
    section_field = dummy_entity_field_data(
      name: 'category',
      label: 'category',
      type: 'AUTO_COMPLETE',
      position: 2,
      field_options: {
        'field_type' => '4',
        'source_id' => '0',
        'field_id' => '13'
      },
      choices: [
        {'id' => '4',
          'value' => 'choice_1'
        },
        {'id' => '2',
          'value' => 'choice_2'
        }
      ],
      fields: [
        dummy_entity_field_data(
          name: 'category_1',
          label: 'category_1',
          type: 'AUTO_COMPLETE',
          position: 2,
          field_options: {
            'field_type' => 1,
            'source_id' => '13'
          }
        )
      ]
    )
    local_ent_data['fields'].push(section_field)
    nested_field = dummy_entity_field_data(
      name: 'custom_parent',
      label: 'custom parent',
      type: 'AUTO_COMPLETE',
      position: 3,
      field_options: {
        'field_type' => '2',
        'source_id' => '0',
        'field_id' => "#{@account.ticket_fields.custom_fields.last.id}"
      },
      choices: [
        {'id' => '4',
          'value' => 'choice_1'
        },
        {'id' => '2',
          'value' => 'choice_2'
        }
      ],
      fields: [
        dummy_entity_field_data(
          name: 'custom_parent_1',
          label: 'custom parent 1',
          type: 'AUTO_COMPLETE',
          position: 3,
          field_options: {
            'field_type' => 1,
            'source_id' => "#{@account.ticket_fields.custom_fields.last.id}"
          }
        )
      ]
    )
    local_ent_data['fields'].push(nested_field)
    local_entity = Lego::LegoEntity.new(local_ent_data)
    lego_records_data = [
      dummy_entity_records_data(
        data: {
          'bo_display_id' => 1,
          'agent_lookup' => 1,
          'relationship_agent_lookup' => 1,
          'relationship_custom_object_lookup' => "14-1",
          'ticket_type' => 'Incident',
          'custom_parent' => "#{@account.ticket_fields.custom_fields.first.picklist_values.first.id}",
          'identity' => 'identity_field_text'
        }
      ),
      dummy_entity_records_data(
        data: {
          'bo_display_id' => 2,
          'agent_lookup' => 2,
          'relationship_agent_lookup' => 2,
          'relationship_custom_object_lookup' => "14-2",
          'ticket_type' => 'Service Request',
          'identity' => 'identity_field_text_2'
        }
      )
    ]
    lego_records_data[0]['id'] = '14-1'
    lego_entity_records = LegoRecords.new(
      { records: lego_records_data },
      Lego::LegoRecord,
      local_entity.id.to_i
    )
    [dummy_bo, local_entity, lego_entity_records]
  end
  # rubocop:enable  Metrics/AbcSize
  # rubocop:enable Metrics/MethodLength
end
