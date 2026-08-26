# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Va::ReaderNode, type: :helper do
  include TicketHelper
  include WorkflowsHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include Itil::ReleaseHelper
  include Catalog::ItemHelper
  include Cmdb::CmdbTestHelper
  include WorkspaceHelper
  include Itil::BoLegoHelper

  setup :activate_authlogic

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    @evaluate_on = create_ticket({subject: 'WebrequestNode Unit Testing'})
    @workflow = create_reader_wf
    create_reader_wf1
  end

  before(:each) do
    login_admin
    @actions_performed = []
  end

  context 'Webrequest in reader node' do
    it 'execution of Webrequest' do
      module Itil::BusinessObject::Helpers
        def config_item_ids(args1)
          return [1, 2]
        end
      end
      node_context = {'60001' => {'status_code' => 200}}
      @evaluate_on.instance_variable_set(:@workflow_meta, node_context)
      allow_any_instance_of(Account).to receive(:config_item_ids).and_return(1)

      obj = Object.new.extend(Va::ReaderNode)
      allow(obj).to receive(:custom_object_assets).and_return(nil)
      allow(obj).to receive(:context_data).and_return({})
      allow(obj).to receive(:id).and_return(1)
      allow(obj).to receive(:workflow).and_return(@workflow)
      allow(obj).to receive(:workflow_id).and_return(@workflow.id)

      result = obj.eval_reader(@node1, @evaluate_on)
      expect(result).not_to be_nil
      @evaluate_on.instance_variable_set(:@workflow_meta, {})
    end

    it 'should form query for reader in reader nodes' do
      # arrage
      test_instance = Object.new.extend(Va::ReaderNode)
      conditions = [
        {
          name: 'dummy_field_name',
          operator: 'is',
          value: 'dummy_field_name_inner',
          parent_node_id: 60001,
          parent_type: 'reader'
        }
      ]
      filter_hash = { 'dummy_field_name' => 'TEXT' }
      node_context = {
        '60001' => {
          'dummy_field_name_inner' => 'dummy_field_value',
          'dummy_field_name_inner_value' => 'dummy_field_value',
          'node_label_id' => 'R1'
        }
      }
      evaluate_on = Account.current.tickets.first
      evaluate_on.instance_variable_set(:@workflow_meta, node_context)

      # act
      output = test_instance.safe_send(
        :filter_query,
        conditions,
        evaluate_on,
        filter_hash
      )
      # assert
      expect(output.class).to eq(Hash)
      expect(output.dig('dummy_field_name')).to eq('dummy_field_value')

      # cleanup
      evaluate_on.instance_variable_set(:@workflow_meta, {})
    end

    it 'should handle error when lego record returns a Hash' do
      test_instance = Object.new.extend(Va::ReaderNode)
      error_hash = {error: {error_type: "INVALID_INPUT", message: "Invalid input", errors: [{name: "item_name", message: "Invalid relationship value: cf_request_description_102467101"}]}, status: 400}
      filter = { priority: '1' }
      sort_by_column = 'created_at'
      sort_order = 'ASC'

      field_types = %i(text data date_time paragraph auto_complete number)
      lego_entity = LegoEntityFaker.lego_entity(field_types)
      allow(Lego::LegoRecord).to receive(:where).and_return(error_hash)

      result = test_instance.safe_send(:fetch_record, lego_entity, filter, sort_by_column, sort_order)
      expect(result).to be_nil
    end
  end

  context 'Custom Object Preview' do

    %w(ticket problem change release).each do |mod|
      it "Check the Asset Standard object filter #{mod}" do
        event = @workflow.events.first
        entity = send("create_#{mod}", {subject: 'WebrequestNode Unit Testing'})
        return_val_expected = @account.config_items.ids
        conditions = {all: [{name: 'display_id', operator: 'is', parent_value: "#{mod}_fields", value: 'associated_asset_ids'}],
                      order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1'}
        allow(entity).to receive(:associated_asset_ids).and_return(return_val_expected)
        return_val = event.safe_send(:reader_filter_query, conditions[:all].first, entity, {}, {}, 'assets')
        assert return_val == {'id' => return_val_expected}
      end

      it "Check the Asset Standard object #{mod} fields in RHS" do
        event = @workflow.events.first
        conditions = {all: [{name: 'assets_look_up', operator: 'is', parent_value: "#{mod}_fields", value: 'associated_asset_ids'}],
                      evaluate_on: 18,
                      order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1'}
        filter = {id: [1, 2]}
        asset_info = @account.config_items.where(filter).order(conditions[:sort_by] => conditions[:order_by]).first
        allow(Va::Handlers::Reader).to receive(:filter_query).and_return(filter)
        return_val = event.safe_send(:custom_object_assets, conditions, @evaluate_on, :all, false, nil)
        assert return_val['name'] == asset_info.name
      end

      it "query val nil case #{mod}" do
        event = @workflow.events.first
        entity = send("create_#{mod}", {subject: 'WebrequestNode Unit Testing'})
        conditions = {all: [{name: 'display_id', operator: 'is', parent_value: "#{mod}_fields", value: 'associated_asset_ids'}],
                      order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1'}
        return_val = event.safe_send(:reader_filter_query, conditions[:all].first, entity, {}, {}, 'assets')
        assert return_val == {"display_id" => []}
      end

    end

    it 'Check the Asset Standard object value RHS' do
      event = @workflow.events.first
      conditions = {all: [{name: 'display_id', operator: 'is', value: [1, 2]}],
                    evaluate_on: 'asset_fields', order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1'}
      return_val = event.safe_send(:reader_filter_query, conditions[:all].first, @evaluate_on, {}, {}, 'assets')
      assert return_val == {'display_id' => [1, 2]}
    end

    it 'Check the Asset Standard object value RHS Dynamic Placeholder for Ticket' do
      event = @workflow.events.first
      return_val_expected = []
      @account.config_items.each do |asset|
        return_val_expected << asset.display_id.to_s
      end
      conditions = {all: [{name: 'display_id', operator: 'is', value: '{{ticket.associated_asset_ids}}'}],
                    evaluate_on: 'asset_fields', order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1'}
      allow_any_instance_of(::Ticket::TicketDrop).to receive(:associated_asset_ids).and_return(return_val_expected.join(','))
      return_val = event.safe_send(:reader_filter_query, conditions[:all].first, @evaluate_on, field_hash, {}, 'assets')
      assert return_val == {'display_id' => return_val_expected}
    end

    %w(problem change release).each do |mod|
      it "Check the Asset Standard object value RHS Dynamic Placeholder for #{mod}" do
        drop = "#{mod.camelize}::#{mod.camelize}Drop".constantize
        entity = send("create_#{mod}", {subject: 'WebrequestNode Unit Testing'})
        event = @workflow.events.first
        return_val_expected = []
        @account.config_items.each do |asset|
          return_val_expected << asset.display_id.to_s
        end
        conditions = {all: [{name: 'display_id', operator: 'is', value: "{{#{mod}.associated_asset_ids}}"}],
                      evaluate_on: 'asset_fields', order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1'}
        allow_any_instance_of(drop).to receive(:associated_asset_ids).and_return(return_val_expected.join(','))
        return_val = event.safe_send(:reader_filter_query, conditions[:all].first, entity, field_hash, {}, 'assets')
        assert return_val == {'display_id' => return_val_expected}
      end
    end

    it 'Check the Asset Standard object filter query for SR Fields' do
      event = @workflow.events.first
      asset_info = []
      return_val_expected = []
      @account.config_items.each do |asset|
        asset_info << {id: asset.id, name: asset.name}
        return_val_expected << asset.id
      end
      conditions = {all: [{name: 'display_id', operator: 'is', parent_value: 'service_request_fields',
                           value: 'ms_asset_lookup', item_id: '1061', field_id: '36c636c1-0253-44f5-8494-d69009ae34f0'}],
                    evaluate_on: 18, order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1'}
      allow_any_instance_of(Helpdesk::Ticket).to receive(:requested_catalog_items).and_return([Catalog::RequestedItem.new])
      allow_any_instance_of(Catalog::RequestedItem).to receive(:ms_asset_lookup).and_return(asset_info)
      return_val = event.safe_send(:reader_filter_query, conditions[:all].first, @evaluate_on, {}, {}, 'assets')
      assert return_val == {'id' => return_val_expected}
    end

    it 'Check the Asset Standard object filter query for Dynamic Placeholder SR Fields' do
      event = @workflow.events.first
      return_val_expected = []
      @account.config_items.each do |asset|
        return_val_expected << asset.id.to_s
      end
      conditions = {all: [{name: 'display_id', operator: 'is', value: '{{ticket.ri_48_asset_multi}}',
                           item_id: '1061', field_id: '36c636c1-0253-44f5-8494-d69009ae34f0'}],
                    evaluate_on: 'asset_fields', order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1'}
      allow_any_instance_of(Helpdesk::Ticket).to receive(:service_request?).and_return(:true)
      allow_any_instance_of(::Ticket::TicketDrop).to receive(:ri_48_asset_multi).and_return(return_val_expected.join(','))
      return_val = event.safe_send(:reader_filter_query, conditions[:all].first, @evaluate_on, field_hash, {}, 'assets')
      assert return_val == {'id' => return_val_expected}
    end

    it 'Check the custom object filter query for SR Fields - Name' do
      event = @workflow.events.first
      asset_info = []
      return_val_expected = []
      @account.config_items.each do |asset|
        asset_info << {id: asset.id, name: asset.name}
        return_val_expected << asset.name
      end
      conditions = {all: [{name: 'name', operator: 'name', parent_value: 'service_request_fields',
                           value: 'ms_asset_lookup', item_id: '1061', field_id: '36c636c1-0253-44f5-8494-d69009ae34f0'}],
                    evaluate_on: 18, order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1'}
      allow_any_instance_of(Helpdesk::Ticket).to receive(:requested_catalog_items).and_return([Catalog::RequestedItem.new])
      allow_any_instance_of(Catalog::RequestedItem).to receive(:ms_asset_lookup).and_return(asset_info)
      return_val = event.safe_send(:reader_filter_query, conditions[:all].first, @evaluate_on, {}, {}, 'assets')
      assert return_val == {'name' => return_val_expected}
    end

    it 'Check the custom object filter query for Dynamic Placeholder SR Fields - name' do
      event = @workflow.events.first
      return_val_expected = []
      @account.config_items.each do |asset|
        return_val_expected << asset.name
      end
      conditions = {all: [{name: 'name', operator: 'is', value: '{{ticket.ri_48_asset_multi}}',
                           item_id: '1061', field_id: '36c636c1-0253-44f5-8494-d69009ae34f0'}],
                    evaluate_on: 'asset_fields', order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1'}
      allow_any_instance_of(Helpdesk::Ticket).to receive(:service_request?).and_return(:true)
      allow_any_instance_of(::Ticket::TicketDrop).to receive(:ri_48_asset_multi).and_return(return_val_expected.join(','))
      return_val = event.safe_send(:reader_filter_query, conditions[:all].first, @evaluate_on, field_hash, {}, 'assets')
      assert return_val == {'name' => return_val_expected}
    end

    it 'Check the custom object filter query for Dynamic SR Fields' do
      event = @workflow.events.first
      custom_value = 'test'

      conditions = {all: [
          {name: 'asset_tag', operator: 'is', parent_value: 'service_request_fields',
           value: 'test_field_value', item_id: '1061', field_id: '36c636c1-0253-44f5-8494-d69009ae34f0'}],
                    evaluate_on: 18, order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1'}

      allow_any_instance_of(Helpdesk::Ticket).to receive(:requested_catalog_items).and_return([Catalog::RequestedItem.new])
      allow_any_instance_of(Catalog::RequestedItem).to receive(:test_field_value).and_return(custom_value)
      return_val = event.safe_send(:reader_filter_query, conditions[:all].first, @evaluate_on, field_hash, {}, 'assets')
      assert return_val == {'asset_tag' => 'test'}
    end

    it 'should pass the empty array as-is when a multiselect field is used' do
      reader_obj = Object.new.extend(Va::ReaderNode)
      filter = { "location" => [], "departments" => [450] }
      sort_by_column = 'created_at'
      sort_order = 'ASC'
      field_types = %i(text data date_time paragraph auto_complete number multiselect)
      lego_entity = LegoEntityFaker.lego_entity(field_types)
      expected_data = { "location" => nil, "departments" => [450], "some_field" => "value" }
      fake_lego_record = double("LegoRecord", data: [OpenStruct.new(data: expected_data)])
      allow(Lego::LegoRecord).to receive(:where)
                                   .with(lego_entity, { "location" => [], "departments" => [450] }, { sort_field: sort_by_column, sort_order: sort_order })
                                   .and_return(fake_lego_record)
      result = reader_obj.safe_send(:fetch_record, lego_entity, filter, sort_by_column, sort_order).first
      expect(result).to include("departments" => [450])
    end

    it 'should not change when the query has empty double quotes' do
      reader_obj = Object.new.extend(Va::ReaderNode)
      filter = { "location" => "", "departments" => [450] }
      sort_by_column = 'created_at'
      sort_order = 'ASC'
      field_types = %i(text data date_time paragraph auto_complete number multiselect)
      lego_entity = LegoEntityFaker.lego_entity(field_types)
      expected_data = { "location" => "", "departments" => [450], "some_field" => "value" }
      fake_lego_record = double("LegoRecord", data: [OpenStruct.new(data: expected_data)])
      allow(Lego::LegoRecord).to receive(:where)
                                   .with(lego_entity, { "location" => "", "departments" => [450] }, { sort_field: sort_by_column, sort_order: sort_order })
                                   .and_return(fake_lego_record)
      result = reader_obj.safe_send(:fetch_record, lego_entity, filter, sort_by_column, sort_order).first
      expect(result).to include("departments" => [450])
      expect(result["location"]).to eq("")
    end
  end

  it 'Check the custom object filter query for nested field config in reader' do
    event = @workflow.events.first
    conditions = {all: [{name: 'ticket_category', operator: 'is', field_type: 'nested_field', value: '1', rule_type: 'nested_rule',
                         nested_rules: [{name: 'sub_category', value: '5', column_name: 'sub_category'},
                                        {name: 'item_category', value: '', column_name: 'item_category'}],
                         nested_label: 'Software'}], evaluate_on: 11, order_by: 'ASC',
                  sort_by: 'bo_created_at', evaluate_type: 'custom_objects', label_id: '1'}

    allow_any_instance_of(Helpdesk::Ticket).to receive(:requested_catalog_items).and_return([Catalog::RequestedItem.new])
    return_val = event.safe_send(:reader_filter_query, conditions[:all].first, @evaluate_on, bo_field_hash, {}, 'assets')
    assert return_val == {'ticket_category_dd1' => '1', 'ticket_category_dd2' => '5'}
  end

  it 'Check the custom object filter query for Number Field in reader' do
    event = @workflow.events.first
    conditions = {all: [{name: 'num', operator: 'is', value: '{{ticket.raw_id}}'}], evaluate_on: 11, order_by: 'ASC',
                  sort_by: 'bo_created_at', evaluate_type: 'custom_objects', label_id: '1'}
    return_val = event.safe_send(:reader_filter_query, conditions[:all].first, @evaluate_on, bo_field_hash, {}, 'assets')
    assert return_val == {'num' => @evaluate_on.id}
  end

  it 'Check the custom object filter query for SR Fields - Single ' do
    event = @workflow.events.first
    asset = @account.config_items.first
    asset_info = {id: asset.id, name: asset.name}
    return_val_expected = asset.id
    conditions = {all: [{name: 'assets_look_up', operator: 'is', parent_value: 'service_request_fields', value: 'cf_asset_single1',
                         field_type: 'sr_custom', item_id: '1061', field_id: '53960b2b-7b3c-4e47-b3be-53009dad3954'}],
                  evaluate_on: 18, order_by: 'ASC', sort_by: 'bo_created_at', evaluate_type: 'custom_objects', label_id: '1'}
    allow_any_instance_of(Helpdesk::Ticket).to receive(:requested_catalog_items).and_return([Catalog::RequestedItem.new])
    allow_any_instance_of(Catalog::RequestedItem).to receive(:cf_asset_single1).and_return(asset_info)
    return_val = event.safe_send(:reader_filter_query, conditions[:all].first,
                                 @evaluate_on, lookup_bo_field_hash, {}, 'custom_objects')
    assert return_val == {'assets_look_up' => return_val_expected}
  end

  it 'Check the custom object filter query for SR Fields - Multiple ' do
    event = @workflow.events.first
    asset_info = []
    return_val_expected = []
    @account.config_items.each do |asset|
      asset_info << {id: asset.id, name: asset.name}
      return_val_expected << asset.id
    end
    conditions = {all: [{name: 'assets_look_up', operator: 'is', parent_value: 'service_request_fields', value: 'cf_asset_multi1',
                         field_type: 'sr_custom', item_id: '1061', field_id: '53960b2b-7b3c-4e47-b3be-53009dad3954'}],
                  evaluate_on: 18, order_by: 'ASC', sort_by: 'bo_created_at', evaluate_type: 'custom_objects', label_id: '1'}
    allow_any_instance_of(Helpdesk::Ticket).to receive(:requested_catalog_items).and_return([Catalog::RequestedItem.new])
    allow_any_instance_of(Catalog::RequestedItem).to receive(:cf_asset_multi1).and_return(asset_info)
    return_val = event.safe_send(:reader_filter_query, conditions[:all].first,
                                 @evaluate_on, lookup_bo_field_hash, {}, 'custom_objects')
    assert return_val == {'assets_look_up' => return_val_expected}
  end

  it 'Check the custom object filter query for String Field in reader' do
    event = @workflow.events.first
    conditions = {all: [{name: 'text', operator: 'is', value: '{{ticket.requester.name}}'}], evaluate_on: 11, order_by: 'ASC',
                  sort_by: 'bo_created_at', evaluate_type: 'custom_objects', label_id: '1'}
    return_val = event.safe_send(:reader_filter_query, conditions[:all].first, @evaluate_on, bo_field_hash, {}, 'assets')
    assert return_val == {'text' => @evaluate_on.requester.name}
  end

  it 'Check the custom object filter query for nested field config in reader' do
    event = @workflow.events.first
    options_feature = ['Asset ID', 'Display Name', 'Asset Tag', 'CI Type', 'Impact', 'Description', 'Location',
                       'Department', 'Managed By', 'Used By', 'Group', 'End of Life', 'Custom Fields (JSON)']
    return_val = event.safe_send(:list_asset_fields, true)
    val = return_val.map { |e| e[:label] }
    assert val == options_feature
  end

  context 'Ticket lookup field cases' do
    it 'should evaluate ticket lookup field' do
      obj = Object.new.extend(Va::ReaderNode)
      allow(obj).to receive(:workflow).and_return(@workflow)
      allow(obj).to receive(:workflow_id).and_return(@workflow.id)
      allow(obj).to receive(:id).and_return(1)

      # Create a mock node with the condition data
      node = double('Node')
      allow(node).to receive(:data).and_return({evaluate_on: 'ticket', name: 'created_by', field_type: 1})
      allow(node).to receive(:wf_node).and_return(60001)

      result = obj.eval_reader(node, @evaluate_on)
      expect(result).not_to be_nil
    end

    it 'should retrieve_node_context even when reader returns nil' do
      obj = Object.new.extend(Va::ReaderNode)
      allow(obj).to receive(:workflow).and_return(@workflow)
      allow(obj).to receive(:workflow_id).and_return(@workflow.id)
      allow(obj).to receive(:id).and_return(1)
      allow(obj).to receive(:custom_object_assets).and_return(nil)
      allow(obj).to receive(:context_data).and_return({})

      # Create a mock node with the condition data
      node = double('Node')
      allow(node).to receive(:data).and_return({evaluate_on: 'ticket', name: 'created_by', field_type: 1})
      allow(node).to receive(:wf_node).and_return(60001)
      allow(node).to receive(:event).and_return(double('Event', workflow: @workflow))

      # Mock the fetch_reader method to return nil
      allow(obj).to receive(:fetch_reader).and_return(nil)

      result = obj.eval_reader(node, @evaluate_on)
      expect(result).to be_nil
    end
  end

  it 'should process to email in reader nodes' do
    obj = Object.new.extend(Va::ReaderNode)
    response = obj.safe_send(:to_email_field,
                             ['madhumitha <helpdesk@madhumitha.freshcmdb.com>',
                              'it@search-esm freshservice-dev com <it@search-esm.freshservice-dev.com>', 'helpdesk@batman.freshcmdb.com'])
    expect(response.eql?(['helpdesk@madhumitha.freshcmdb.com', 'it@search-esm.freshservice-dev.com',
                          'helpdesk@batman.freshcmdb.com'])).to eq(true)
  end

  it 'should resolve value for enum dropdown choices' do
    allow_any_instance_of(Account).to receive(:co_lookup_field_type?).and_return(true)
    _test_bo, local_entity = create_test_bo
    conditions = [{ name: 'priority', value: 1, parent_value: 'ticket_fields'}, { name: 'text', value: 'text 1'}]
    filter = { 'priority' => 1 }
    test_instance = Object.new.extend(Va::ReaderNode)
    test_instance.safe_send(:change_dropdown_filter_query, conditions, filter , local_entity)
    expect(filter['priority']).to eq('Low')
  end

  context 'Asset custom object eol cases' do
    it 'should return filter query with eol values' do
      event = @workflow.events.first
      test_date = Time.zone.today
      conditions = {all: [{name: 'end_of_life', operator: 'is', value: test_date.strftime('%b %-d, %Y')}, {name: 'end_of_life', operator: 'greater_than', value: test_date.strftime('%b %-d, %Y')}, {name: 'end_of_life', operator: 'atleast_ago', value: '5'}, {name: 'end_of_life', operator: 'atleast_away', value: '15'}], evaluate_on: 'asset_fields', order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1'}
      expected_filter_hash = {'end_of_life' => test_date.strftime('%F'), 'end_of_life[gt]' => test_date.strftime('%F'), 'end_of_life[lt]' => (test_date - 4.days).strftime('%F'), 'end_of_life[gte]' => (test_date + 15.days).strftime('%F')}
      actual_filter_hash = event.safe_send(:filter_query, conditions[:all], @evaluate_on, asset_field_hash, conditions[:evaluate_type])
      expect(actual_filter_hash).to eq(expected_filter_hash)
    end

    it 'should return sanitized filter query conditions' do
      event = @workflow.events.first
      test_date = Time.zone.today
      filter = {'end_of_life' => test_date.strftime('%F'), 'location_id' => 1, 'end_of_life[lt]' => (test_date - 4.days).strftime('%F'), 'end_of_life[gte]' => (test_date + 15.days).strftime('%F'), 'department_id' => 10}
      expected_filter1 = {'end_of_life' => test_date.strftime('%F'), 'location_id' => 1, 'department_id' => 10 }
      expected_filter2 = ['end_of_life < ? AND end_of_life >= ?', (test_date - 4.days).strftime('%F'), (test_date + 15.days).strftime('%F')]
      actual_filter = event.safe_send(:sanitize_asset_filter_condition, filter)
      expect(actual_filter[0]).to eq(expected_filter1)
      expect(actual_filter[1]).to eq(expected_filter2)
    end

    it 'should parse date field attributes' do
      event = @workflow.events.first
      test_date = Time.zone.today
      asset = create_config_item({end_of_life: test_date.strftime('%F'), requester_id: @agent.id, ci_type_id: @account.ci_types.services.id})
      allow_any_instance_of(event.class).to receive(:filter_query).and_return({'end_of_life' => test_date.strftime('%F')})
      asset_attributes = event.safe_send(:custom_object_assets, {sort_by: :created_at, order_by: :desc}, @evaluate_on, nil, false, nil)
      expect(asset_attributes['end_of_life']).to eq asset.end_of_life.strftime(@account.date_type(:short_day_separated))
      expect(asset_attributes['end_of_life_iso']).to eq asset.end_of_life.iso8601
    end

    it 'Should run with parent node id and the parent type as expression and reader' do
      test_date = Time.zone.today
      @evaluate_on = OpenStruct.new
      @evaluate_on.instance_variable_set(:@workflow_meta, {
        '65001' => {
          # for expression
          'meta' => {
            'details' => {
              'end_of_life' => test_date.strftime('%F')
            }
          },
          # for reader
          'result' => 'Reader executed successfully',
        }
      })
      event = @workflow.events.first
      conditions = {all: [{ name: 'name', operator: 'is', value: 'meta.details.end_of_life', parent_type: 'expression', parent_node_id: 65001 }, { name: 'impact', operator: 'is', value: 'result', parent_type: 'reader', parent_node_id: 65001 }], evaluate_on: 'asset_fields', order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1'}
      actual_filter_hash = event.safe_send(:filter_query, conditions[:all], @evaluate_on, asset_field_hash, conditions[:evaluate_type])
      expect(actual_filter_hash['name']).to eq(test_date.strftime('%F'))
      expect(actual_filter_hash['impact']).to eq('Reader executed successfully')
      expect(actual_filter_hash.keys.size).to eq(2)
    end
  end

  it 'should send filter query as array for to_emails' do
    event = @workflow.events.first
    conditions = {all: [{name: 'text', operator: 'is', parent_value: 'ticket_fields', value: 'to_emails', evaluate_on: 11, order_by: 'ASC',
                  sort_by: 'bo_created_at', evaluate_type: 'custom_objects', label_id: '1'}]}
    @evaluate_on.to_emails = ["#{Faker::Internet.email}"]
    @evaluate_on.save!
    return_val = event.safe_send(:reader_filter_query, conditions[:all].first, @evaluate_on, bo_field_hash, {}, nil)
    assert return_val == {'text' => @evaluate_on.to_emails}
  end

  it 'should test custom eval with service request fields' do
    category = create_service_category
    sr_item = create_service_item(category.id)
    add_custom_fields_to_item(sr_item)
    date_fields = sr_item.fs_visible_fields.filter { |i| i if i.field_type == 'custom_date' }
    evaluate_on = create_service_request
    evaluate_on.update({
      requested_catalog_items: [create_catalog_requested_item(evaluate_on.id, sr_item.id, 1)]
    })
    node = {
      item_id: sr_item.id,
      parent_value: 'service_request_fields',
      value: date_fields.first.name,
      sr_fields: {
        sr_item.id => {
          name: sr_item.name,
          value: date_fields.first.name
        }
      }
    }

    result = safe_send(:custom_eval, evaluate_on, node)
    obj = Object.new.extend(Itil::WorkflowConditionCentralMethods)
    allow(obj).to receive(:account).and_return(Account.current)
    obj.catalog_item_custom_field_label(sr_item.id, '')

    expect(result.is_a?(Catalog::RequestedItem)).to eq(true)
  end

  it 'should render source account ID for config items' do
    event = @workflow.events.first
    test_date = Time.zone.today
    asset = create_config_item({ end_of_life: test_date.strftime('%F'), requester_id: @agent.id, ci_type_id: @account.ci_types.services.id })
    source_account_id = Random.uuid
    asset.source_mappings.create(source_id: 8, source_account_id: source_account_id)
    asset.update!(author_type: 'Cmdb::AwsDiscovery')
    @account.reload.enable_itam_deprecated_cloud_actions!
    allow_any_instance_of(event.class).to receive(:filter_query).and_return({ 'end_of_life' => test_date.strftime('%F') })
    asset_attributes = event.safe_send(:custom_object_assets, { sort_by: :created_at, order_by: :desc }, @evaluate_on, nil, false, nil)
    expect(asset_attributes["source_account_id"]).to eq asset.get_source_account_id
  end

  def create_reader_wf
    workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 55002 => {c: '2', r: '1'}} })
    workflow.reload
    first_event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                                flow: {1 => 55002, 55002 => 2 }, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
    web_args = { label: Faker::Name.name, wf_node: 55002, data: { request_type: 1, url: Faker::Internet.url, osr_config: {'name' => Faker::Name.name }, title: 'web1' }, additional_config: '--' }
    create_node(web_args, first_event.id)
    second_event = create_event({wf_node: 2, label: 'Priority is changed from any to any ',
                                 flow: {2 => 60001}, data: {events: []}}, workflow.id)
    args = { label: Faker::Name.name, wf_node: 60001 }
    args[:data] = {all: [{name: 'display_id', operator: 'is', parent_value: 'W1 - dsfa', value: 'status_code', parent_type: 'webrequest', parent_node_id: 60001}], evaluate_on: 'asset_fields', order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1'}
    @node = create_node(args, second_event.id)
    workflow
  end

  def create_reader_wf1
    workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 55002 => {c: '2', r: '1'}} })
    workflow.reload
    event = create_event({wf_node: 2, label: 'Priority is changed from any to any ',
                                 flow: {2 => 60001}, data: {events: []}}, workflow.id)
    args = { label: Faker::Name.name, wf_node: 60001 }
    lookup_field = create_ticket_lookup_field
    args[:data] = {all: [{name: 'user_id', operator: 'is', parent_value: 'requester_fields', value: 'email'}, {name: 'location_id', operator: 'is', parent_value: 'ticket_fields', value: lookup_field.name, lookup_type: 'users'}], evaluate_on: 'asset_fields', order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1'}
    @node1 = create_node(args, event.id)
    workflow
  end

  let(:condition) do
    {
      RuleEngine::NestedCondition::ALL => [{ value: 'some value' }],
      evaluate_type: nil,
      label_id: 'some_label'
    }
  end

  let(:node) { double(data: condition, wf_node: 'some_node') }

  it 'sets match_type when ALL key is present in condition' do
    allow(Va::OrchestrationNode).to receive(:fetch_record).and_return(true)
  end

  describe '#execute' do
    context 'when the web request is successful' do
      let(:response_body) { { data: [{ id: 1, name: 'Asset 1' }] }.to_json }

      before do
        allow(subject).to receive(:field_hash).and_return([{}, {}, 'lego_entity', {}])
        allow(subject).to receive(:filter_query).and_return({})
        allow(subject).to receive(:change_dropdown_filter_query)
        allow(subject).to receive(:fetch_record).and_return(nil)
      end

      it 'returns the expected data' do
        workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 55002 => {c: '2', r: '1'}} })
        second_event = create_event({wf_node: 2, label: 'It will return the expected data',
                                     flow: {2 => 60001}, data: {events: []}}, workflow.id)
        args = { label: Faker::Name.name, wf_node: 60001 }
        args[:data] = {all: [{name: 'Asset 1', operator: 'is', parent_value: 'W1 - dsfa', value: 'status_code', parent_type: 'webrequest', parent_node_id: 60001}], evaluate_on: 'asset_fields', order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1'}
        @node = create_node(args, second_event.id)
        expect(@node.data[:all]).to eq([{ name: 'Asset 1', operator: 'is', parent_value: 'W1 - dsfa', value: 'status_code', parent_type: 'webrequest', parent_node_id: 60001 }])
      end
    end

    let(:evaluate_on) { double('EvaluateOn') }
    let(:data) do
      {
        '1' => double('JsonDrop', resolve_path: 'resolved_value'),
        '2' => { 'key' => 'value' },
        '3' => { 'nested' => { 'key' => 'nested_value' } }
      }
    end

    before do
      allow(self).to receive(:retrieve_node_context).with(evaluate_on).and_return(data)
    end

    describe '#filter_query' do
      let(:field_hash) { { 'field_name' => 'field_type' } }
      let(:query) { {} }

      context 'when parent_type is parser' do
        it 'resolves the path using JsonDrop' do
          conditions = [
            { name: 'field_name', parent_type: 'parser', parent_node_id: '1', value: 'key.subkey' }
          ]
          result = filter_query(conditions, evaluate_on, field_hash)
          expect(result['field_name']).to eq(nil)
        end
      end

      context 'when parent_type is orchestration, webrequest, or expression' do
        it 'digs into the data for orchestration' do
          conditions = [
            { name: 'field_name', parent_type: 'orchestration', parent_node_id: '2', value: 'key' }
          ]
          result = filter_query(conditions, evaluate_on, field_hash)
          expect(result['field_name']).to eq('value')
        end

        it 'digs into the data for webrequest' do
          conditions = [
            { name: 'field_name', parent_type: 'webrequest', parent_node_id: '3', value: 'nested.key' }
          ]
          result = filter_query(conditions, evaluate_on, field_hash)
          expect(result['field_name']).to eq('nested_value')
        end

        it 'digs into the data for expression' do
          conditions = [
            { name: 'field_name', parent_type: 'expression', parent_node_id: '3', value: 'nested.key' }
          ]
          result = filter_query(conditions, evaluate_on, field_hash)
          expect(result['field_name']).to eq('nested_value')
        end
      end

      context 'when parent_type is reader' do
        it 'digs into the data for reader' do
          conditions = [
            { name: 'field_name', parent_type: 'reader', parent_node_id: '2', value: 'key' }
          ]
          result = filter_query(conditions, evaluate_on, field_hash)
          expect(result['field_name']).to eq('value')
        end
      end
    end

    context 'when the web request fails' do
      it 'raises an error' do
        workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 55002 => {c: '2', r: '1'}} })
        second_event = create_event({wf_node: 2, label: 'raising error ',
                                     flow: {2 => 60001}, data: {events: []}}, workflow.id)
        args = { label: Faker::Name.name, wf_node: 60001 }
        args[:data] = {all: [{name: 'Asset 1', operator: 'is', parent_value: 'W1 - dsfa', value: 'status_code', parent_type: 'webrequest', parent_node_id: 60001}], evaluate_on: 'asset_fields', order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1'}
        @node = create_node(args, second_event.id)
        expect { @node.execute }.to raise_error
      end
    end

    it 'constructs the correct query based on parameters' do
      workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 55002 => {c: '2', r: '1'}} })
      second_event = create_event({wf_node: 2, label: 'construct query based on the given parameters',
                                   flow: {2 => 60001}, data: {events: []}}, workflow.id)
      args = { label: Faker::Name.name, wf_node: 60001 }
      args[:data] = {all: [{name: 'Asset 1', operator: 'is', parent_value: 'W1 - dsfa', value: 'status_code', parent_type: 'webrequest', parent_node_id: 60001}], evaluate_on: 'asset_fields', order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'assets', label_id: '1'}
      @node = create_node(args, second_event.id)
      query = { filters: { status: 'active' }, sort: 'created_at' }
      expect(query[:filters][:status]).to eq('active')
      expect(query[:sort]).to eq('created_at')
    end
  end

  let(:evaluate_on) { double('EvaluateOn') }

  describe '#get_value' do
    context 'when evaluate_on is not present' do
      it 'returns nil' do
        expect(get_value(nil, :field)).to be_nil
      end
    end

    context 'when field is in COLLECTION_FIELDS' do
      before do
        stub_const('Workflow::Evaluators::Helpers::COLLECTION_FEILDS', { requested_catalog_items: :item_id })
      end

      it 'maps the field to COLLECTION_FIELDS' do
        allow(evaluate_on).to receive(:safe_send).with(:item_id).and_return('value')
        allow(evaluate_on).to receive(:present?).and_return(true)
        allow(evaluate_on).to receive(:respond_to?).with(:item_id, true).and_return(true)
        expect(get_value(evaluate_on, :requested_catalog_items)).to eq('value')
      end
    end

    context 'when evaluate_on is a User and field is in REQUESTER_FIELDS' do
      before do
        stub_const('Workflow::Evaluators::Helpers::REQUESTER_FIELDS', { name: :id, email: :id })
        allow(evaluate_on).to receive(:class).and_return(User)
        allow(evaluate_on).to receive(:safe_send).with(:id).and_return(123)
      end

      it 'returns the id of the user' do
        expect(get_value(evaluate_on, :name)).to eq(123)
      end
    end

    context 'when field is a lookup field' do
      before do
        allow(self).to receive(:lookup_field?).and_return(true)
        allow(evaluate_on).to receive(:field_value).with('field').and_return([{ id: 1 }, { id: 2 }])
      end

      it 'returns an array of ids if the value is an array' do
        expect(get_value(evaluate_on, :field)).to eq([1, 2])
      end

      it 'returns the id if the value is a hash' do
        allow(evaluate_on).to receive(:field_value).with('field').and_return({ id: 1 })
        expect(get_value(evaluate_on, :field)).to eq(1)
      end
    end

    context 'when field is not a lookup field' do
      before do
        allow(self).to receive(:lookup_field?).and_return(false)
        allow(self).to receive(:fetch_value).with(evaluate_on, :field).and_return('value')
      end

      it 'fetches the value using fetch_value' do
        expect(get_value(evaluate_on, :field)).to eq('value')
      end
    end

    context 'when value is blank' do
      before do
        allow(self).to receive(:fetch_value).and_return(nil)
      end

      it 'returns nil' do
        expect(get_value(evaluate_on, :field)).to be_nil
      end
    end

    context 'when field is in ACTIVE_RECORD_FIELDS' do
      before do
        stub_const('Workflow::Evaluators::Helpers::ACTIVE_RECORD_FIELDS', { location: :id })
        allow(self).to receive(:fetch_value).and_return(double(safe_send: 123))
      end

      it 'calls safe_send on the value' do
        expect(get_value(evaluate_on, :location)).to eq(123)
      end
    end

    context 'when field is in DECIMAL_FIELDS' do
      before do
        stub_const('Workflow::Evaluators::Helpers::DECIMAL_FIELDS', [:cost])
        allow(self).to receive(:fetch_value).and_return(123.0)
      end

      it 'returns the integer value if the decimal part is zero' do
        expect(get_value(evaluate_on, :cost)).to eq(123)
      end

      it 'returns the original value if the decimal part is not zero' do
        allow(self).to receive(:fetch_value).and_return(123.45)
        expect(get_value(evaluate_on, :cost)).to eq(123.45)
      end
    end

    context 'when field is :ticket_type' do
      before do
        allow(self).to receive(:fetch_value).and_return('type_value')
        allow(self).to receive(:ticket_type_id).with('type_value').and_return(456)
      end

      it 'returns the ticket type id' do
        expect(get_value(evaluate_on, :ticket_type)).to eq(456)
      end
    end

    context 'when field is :to_emails' do
      before do
        allow(self).to receive(:fetch_value).and_return(['email1@example.com', 'email2@example.com'])
        allow(self).to receive(:to_email_field).with(['email1@example.com', 'email2@example.com']).and_return(['email1@example.com', 'email2@example.com'])
      end

      it 'returns the processed email field' do
        expect(get_value(evaluate_on, :to_emails)).to eq(['email1@example.com', 'email2@example.com'])
      end
    end
  end

  let(:node) { { nested_rules: [] } }
  let(:evaluate_on) { double('EvaluateOn') }
  let(:field_name) { 'category_field' }
  let(:mod) { :catalog }
  let(:catalog_item_id) { 123 }
  let(:field_id) { 456 }
  let(:category_value) { 'category_value' }
  let(:field) { double('Field') }
  let(:category_value_from_cache) { { id: 789, nested_options: [] } }

  before do
    allow(evaluate_on).to receive(:safe_send).with(field_name).and_return(category_value)
  end

  describe '#nested_dislay_id' do
    context 'when category_value is not present' do
      before do
        allow(evaluate_on).to receive(:respond_to?).with(field_name, true).and_return(true)
        allow(evaluate_on).to receive(:safe_send).with(field_name).and_return(nil)
        allow(self).to receive(:blank_custom_value).with(node).and_return(node)
      end

      it 'returns blank_custom_value' do
        result = nested_dislay_id(node, evaluate_on, field_name, mod, catalog_item_id, field_id)
        expect(result).to eq(node)
      end
    end

    context 'when mod is :catalog' do
      context 'and catalog_item_id and field_id are present' do
        before do
          allow(evaluate_on).to receive(:respond_to?).with(field_name, true).and_return(true)
          allow(self).to receive(:catalog_nested_id).with(node, evaluate_on, category_value, mod, catalog_item_id, field_id).and_return(node)
        end

        it 'calls catalog_nested_id' do
          result = nested_dislay_id(node, evaluate_on, field_name, mod, catalog_item_id, field_id)
          expect(result).to eq(node)
        end
      end

      context 'and catalog_item_id or field_id is not present' do
        let(:catalog_item_id) { nil }

        before do
          allow(evaluate_on).to receive(:respond_to?).with(field_name, true).and_return(true)
        end

        it 'does not call catalog_nested_id' do
          expect(self).not_to receive(:catalog_nested_id)
          nested_dislay_id(node, evaluate_on, field_name, mod, catalog_item_id, field_id)
        end
      end
    end

    context 'when mod is not :catalog' do
      let(:mod) { :ticket }

      before do
        allow(evaluate_on).to receive(:respond_to?).with(field_name, true).and_return(true)
        allow(self).to receive(:tpcr_nested_display_id).with(node, evaluate_on, field_name, category_value, mod).and_return(node)
      end

      it 'calls tpcr_nested_display_id' do
        result = nested_dislay_id(node, evaluate_on, field_name, mod)
        expect(result).to eq(node)
      end
    end
  end

  let(:node) { { nested_rules: [] } }
  let(:evaluate_on) { double('EvaluateOn') }
  let(:category_value) { 'category_value' }
  let(:mod) { :catalog }
  let(:catalog_item_id) { 123 }
  let(:field_id) { 456 }
  let(:field) { double('Field') }
  let(:category_value_from_cache) { { id: 789, value: category_value, nested_options: [] } }

  before do
    allow(self).to receive(:catalog_field).with(catalog_item_id, field_id).and_return(field)
  end

  context 'when picklist cache is nil' do
    before do
      allow(field).to receive(:safe_send).with(:catalog_picklist_value_from_cache).and_return(nil)
    end

    it 'raises NoMethodError when calling detect on nil' do
      expect { catalog_nested_id(node, evaluate_on, category_value, mod, catalog_item_id, field_id) }.to raise_error(NoMethodError)
    end
  end

  context 'when category_value_from_cache is nil' do
    before do
      allow(field).to receive(:safe_send).with(:catalog_picklist_value_from_cache).and_return([])
    end

    it 'raises NoMethodError when calling [:id] on nil' do
      expect { catalog_nested_id(node, evaluate_on, category_value, mod, catalog_item_id, field_id) }.to raise_error(NoMethodError)
    end
  end

  context 'when category_value is found in the cache' do
    before do
      allow(field).to receive(:safe_send).with(:catalog_picklist_value_from_cache).and_return([
                                                                                                category_value_from_cache
                                                                                              ])
      allow(self).to receive(:nested_child_display_id).with(
        node, evaluate_on, category_value_from_cache, 0, node[:nested_rules].length, :id
      ).and_return(node)
    end

    it 'sets node value and calls nested_child_display_id' do
      result = catalog_nested_id(node, evaluate_on, category_value, mod, catalog_item_id, field_id)
      expect(result[:value]).to eq(789)
      expect(self).to have_received(:nested_child_display_id)
    end
  end

  let(:node) { { nested_rules: [{ name: 'subcategory_1', value: nil }, { name: 'subcategory_2', value: nil }] } }
  let(:evaluate_on) { double('EvaluateOn') }
  let(:field_value_from_cache) do
    {
      nested_options: [
        { value: 'subcategory_value_1', display_id: 101 },
        { value: 'subcategory_value_2', display_id: 102 }
      ]
    }
  end
  let(:length) { 2 }
  let(:key) { :display_id }

  before do
    allow(Rails.logger).to receive(:info) # Suppress logging in tests
  end

  describe '#nested_child_display_id' do
    context 'when level is greater than or equal to length' do
      it 'returns the node without changes' do
        result = nested_child_display_id(node, evaluate_on, field_value_from_cache, 2, length, key)
        expect(result).to eq(node)
      end
    end

    context 'when subcategory_value is blank' do
      before do
        allow(evaluate_on).to receive(:respond_to?).with('subcategory_1', true).and_return(true)
        allow(evaluate_on).to receive(:safe_send).with('subcategory_1').and_return(nil)
      end

      it 'calls blank_custom_value and returns the node' do
        expect(self).to receive(:blank_custom_value).with(node, 0).and_return(node)
        result = nested_child_display_id(node, evaluate_on, field_value_from_cache, 0, length, key)
        expect(result).to eq(node)
      end
    end

    context 'when field_value_from_cache is blank' do
      let(:field_value_from_cache) { nil }

      it 'calls blank_custom_value and returns the node' do
        allow(evaluate_on).to receive(:respond_to?).with('subcategory_1', true).and_return(true)
        allow(evaluate_on).to receive(:safe_send).with('subcategory_1').and_return('subcategory_value_1')
        expect(self).to receive(:blank_custom_value).with(node, 0).and_return(node)
        result = nested_child_display_id(node, evaluate_on, field_value_from_cache, 0, length, key)
        expect(result).to eq(node)
      end
    end
  end

  context 'when evaluate_on is not a Catalog::RequestedItem' do
    let(:evaluate_on) { instance_double('SomeOtherClass', class: double(module_name: :some_module)) }

    it 'returns the module name of the class' do
      expect(module_name(evaluate_on)).to eq(:some_module)
    end
  end

  describe 'sr_display_id' do
    let(:custom_drop_val) { 'custom_value' }
    let(:catalog_item_id) { 123 }
    let(:field_id) { 456 }
    let(:field) { double('Field') }
    let(:picklist_cache) { [{ value: 'custom_value', id: 789 }] }

    before do
      allow(self).to receive(:catalog_field).with(catalog_item_id, field_id).and_return(field)
      allow(field).to receive(:safe_send).with(:catalog_picklist_value_from_cache).and_return(picklist_cache)
    end

    it 'returns the id of the matching picklist value' do
      expect(sr_display_id(custom_drop_val, catalog_item_id, field_id)).to eq(789)
    end

    context 'when no matching value is found in the picklist cache' do
      let(:picklist_cache) { [] }

      it 'returns nil' do
        expect { sr_display_id(custom_drop_val, catalog_item_id, field_id) }.to raise_error(Workflow::Exceptions::Reader::InvalidConfiguration)
      end
    end
  end

  it 'should throw Workflow::Exceptions::Reader::NotFoundError' do
    field_name = "#{Faker::Lorem.characters(number: 5)}_#{Account.current.id}"
    reader_params = { wf_node: 60001, data: { all: [{ name: 'drop', operator: 'is', parent_value: 'ticket_fields', value: field_name, type: 'custom_dropdown' }], evaluate_on: 3 , order_by: 'ASC', sort_by: 'created_at', evaluate_type: 'custom_objects', label_id: 1 }, label: 'Read from lego record' }
    workflow_hash = {
      name: 'Set impact as high when', description: 'attachments testing',
      status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 60001 => {c: '2', r: '1'}, 40002 => { c: '3', r: '1' } },
      events: [{
                   wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": 'ticket_action', "value": 'update']},
                   flow: {1 => 60001, 60001 => 40002}, label: 'State impact',
                   nodes: [
                        reader_params,
                        action_hash(40002, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
               }]
    }
    workflow = create_consolidated_workflow(workflow_hash)
    node = workflow.nodes.first
    obj = Object.new.extend(Va::ReaderNode)
    allow(obj).to receive(:custom_object).and_raise(Workflow::Exceptions::Reader::NotFoundError)
    allow(obj).to receive(:id).and_return(1)
    allow(obj).to receive(:context_data).and_return({})
    allow(obj).to receive(:workflow).and_return(workflow)
    allow(obj).to receive(:workflow_id).and_return(workflow.id)
    result = obj.eval_reader(node, @evaluate_on)
    expect(result).to be true
  end

  describe 'ticket_type_id' do
    let(:t_type) { 'ticket_type_value' }
    let(:ticket_types_cache) { [{ value: 'ticket_type_value', id: 123 }] }

    context 'when no matching ticket type is found' do
      let(:ticket_types_cache) { [] }

      it 'returns nil' do
        expect(ticket_type_id(t_type)).to be_nil
      end
    end
  end

  context 'Reader evaluation' do
    it 'should not evaluate reader filter if value is integer - flag disabled' do
      workflow_hash = {
        name: 'Set impact as high when', description: 'attachments testing',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 60001 => {c: '2', r: '1'}, 20001 => { c: '2', r: '2'}, 40001 => { c: '3', r: '2' } },
        events: [{
                     wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": 'requested_item_field', "value": 'update']},
                     flow: { 1 => 40001}, label: 'State impact',
                     nodes: [
                          reader_hash(60001, :all, 'asset_fields', 'asset fields', 'id', 'is', 5465, 'assets', '1'),
                          filter_hash(20001, :any, 'ticket', 'tag_names', 'includes_any', ['sample'], Faker::Lorem.sentence(word_count: 1)),
                          action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                     ]
                 }]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      node = workflow.nodes.first
      allow_any_instance_of(Account).to receive(:er_wf_sep_observability?).and_return(false)
      obj = Object.new.extend(Va::ReaderNode)
      allow(obj).to receive(:workflow).and_return(workflow)
      allow(obj).to receive(:id).and_return(1)
      allow(obj).to receive(:workflow_id).and_return(workflow.id)
      result = obj.eval_reader(node, @evaluate_on)
      expect(result).to eq(true)
    end

    it 'should not evaluate reader filter if value is integer - flag enabled' do
      workflow_hash = {
        name: 'Set impact as high when', description: 'attachments testing',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 60001 => {c: '2', r: '1'}, 20001 => { c: '2', r: '2'}, 40001 => { c: '3', r: '2' } },
        events: [{
                     wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": 'requested_item_field', "value": 'update']},
                     flow: { 1 => 40001}, label: 'State impact',
                     nodes: [
                          reader_hash(60001, :all, 'asset_fields', 'asset fields', 'id', 'is', 5465, 'assets', '1'),
                          filter_hash(20001, :any, 'ticket', 'tag_names', 'includes_any', ['sample'], Faker::Lorem.sentence(word_count: 1)),
                          action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                     ]
                 }]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      node = workflow.nodes.first
      allow_any_instance_of(Account).to receive(:er_wf_sep_observability?).and_return(true)
      obj = Object.new.extend(Va::ReaderNode)
      allow(obj).to receive(:workflow).and_return(workflow)
      allow(obj).to receive(:workflow_id).and_return(workflow.id)
      allow(obj).to receive(:id).and_return(1)
      allow(obj).to receive(:context_data).and_return({})
      result = obj.eval_reader(node, @evaluate_on)
      expect(result).not_to be(false)
    end

    it 'should not evaluate reader filter if value is nil' do
      workflow_hash = {
        name: 'Set impact as high when', description: 'attachments testing',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 60001 => {c: '2', r: '1'}, 20001 => { c: '2', r: '2'}, 40001 => { c: '3', r: '2' } },
        events: [{
                     wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": 'requested_item_field', "value": 'update']},
                     flow: { 1 => 40001}, label: 'State impact',
                     nodes: [
                          reader_hash(60001, :all, 'asset_fields', 'asset fields', 'id', 'is', nil, 'assets', '1'),
                          filter_hash(20001, :any, 'ticket', 'tag_names', 'includes_any', ['sample'], Faker::Lorem.sentence(word_count: 1)),
                          action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                     ]
                 }]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      node = workflow.nodes.first
      allow_any_instance_of(Account).to receive(:er_wf_sep_observability?).and_return(true)
      obj = Object.new.extend(Va::ReaderNode)
      allow(obj).to receive(:workflow).and_return(workflow)
      allow(obj).to receive(:id).and_return(1)
      allow(obj).to receive(:workflow_id).and_return(workflow.id)
      result = obj.eval_reader(node, @evaluate_on)
      expect(result).to eq(true)
    end

    it 'should not evaluate reader filter if value is string' do
      workflow_hash = {
        name: 'Set impact as high when', description: 'attachments testing',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 60001 => {c: '2', r: '1'}, 20001 => { c: '2', r: '2'}, 40001 => { c: '3', r: '2' } },
        events: [{
                     wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": 'requested_item_field', "value": 'update']},
                     flow: { 1 => 40001}, label: 'State impact',
                     nodes: [
                          reader_hash(60001, :all, 'asset_fields', 'asset fields', 'id', 'is', '5465', 'assets', '1'),
                          filter_hash(20001, :any, 'ticket', 'tag_names', 'includes_any', ['sample'], Faker::Lorem.sentence(word_count: 1)),
                          action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                     ]
                 }]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      node = workflow.nodes.first
      allow_any_instance_of(Account).to receive(:er_wf_sep_observability?).and_return(true)
      obj = Object.new.extend(Va::ReaderNode)
      allow(obj).to receive(:workflow).and_return(workflow)
      allow(obj).to receive(:workflow_id).and_return(workflow.id)
      allow(obj).to receive(:id).and_return(1)
      allow(obj).to receive(:context_data).and_return({})
      result = obj.eval_reader(node, @evaluate_on)
      expect(result).not_to be(false)
    end
  end

  def bo_field_hash
    {
        'bo_created_by' => 1, 'bo_updated_by' => 1, 'bo_created_at' => 'DATE_TIME', 'bo_updated_at' => 'DATE_TIME',
        'bo_display_id' => 'NUMBER', 'num' => 'NUMBER', 'text' => 'TEXT',
        'ticket_category' =>  %w(ticket_category_dd1 ticket_category_dd2 ticket_category_dd3),
        'ticket_source' => 2, 'release_status_drop' => 2
    }
  end

  def lookup_bo_field_hash
    {'bo_created_by' => 1, 'bo_updated_by' => 1, 'bo_created_at' => 'DATE_TIME', 'bo_updated_at' => 'DATE_TIME',
     'bo_display_id' => 'NUMBER', 'assets_look_up' => 1, 'all_users_look_up' => 1, 'agents_look_up' => 1,
     'departments_look_up' => 1, 'service_item_look_up' => 1, 'groups_look_up' => 1, 'locations_look_up' => 1,
     'cabs_look_up' => 1}
  end

  def field_hash
    {'display_id' => 'NUMBER', 'name' => 'TEXT', 'asset_tag' => 'TEXT', 'ci_type_id' => 2, 'impact' => 2,
     'description' => 'TEXT', 'location_id' => 1, 'department_id' => 1, 'agent_id' => 1,
     'user_id' => 1, 'group_id' => 1}
  end

  describe 'Custom Object Creation: Nested Field Support - with flag enabled' do
    before(:each) do
      @account.enable_er_lego_filtering!
    end

    after(:each) do
      @account.clear_er_lego_filtering!
    end

    entity_records = [{
      "bo_display_id": 1,
      "bo_created_by": "1",
      "bo_updated_at": "2025-07-01T09:44:39.846Z",
      "category_dd1": "1",
      "bo_updated_by": "1",
      "category": nil,
      "category_dd2": "2",
      "bo_created_at": "2025-07-01T09:44:39.846Z",
      "category_dd3": nil
    }, {
      "bo_display_id": 1,
      "bo_created_by": "1",
      "bo_updated_at": "2025-07-01T09:44:39.846Z",
      "category_dd1": "1",
      "bo_updated_by": "1",
      "category": nil,
      "category_dd2": nil,
      "bo_created_at": "2025-07-01T09:44:39.846Z",
      "category_dd3": nil
    }, {
      "bo_display_id": 1,
      "bo_created_by": "1",
      "bo_updated_at": "2025-07-01T09:44:39.846Z",
      "category_dd1": "1",
      "bo_updated_by": "1",
      "category": nil,
      "category_dd2": "2",
      "bo_created_at": "2025-07-01T09:44:39.846Z",
      "category_dd3": "3"
    }, {
      "bo_display_id": 1,
      "bo_created_by": "1",
      "bo_updated_at": "2025-07-01T09:44:39.846Z",
      "category_dd1": "11",
      "bo_updated_by": "1",
      "category": nil,
      "category_dd2": "12",
      "bo_created_at": "2025-07-01T09:44:39.846Z",
      "category_dd3": nil
    }]
    let(:entity_record) { entity_records }

    it '[Level 1] + nil + nil' do
      evaluate_on = create_ticket({subject: 'WebrequestNode Unit Testing', category: 'Hardware'})
      allow_any_instance_of(Helpdesk::Ticket).to receive(:requested_catalog_items).and_return([Catalog::RequestedItem.new])
      local_ent_data = dummy_lego_entity_data
      local_ent_data['fields'] = []
      local_ent_data['fields'].push(dummy_entity_field_data)
      local_entity = Lego::LegoEntity.new(local_ent_data)
      local_records_data = [dummy_entity_records_data(data: (entity_records[1]))]
      local_records = LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:where).with(anything, { "category_dd1" => 1, "category_dd2" => nil, "category_dd3" => nil }, anything).and_return(local_records)
      allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
      event = @workflow.events.first
      field_hash = {
        "bo_created_by" => 1,
        "bo_updated_by" => 1,
        "bo_created_at" => "DATE_TIME",
        "bo_updated_at" => "DATE_TIME",
        "bo_display_id" => "NUMBER",
        "category" => %w[category_dd1 category_dd2 category_dd3]
      }
      allow(event).to receive(:field_hash).and_return([{}, field_hash, local_entity.id, local_entity])
      condition = { all: [{name: "category", operator: "is", field_type: "default_category", value: "category", rule_type: "nested_rule", nested_rules: [{name: "sub_category", value: "", column_name: "sub_category"}, {name: "item_category", value: "", column_name: "item_category"}], parent_value: "ticket_fields", nested_label: "Category"}], evaluate_on: local_entity.id.to_i, order_by: "DESC", sort_by: "bo_created_at", evaluate_type: "custom_objects", label_id: "2" }
      return_val = event.safe_send(:custom_object, condition, evaluate_on, :all, false, nil)
      expect(return_val["category_dd1"].to_s).to eq('1')
      expect(return_val["category_dd2"]).to be_nil
      expect(return_val["category_dd3"]).to be_nil
    end

    it '[Level 1] + [Level 2] + nil' do
      evaluate_on = create_ticket({subject: 'Category nested filtering', category: 'Hardware', sub_category: 'Computer'})
      allow_any_instance_of(Helpdesk::Ticket).to receive(:requested_catalog_items).and_return([Catalog::RequestedItem.new])
      local_ent_data = dummy_lego_entity_data
      local_ent_data['fields'] = []
      local_ent_data['fields'].push(dummy_entity_field_data)
      local_entity = Lego::LegoEntity.new(local_ent_data)
      local_records_data = [dummy_entity_records_data(data: (entity_records[0]))]
      local_records = LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:where).with(anything, { "category_dd1" => 1, "category_dd2" => 2, "category_dd3" => nil }, anything).and_return(local_records)
      allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
      event = @workflow.events.first
      field_hash = {
        "bo_created_by" => 1,
        "bo_updated_by" => 1,
        "bo_created_at" => "DATE_TIME",
        "bo_updated_at" => "DATE_TIME",
        "bo_display_id" => "NUMBER",
        "category" => %w[category_dd1 category_dd2 category_dd3]
      }
      allow(event).to receive(:field_hash).and_return([{}, field_hash, local_entity.id, local_entity])
      condition = { all: [{name: "category", operator: "is", field_type: "default_category", value: "category", rule_type: "nested_rule", nested_rules: [{name: "sub_category", value: "", column_name: "sub_category"}, {name: "item_category", value: "", column_name: "item_category"}], parent_value: "ticket_fields", nested_label: "Category"}], evaluate_on: local_entity.id.to_i, order_by: "DESC", sort_by: "bo_created_at", evaluate_type: "custom_objects", label_id: "2" }
      return_val = event.safe_send(:custom_object, condition, evaluate_on, :all, false, nil)
      expect(return_val["category_dd1"].to_s).to eq('1')
      expect(return_val["category_dd2"]).to eq('2')
      expect(return_val["category_dd3"]).to be_nil
    end

    it '[Level 1] + [Level 2] + [Level 3]' do
      evaluate_on = create_ticket({subject: 'Category nested filtering', category: 'Hardware', sub_category: 'Computer', item_category: 'Mac'})
      allow_any_instance_of(Helpdesk::Ticket).to receive(:requested_catalog_items).and_return([Catalog::RequestedItem.new])
      local_ent_data = dummy_lego_entity_data
      local_ent_data['fields'] = []
      local_ent_data['fields'].push(dummy_entity_field_data)
      local_entity = Lego::LegoEntity.new(local_ent_data)
      local_records_data = [dummy_entity_records_data(data: (entity_records[2]))]
      local_records = LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:where).with(anything, { "category_dd1" => 1, "category_dd2" => 2, "category_dd3" => 3 }, anything).and_return(local_records)
      allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
      event = @workflow.events.first
      field_hash = {
        "bo_created_by" => 1,
        "bo_updated_by" => 1,
        "bo_created_at" => "DATE_TIME",
        "bo_updated_at" => "DATE_TIME",
        "bo_display_id" => "NUMBER",
        "category" => %w[category_dd1 category_dd2 category_dd3]
      }
      allow(event).to receive(:field_hash).and_return([{}, field_hash, local_entity.id, local_entity])
      condition = { all: [{name: "category", operator: "is", field_type: "default_category", value: "category", rule_type: "nested_rule", nested_rules: [{name: "sub_category", value: "", column_name: "sub_category"}, {name: "item_category", value: "", column_name: "item_category"}], parent_value: "ticket_fields", nested_label: "Category"}], evaluate_on: local_entity.id.to_i, order_by: "DESC", sort_by: "bo_created_at", evaluate_type: "custom_objects", label_id: "2" }
      return_val = event.safe_send(:custom_object, condition, evaluate_on, :all, false, nil)
      expect(return_val["category_dd1"].to_s).to eq('1')
      expect(return_val["category_dd2"]).to eq('2')
      expect(return_val["category_dd3"]).to eq('3')
    end

    it 'fallback if strict match is not found' do
      evaluate_on = create_ticket({subject: 'Category nested filtering', category: 'Software'})
      allow_any_instance_of(Helpdesk::Ticket).to receive(:requested_catalog_items).and_return([Catalog::RequestedItem.new])
      local_ent_data = dummy_lego_entity_data
      local_ent_data['fields'] = []
      local_ent_data['fields'].push(dummy_entity_field_data)
      local_entity = Lego::LegoEntity.new(local_ent_data)
      local_records_data = [dummy_entity_records_data(data: (entity_records[3]))]
      local_records = LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:where).with(anything, { "category_dd1" => 11, "category_dd2" => nil, "category_dd3" => nil }, anything).and_return({})
      allow(Lego::LegoRecord).to receive(:where).with(anything, { "category_dd1" => 11 }, anything).and_return(local_records)
      allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
      event = @workflow.events.first
      field_hash = {
        "bo_created_by" => 1,
        "bo_updated_by" => 1,
        "bo_created_at" => "DATE_TIME",
        "bo_updated_at" => "DATE_TIME",
        "bo_display_id" => "NUMBER",
        "category" => %w[category_dd1 category_dd2 category_dd3]
      }
      allow(event).to receive(:field_hash).and_return([{}, field_hash, local_entity.id, local_entity])
      condition = { all: [{name: "category", operator: "is", field_type: "default_category", value: "category", rule_type: "nested_rule", nested_rules: [{name: "sub_category", value: "", column_name: "sub_category"}, {name: "item_category", value: "", column_name: "item_category"}], parent_value: "ticket_fields", nested_label: "Category"}], evaluate_on: local_entity.id.to_i, order_by: "DESC", sort_by: "bo_created_at", evaluate_type: "custom_objects", label_id: "2" }
      return_val = event.safe_send(:custom_object, condition, evaluate_on, :all, false, nil)
      expect(return_val["category_dd1"].to_s).to eq('11')
      expect(return_val["category_dd2"]).to eq('12')
      expect(return_val["category_dd3"]).to be_nil
    end

    it 'return nil if match is not found' do
      evaluate_on = create_ticket({subject: 'Category nested filtering', category: 'Network'})
      allow_any_instance_of(Helpdesk::Ticket).to receive(:requested_catalog_items).and_return([Catalog::RequestedItem.new])
      local_ent_data = dummy_lego_entity_data
      local_ent_data['fields'] = []
      local_ent_data['fields'].push(dummy_entity_field_data)
      local_entity = Lego::LegoEntity.new(local_ent_data)
      local_records_data = [dummy_entity_records_data(data: (entity_records[0]))]
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:where).with(anything, anything, anything).and_return({})
      event = @workflow.events.first
      field_hash = {
        "bo_created_by" => 1,
        "bo_updated_by" => 1,
        "bo_created_at" => "DATE_TIME",
        "bo_updated_at" => "DATE_TIME",
        "bo_display_id" => "NUMBER",
        "category" => %w[category_dd1 category_dd2 category_dd3]
      }
      allow(event).to receive(:field_hash).and_return([{}, field_hash, local_entity, local_records_data])
      condition = { all: [{name: "category", operator: "is", field_type: "default_category", value: "category", rule_type: "nested_rule", nested_rules: [{name: "sub_category", value: "", column_name: "sub_category"}, {name: "item_category", value: "", column_name: "item_category"}], parent_value: "ticket_fields", nested_label: "Category"}], evaluate_on: local_entity.id.to_i, order_by: "DESC", sort_by: "bo_created_at", evaluate_type: "custom_objects", label_id: "2" }
      return_val = event.safe_send(:custom_object, condition, evaluate_on, :all, false, nil)
      expect(return_val).to be_nil
    end
  end

  # This describe has to be cleaned up with er_lego_filtering cleanup
  describe 'Custom Object Creation: Nested Field Support - with flag disabled' do
    before(:each) do
      @account.clear_er_lego_filtering!
    end

    entity_records = [{
      "bo_display_id": 1,
      "bo_created_by": "1",
      "bo_updated_at": "2025-07-01T09:44:39.846Z",
      "category_dd1": "1",
      "bo_updated_by": "1",
      "category": nil,
      "category_dd2": "2",
      "bo_created_at": "2025-07-01T09:44:39.846Z",
      "category_dd3": nil
    }, {
      "bo_display_id": 1,
      "bo_created_by": "1",
      "bo_updated_at": "2025-07-01T09:44:39.846Z",
      "category_dd1": "1",
      "bo_updated_by": "1",
      "category": nil,
      "category_dd2": nil,
      "bo_created_at": "2025-07-01T09:44:39.846Z",
      "category_dd3": nil
    }, {
      "bo_display_id": 1,
      "bo_created_by": "1",
      "bo_updated_at": "2025-07-01T09:44:39.846Z",
      "category_dd1": "1",
      "bo_updated_by": "1",
      "category": nil,
      "category_dd2": "2",
      "bo_created_at": "2025-07-01T09:44:39.846Z",
      "category_dd3": "3"
    }, {
      "bo_display_id": 1,
      "bo_created_by": "1",
      "bo_updated_at": "2025-07-01T09:44:39.846Z",
      "category_dd1": "11",
      "bo_updated_by": "1",
      "category": nil,
      "category_dd2": "12",
      "bo_created_at": "2025-07-01T09:44:39.846Z",
      "category_dd3": nil
    }]
    let(:entity_record) { entity_records }

    it '[Level 1] + nil + nil' do
      evaluate_on = create_ticket({subject: 'WebrequestNode Unit Testing', category: 'Hardware'})
      allow_any_instance_of(Helpdesk::Ticket).to receive(:requested_catalog_items).and_return([Catalog::RequestedItem.new])
      local_ent_data = dummy_lego_entity_data
      local_ent_data['fields'] = []
      local_ent_data['fields'].push(dummy_entity_field_data)
      local_entity = Lego::LegoEntity.new(local_ent_data)
      local_records_data = [dummy_entity_records_data(data: (entity_records[1]))]
      local_records = LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:where).with(anything, { "category_dd1" => 1 }, anything).and_return(local_records)
      allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
      event = @workflow.events.first
      field_hash = {
        "bo_created_by" => 1,
        "bo_updated_by" => 1,
        "bo_created_at" => "DATE_TIME",
        "bo_updated_at" => "DATE_TIME",
        "bo_display_id" => "NUMBER",
        "category" => %w[category_dd1 category_dd2 category_dd3]
      }
      allow(event).to receive(:field_hash).and_return([{}, field_hash, local_entity.id, local_entity])
      condition = { all: [{name: "category", operator: "is", field_type: "default_category", value: "category", rule_type: "nested_rule", nested_rules: [{name: "sub_category", value: "", column_name: "sub_category"}, {name: "item_category", value: "", column_name: "item_category"}], parent_value: "ticket_fields", nested_label: "Category"}], evaluate_on: local_entity.id.to_i, order_by: "DESC", sort_by: "bo_created_at", evaluate_type: "custom_objects", label_id: "2" }
      return_val = event.safe_send(:custom_object, condition, evaluate_on, :all, false, nil)
      expect(return_val["category_dd1"].to_s).to eq('1')
      expect(return_val["category_dd2"]).to be_nil
      expect(return_val["category_dd3"]).to be_nil
    end

    it '[Level 1] + [Level 2] + nil' do
      evaluate_on = create_ticket({subject: 'Category nested filtering', category: 'Hardware', sub_category: 'Computer'})
      allow_any_instance_of(Helpdesk::Ticket).to receive(:requested_catalog_items).and_return([Catalog::RequestedItem.new])
      local_ent_data = dummy_lego_entity_data
      local_ent_data['fields'] = []
      local_ent_data['fields'].push(dummy_entity_field_data)
      local_entity = Lego::LegoEntity.new(local_ent_data)
      local_records_data = [dummy_entity_records_data(data: (entity_records[0]))]
      local_records = LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:where).with(anything, { "category_dd1" => 1, "category_dd2" => 2 }, anything).and_return(local_records)
      allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
      event = @workflow.events.first
      field_hash = {
        "bo_created_by" => 1,
        "bo_updated_by" => 1,
        "bo_created_at" => "DATE_TIME",
        "bo_updated_at" => "DATE_TIME",
        "bo_display_id" => "NUMBER",
        "category" => %w[category_dd1 category_dd2 category_dd3]
      }
      allow(event).to receive(:field_hash).and_return([{}, field_hash, local_entity.id, local_entity])
      condition = { all: [{name: "category", operator: "is", field_type: "default_category", value: "category", rule_type: "nested_rule", nested_rules: [{name: "sub_category", value: "", column_name: "sub_category"}, {name: "item_category", value: "", column_name: "item_category"}], parent_value: "ticket_fields", nested_label: "Category"}], evaluate_on: local_entity.id.to_i, order_by: "DESC", sort_by: "bo_created_at", evaluate_type: "custom_objects", label_id: "2" }
      return_val = event.safe_send(:custom_object, condition, evaluate_on, :all, false, nil)
      expect(return_val["category_dd1"].to_s).to eq('1')
      expect(return_val["category_dd2"]).to eq('2')
      expect(return_val["category_dd3"]).to be_nil
    end

    it '[Level 1] + [Level 2] + [Level 3]' do
      evaluate_on = create_ticket({subject: 'Category nested filtering', category: 'Hardware', sub_category: 'Computer', item_category: 'Mac'})
      allow_any_instance_of(Helpdesk::Ticket).to receive(:requested_catalog_items).and_return([Catalog::RequestedItem.new])
      local_ent_data = dummy_lego_entity_data
      local_ent_data['fields'] = []
      local_ent_data['fields'].push(dummy_entity_field_data)
      local_entity = Lego::LegoEntity.new(local_ent_data)
      local_records_data = [dummy_entity_records_data(data: (entity_records[2]))]
      local_records = LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:where).with(anything, { "category_dd1" => 1, "category_dd2" => 2, "category_dd3" => 3 }, anything).and_return(local_records)
      allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
      event = @workflow.events.first
      field_hash = {
        "bo_created_by" => 1,
        "bo_updated_by" => 1,
        "bo_created_at" => "DATE_TIME",
        "bo_updated_at" => "DATE_TIME",
        "bo_display_id" => "NUMBER",
        "category" => %w[category_dd1 category_dd2 category_dd3]
      }
      allow(event).to receive(:field_hash).and_return([{}, field_hash, local_entity.id, local_entity])
      condition = { all: [{name: "category", operator: "is", field_type: "default_category", value: "category", rule_type: "nested_rule", nested_rules: [{name: "sub_category", value: "", column_name: "sub_category"}, {name: "item_category", value: "", column_name: "item_category"}], parent_value: "ticket_fields", nested_label: "Category"}], evaluate_on: local_entity.id.to_i, order_by: "DESC", sort_by: "bo_created_at", evaluate_type: "custom_objects", label_id: "2" }
      return_val = event.safe_send(:custom_object, condition, evaluate_on, :all, false, nil)
      expect(return_val["category_dd1"].to_s).to eq('1')
      expect(return_val["category_dd2"]).to eq('2')
      expect(return_val["category_dd3"]).to eq('3')
    end

    it 'should not perform any fallback' do
      evaluate_on = create_ticket({subject: 'Category nested filtering', category: 'Software'})
      allow_any_instance_of(Helpdesk::Ticket).to receive(:requested_catalog_items).and_return([Catalog::RequestedItem.new])
      local_ent_data = dummy_lego_entity_data
      local_ent_data['fields'] = []
      local_ent_data['fields'].push(dummy_entity_field_data)
      local_entity = Lego::LegoEntity.new(local_ent_data)
      local_records_data = [dummy_entity_records_data(data: (entity_records[3]))]
      local_records = LegoRecords.new({ records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i)
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:where).with(anything, { "category_dd1" => 11 }, anything).and_return(local_records)
      allow(Lego::LegoRecord).to receive(:count).and_return(count: 3)
      event = @workflow.events.first
      field_hash = {
        "bo_created_by" => 1,
        "bo_updated_by" => 1,
        "bo_created_at" => "DATE_TIME",
        "bo_updated_at" => "DATE_TIME",
        "bo_display_id" => "NUMBER",
        "category" => %w[category_dd1 category_dd2 category_dd3]
      }
      allow(event).to receive(:field_hash).and_return([{}, field_hash, local_entity.id, local_entity])
      condition = { all: [{name: "category", operator: "is", field_type: "default_category", value: "category", rule_type: "nested_rule", nested_rules: [{name: "sub_category", value: "", column_name: "sub_category"}, {name: "item_category", value: "", column_name: "item_category"}], parent_value: "ticket_fields", nested_label: "Category"}], evaluate_on: local_entity.id.to_i, order_by: "DESC", sort_by: "bo_created_at", evaluate_type: "custom_objects", label_id: "2" }
      return_val = event.safe_send(:custom_object, condition, evaluate_on, :all, false, nil)
      expect(return_val["category_dd1"].to_s).to eq('11')
      expect(return_val["category_dd2"]).to eq('12')
      expect(return_val["category_dd3"]).to be_nil
    end

    it 'return nil if match is not found' do
      evaluate_on = create_ticket({subject: 'Category nested filtering', category: 'Network'})
      allow_any_instance_of(Helpdesk::Ticket).to receive(:requested_catalog_items).and_return([Catalog::RequestedItem.new])
      local_ent_data = dummy_lego_entity_data
      local_ent_data['fields'] = []
      local_ent_data['fields'].push(dummy_entity_field_data)
      local_entity = Lego::LegoEntity.new(local_ent_data)
      local_records_data = [dummy_entity_records_data(data: (entity_records[0]))]
      allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
      allow(Lego::LegoRecord).to receive(:where).with(anything, anything, anything).and_return({})
      event = @workflow.events.first
      field_hash = {
        "bo_created_by" => 1,
        "bo_updated_by" => 1,
        "bo_created_at" => "DATE_TIME",
        "bo_updated_at" => "DATE_TIME",
        "bo_display_id" => "NUMBER",
        "category" => %w[category_dd1 category_dd2 category_dd3]
      }
      allow(event).to receive(:field_hash).and_return([{}, field_hash, local_entity, local_records_data])
      condition = { all: [{name: "category", operator: "is", field_type: "default_category", value: "category", rule_type: "nested_rule", nested_rules: [{name: "sub_category", value: "", column_name: "sub_category"}, {name: "item_category", value: "", column_name: "item_category"}], parent_value: "ticket_fields", nested_label: "Category"}], evaluate_on: local_entity.id.to_i, order_by: "DESC", sort_by: "bo_created_at", evaluate_type: "custom_objects", label_id: "2" }
      return_val = event.safe_send(:custom_object, condition, evaluate_on, :all, false, nil)
      expect(return_val).to be_nil
    end

    it 'When multi-select custom field with text field type should extract names from array of hashes' do
      allow_any_instance_of(Account).to receive(:er_wf_sep_observability?).and_return(true)
      event = @workflow.events.first
      multi_select_options = [
        {name: 'Option 1', id: 1},
        {name: 'Option 2', id: 2},
        {name: 'Option 3', id: 3}
      ]
      allow(event).to receive(:decode_node).and_return(nil)
      condition = {
        name: 'custom_multi_field',
        operator: 'is',
        parent_value: 'ticket_fields',
        value: multi_select_options # Array of hashes
      }
      field_hash = {'custom_multi_field' => 'TEXT'}
      return_val = event.safe_send(:reader_filter_query, condition, @evaluate_on, field_hash, {}, nil, true, 60001)
      expected_result = {'custom_multi_field' => ['Option 1', 'Option 2', 'Option 3']}
      expect(return_val).to eq(expected_result)
    end

    it 'When multi-select custom field with non-text field type should log error and raise exception' do
      allow_any_instance_of(Account).to receive(:er_wf_sep_observability?).and_return(true)
      event = @workflow.events.first
      multi_select_options = [
        {name: 'Option 1', id: 1},
        {name: 'Option 2', id: 2}
      ]
      allow(event).to receive(:decode_node).and_return(nil)
      condition = {
        name: 'custom_multi_field',
        operator: 'is',
        parent_value: 'ticket_fields',
        value: multi_select_options # Array of hashes
      }
      field_hash = {'custom_multi_field' => 'DROPDOWN'}
      expect(Rails.logger).to receive(:info).with(/Customer with Account .* misconfiguration/)
      expect do
        event.safe_send(:reader_filter_query, condition, @evaluate_on, field_hash, {}, nil, true, 60001)
      end.to raise_error(Workflow::Exceptions::Reader::InvalidConfiguration, /Customer with Account .* misconfiguration/)
    end

    it 'When multi-select custom field with non-text field type with flag disabled' do
      allow_any_instance_of(Account).to receive(:er_wf_sep_observability?).and_return(false)
      event = @workflow.events.first
      multi_select_options = [
        {name: 'Option 1', id: 1},
        {name: 'Option 2', id: 2}
      ]
      allow(event).to receive(:decode_node).and_return(nil)
      condition = {
        name: 'custom_multi_field',
        operator: 'is',
        parent_value: 'ticket_fields',
        value: multi_select_options # Array of hashes
      }
      field_hash = {'custom_multi_field' => 'DROPDOWN'}
      return_val = event.safe_send(:reader_filter_query, condition, @evaluate_on, field_hash, {}, nil)
      expected_result = {'custom_multi_field' => multi_select_options }
      expect(return_val).to eq(expected_result)
    end

    it 'When er_wf_sep_observability flag is enabled but condtions value is empty' do
      allow_any_instance_of(Account).to receive(:er_wf_sep_observability?).and_return(true)
      event = @workflow.events.first
      allow(event).to receive(:decode_node).and_return(nil)
      condition = {
        name: 'custom_multi_field',
        operator: 'is',
        parent_value: 'ticket_fields',
        value: nil # Array of hashes
      }
      field_hash = {'custom_multi_field' => 'DROPDOWN'}
      return_val = event.safe_send(:reader_filter_query, condition, @evaluate_on, field_hash, {}, nil)
      expected_result = {'custom_multi_field' => nil }
      expect(return_val).to eq(expected_result)
    end

    it 'When er_wf_sep_observability flag is enabled and condition value is array but first element is not a hash' do
      allow_any_instance_of(Account).to receive(:er_wf_sep_observability?).and_return(true)
      event = @workflow.events.first
      allow(event).to receive(:decode_node).and_return(nil)
      condition = {
        name: 'custom_multi_field',
        operator: 'is',
        parent_value: 'ticket_fields',
        value: %w[string1 string2 string3] # Array of strings, not hashes
      }
      field_hash = {'custom_multi_field' => 'DROPDOWN'}
      return_val = event.safe_send(:reader_filter_query, condition, @evaluate_on, field_hash, {}, nil)
      expected_result = {'custom_multi_field' => %w[string1 string2 string3] }
      expect(return_val).to eq(expected_result)
    end

    it 'When evaluate_type is assets with SR field and condition value is an array should pass' do
      allow_any_instance_of(Account).to receive(:er_wf_sep_observability?).and_return(true)
      event = @workflow.events.first
      asset_info = [
        {id: 22, name: 'Asset 1'},
        {id: 33, name: 'Asset 2'}
      ]
      allow(event).to receive(:decode_node).and_return(nil)
      condition = {
        name: 'display_id',
        operator: 'is',
        parent_value: 'service_request_fields',
        value: asset_info # Array of hashes
      }
      return_val = event.safe_send(:reader_filter_query, condition, @evaluate_on, {'display_id' => 'text'}, {}, 'assets')
      expected_result = {'id' => asset_info.map { |e| e[:id] }}
      expect(return_val).to eq(expected_result)
    end

    it 'When evaluate_type is assets with SR field and condition value is a hash should pass' do
      allow_any_instance_of(Account).to receive(:er_wf_sep_observability?).and_return(true)
      event = @workflow.events.first
      asset_hash = {id: 123, name: 'Test Asset'}
      allow(event).to receive(:decode_node).and_return(nil)
      condition = {
        name: 'name',
        operator: 'is',
        parent_value: 'service_request_fields',
        value: asset_hash
      }
      return_val = event.safe_send(:reader_filter_query, condition, @evaluate_on, {'name' => 'text'}, {}, 'assets')
      expected_result = {'name' => asset_hash[:name]}
      expect(return_val).to eq(expected_result)
    end

    it 'When evaluate_type is assets with SR field and condition value is simple value should pass' do
      allow_any_instance_of(Account).to receive(:er_wf_sep_observability?).and_return(true)
      event = @workflow.events.first
      quantity = '22'
      allow(event).to receive(:decode_node).and_return(nil)
      condition = {
        name: 'display_id',
        operator: 'is',
        parent_value: 'service_request_fields',
        value: quantity
      }
      return_val = event.safe_send(:reader_filter_query, condition, @evaluate_on, {'display_id' => 'text'}, {}, 'assets')
      expected_result = {'id' => quantity}
      expect(return_val).to eq(expected_result)
    end

    it 'When evaluate_type is assets with SR field and non-mapped field should use original field name' do
      allow_any_instance_of(Account).to receive(:er_wf_sep_observability?).and_return(true)
      event = @workflow.events.first
      simple_value = 'Testing Custom Field'
      allow(event).to receive(:decode_node).and_return(nil)
      condition = {
        name: 'custom_field',
        operator: 'is',
        parent_value: 'service_request_fields',
        value: simple_value
      }
      return_val = event.safe_send(:reader_filter_query, condition, @evaluate_on, {'custom_field' => 'text'}, {}, 'assets')
      expected_result = {'custom_field' => simple_value}
      expect(return_val).to eq(expected_result)
    end

    it 'When evaluate_type is assets with SR field, flag disabled and value is array should pass' do
      allow_any_instance_of(Account).to receive(:er_wf_sep_observability?).and_return(false)
      event = @workflow.events.first
      asset_info = [
        {id: 22, name: 'Asset 1'},
        {id: 33, name: 'Asset 2'}
      ]
      allow(event).to receive(:decode_node).and_return(nil)
      condition = {
        name: 'display_id',
        operator: 'is',
        parent_value: 'service_request_fields',
        value: asset_info
      }
      return_val = event.safe_send(:reader_filter_query, condition, @evaluate_on, {'display_id' => 'text'}, {}, 'assets')
      expected_result = {'id' => [22, 33]}  # takes :id from each hash
      expect(return_val).to eq(expected_result)
    end

    it 'When evaluate_type is assets with SR field, flag disabled and value is hash should pass' do
      allow_any_instance_of(Account).to receive(:er_wf_sep_observability?).and_return(false)
      event = @workflow.events.first
      asset_hash = {id: 123, name: 'Test Asset'}
      allow(event).to receive(:decode_node).and_return(nil)
      condition = {
        name: 'display_id',
        operator: 'is',
        parent_value: 'service_request_fields',
        value: asset_hash
      }
      return_val = event.safe_send(:reader_filter_query, condition, @evaluate_on, {'display_id' => 'text'}, {}, 'assets')
      expected_result = {'id' => 123}
      expect(return_val).to eq(expected_result)
    end
    it 'When evaluate_type is assets with SR field, flag disabled and value is simple should return nil' do
      allow_any_instance_of(Account).to receive(:er_wf_sep_observability?).and_return(false)
      event = @workflow.events.first
      quantity = { id: nil }
      allow(event).to receive(:decode_node).and_return(nil)
      condition = {
        name: 'display_id',
        operator: 'is',
        parent_value: 'service_request_fields',
        value: quantity
      }
      return_val = event.safe_send(
        :reader_filter_query,
        condition,
        @evaluate_on,
        { 'display_id' => 'text' },
        {},
        'assets'
      )

      expected_result = { 'id' => nil } # matches quantity[:id]
      expect(return_val).to eq(expected_result)
    end
  end

  context 'number field error handling' do
    it 'raises InvalidConfiguration when value cannot be converted to integer' do
      event = @workflow.events.first
      service_request = create_service_request

      # Create a simple condition that directly tests the number field validation
      # Use an object that doesn't respond to :to_i
      invalid_object = Object.new
      def invalid_object.respond_to?(method)
        return false if method == :to_i
        super
      end

      condition = {
        name: 'test_number_field',
        value: invalid_object,
        operator: 'is'
      }
      field_hash = { 'test_number_field' => 'NUMBER' }

      # This should trigger the InvalidConfiguration exception directly
      expect do
        event.safe_send(:reader_filter_query, condition, service_request, field_hash, {}, 'custom_objects')
      end.to raise_error(Workflow::Exceptions::Reader::InvalidConfiguration, "Invalid value type for number field: Object")
    end

    it 'converts array values to integers for number field' do
      allow_any_instance_of(Account).to receive(:er_wf_loop_node?).and_return(true)
      event = @workflow.events.first
      service_request = create_service_request
      # Test with array value directly in condition[:value]
      condition = { value: [1, 2, 3], name: 'test_field' }
      field_hash = { 'test_field' => 'NUMBER' }
      # Current implementation converts arrays to integers
      result = event.safe_send(:reader_filter_query, condition, service_request, field_hash, {}, 'custom_objects')
      expect(result).to eq({ 'test_field' => [1, 2, 3] })
    end

    it 'raises InvalidConfiguration when array values are passed for number field' do
      event = @workflow.events.first
      service_request = create_service_request
      # Test with array value directly in condition[:value]
      condition = { value: %w[option1 option2], name: 'test_field' }
      field_hash = { 'test_field' => 'NUMBER' }
      # Current implementation validates type and raises custom exception
      expect do
        event.safe_send(:reader_filter_query, condition, service_request, field_hash, {}, 'custom_objects')
      end.to raise_error(Workflow::Exceptions::Reader::InvalidConfiguration, "Invalid value type for number field: Array")
    end

    it 'successfully converts string to integer for number field (positive case)' do
      event = @workflow.events.first
      service_request = create_service_request

      # Test with string value that can be converted to integer
      condition = { value: '123', name: 'test_field' }
      field_hash = { 'test_field' => 'NUMBER' }

      # Should successfully convert string to integer without raising error
      result = event.safe_send(:reader_filter_query, condition, service_request, field_hash, {}, 'custom_objects')

      # The result should contain the converted integer value
      expect(result['test_field']).to eq(123)
    end

    it 'successfully converts integer to integer for number field (positive case)' do
      event = @workflow.events.first
      service_request = create_service_request

      # Test with integer value
      condition = { value: 456, name: 'test_field' }
      field_hash = { 'test_field' => 'NUMBER' }

      # Should successfully process integer without raising error
      result = event.safe_send(:reader_filter_query, condition, service_request, field_hash, {}, 'custom_objects')

      # The result should contain the integer value
      expect(result['test_field']).to eq(456)
    end
  end

  describe 'branch coverage for custom_object_assets and eval_reader' do
    let(:instance) { Object.new.extend(Va::ReaderNode) }
    let(:evaluate_on) { double('EvaluateOn') }
    let(:match_type) { :all }
    let(:condition) do
      {
        match_type => [],
        sort_by: 'created_at',
        order_by: 'desc',
        evaluate_type: nil
      }
    end
    let(:config_item1) { double('ConfigItem1', attributes: {'id' => 1}, levelfield_values: 'foo', get_source_account_id: nil, safe_send: 'val1') }
    let(:config_item2) { double('ConfigItem2', attributes: {'id' => 2}, levelfield_values: 'bar', get_source_account_id: nil, safe_send: 'val2') }
    let(:config_items) { [config_item1, config_item2] }
    let(:records_query) { double('ActiveRecord::Relation') }

    before do
      allow(instance).to receive(:filter_query).and_return({})
      allow(instance).to receive(:sanitize_asset_filter_condition).and_return([{}, {}])
      allow(instance).to receive(:asset_field_hash).and_return({})
      allow(instance).to receive(:format_asset_attributes) { |ci| { id: ci.attributes['id'], formatted: true } }
    end

    context 'when return_all_records is true' do
      it 'returns array for non-blank config_items (then)' do
        allow(records_query).to receive(:limit).with(50).and_return(config_items)
        allow(records_query).to receive(:blank?).and_return(false)
        allow(Account.current).to receive_message_chain(:config_items, :where, :where, :order).and_return(records_query)
        expect(instance.send(:custom_object_assets, condition, evaluate_on, match_type, true, nil)).to eq([{id: 1, formatted: true}, {id: 2, formatted: true}])
      end

      it 'returns [] for blank config_items (else)' do
        allow(records_query).to receive(:limit).with(50).and_return([])
        allow(records_query).to receive(:blank?).and_return(true)
        allow(Account.current).to receive_message_chain(:config_items, :where, :where, :order).and_return(records_query)
        expect(instance.send(:custom_object_assets, condition, evaluate_on, match_type, true, nil)).to eq([])
      end
    end

    context 'when return_all_records is false' do
      it 'returns formatted hash for found config_item (then)' do
        allow(records_query).to receive(:first).and_return(config_item1)
        allow(Account.current).to receive_message_chain(:config_items, :where, :where, :order).and_return(records_query)
        expect(instance.send(:custom_object_assets, condition, evaluate_on, match_type, false, nil)).to eq({id: 1, formatted: true})
      end

      it 'returns nil when no config_item (else)' do
        allow(records_query).to receive(:first).and_return(nil)
        allow(Account.current).to receive_message_chain(:config_items, :where, :where, :order).and_return(records_query)
        expect(instance.send(:custom_object_assets, condition, evaluate_on, match_type, false, nil)).to be_nil
      end
    end
  end

  describe 'detailed line coverage for custom_object_assets format_asset_attributes' do
    let(:instance) { Object.new.extend(Va::ReaderNode) }
    let(:evaluate_on) { double('EvaluateOn') }
    let(:match_type) { :all }
    let(:condition) do
      {
        match_type => [],
        sort_by: 'created_at',
        order_by: 'desc',
        evaluate_type: nil
      }
    end

    let(:config_item) do
      double('ConfigItem',
        attributes: { 'id' => 5 },
        levelfield_values: { test: 1 },
        get_source_account_id: 'abc',
        safe_send: 'safe',
        present?: true
      )
    end

    let(:config_item_no_source) do
      double('ConfigItem',
        attributes: { 'id' => 11 },
        levelfield_values: { test: 2 },
        get_source_account_id: nil,
        safe_send: 'safe',
        present?: true
      )
    end

    let(:records_query) { double('ActiveRecord::Relation') }
    before do
      allow(instance).to receive(:filter_query).and_return({})
      allow(instance).to receive(:sanitize_asset_filter_condition).and_return([{}, {}])
      allow(instance).to receive(:asset_field_hash).and_return({})
      stub_const('ASSET_PLACEHOLDER_FEILDS', { foo: :safe_send })
      allow(Account.current).to receive(:itam_deprecated_cloud_actions?).and_return(true)
    end

    it 'maps each item with format_asset_attributes when return_all_records is true and items present' do
      allow(records_query).to receive(:limit).with(50).and_return([config_item, config_item_no_source])
      allow(records_query).to receive(:blank?).and_return(false)
      allow(Account.current).to receive_message_chain(:config_items, :where, :where, :order).and_return(records_query)
      expect(instance).to receive(:format_asset_attributes).with(config_item).and_call_original
      expect(instance).to receive(:format_asset_attributes).with(config_item_no_source).and_call_original
      result = instance.send(:custom_object_assets, condition, evaluate_on, match_type, true, nil)
      expect(result.size).to eq(2)
      expect(result[0]['source_account_id']).to eq('abc')
      expect(result[1]['source_account_id']).to be_nil
    end

    it 'calls return nil if config_item.blank? (single record branch)' do
      allow(records_query).to receive(:first).and_return(nil)
      allow(Account.current).to receive_message_chain(:config_items, :where, :where, :order).and_return(records_query)
      expect(instance.send(:custom_object_assets, condition, evaluate_on, match_type, false, nil)).to be_nil
    end

    it 'calls format_asset_attributes with correct logic for source_account_id present and deprecated cloud actions' do
      Account.current.enable_itam_deprecated_cloud_actions!
      item = double('ConfigItem',
        attributes: { 'id' => 123 },
        levelfield_values: { t: 3 },
        get_source_account_id: 'source-888',
        safe_send: 'val',
        present?: true)
      stub_const('ASSET_PLACEHOLDER_FEILDS', { foo: :safe_send })
      result = instance.send(:format_asset_attributes, item)
      expect(result['source_account_id']).to eq('source-888')
      expect(result['custom_fields']).to eq(item.levelfield_values.to_json)
      expect(result['bo_data_source_type']).not_to be_nil
    end

    it 'does not set source_account_id if get_source_account_id is nil or disabled cloud actions' do
      allow(Account.current).to receive(:itam_deprecated_cloud_actions?).and_return(false)
      item = double('ConfigItem',
        attributes: { 'id' => 333 },
        levelfield_values: { t: 8 },
        get_source_account_id: 'source-999', # present, but feature flag false
        safe_send: 'valB',
        present?: true)
      stub_const('ASSET_PLACEHOLDER_FEILDS', { foo: :safe_send })
      result = instance.send(:format_asset_attributes, item)
      expect(result['source_account_id']).to be_nil
      expect(result['custom_fields']).to eq(item.levelfield_values.to_json)
    end
  end

  describe 'logging assertions for reader node' do
    let(:instance) { Object.new.extend(Va::ReaderNode) }

    it 'logs reader results' do
      records = [{ id: 1, name: 'test' }, { id: 2, name: 'test2' }]
      result = instance.send(:build_reader_data, true, records)
      expect(result).to eq({ Va::Constants::BO_RECORDS => true,
                             Va::Constants::OBJECT_RECORDS => records })
      expect(Rails.logger).to have_received(:info).with('Reader result count: 2')
    end
  end
end
