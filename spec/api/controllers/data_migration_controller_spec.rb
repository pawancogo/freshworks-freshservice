# frozen_string_literal: true
require_relative '../../spec_helper'
require_relative '../../support/itil/bo_lego_helper'

RSpec.describe DataMigrationController, type: :controller, v2_controller: true do
  include ControllerTestHelper
  include ::Ticket::TicketFieldsTestHelper
  include Ticket::TicketFieldsSpecHelper
  include Catalog::ItemHelper
  include ControllerTestHelper
  include Ticket::TicketFieldsSpecHelper
  include WorkspaceTestHelper
  include Task::Filters
  include WorkspaceHelper
  include DataMigrationConstants
  include DataMigrationHelper
  include Itil::BoLegoHelper

  before do
    setup
    stub_private_api
    allow(controller).to receive(:esm_allowed?).and_return(true)
    allow_any_instance_of(User).to receive(:user_workspaces).and_return(Account.current.workspaces)
  end

  def field_ws_mapping(type, wks, options = {})
    create_custom_field_ticket(random_ticket_field_label(30), type, {workspace_id: wks.display_id}.merge(options))
  end

  def nested_field_ws_mapping(ws)
    Thread.current["zenimport_#{Account.current.id}"] = true
    allow_any_instance_of(Helpdesk::TicketField).to receive(:import_id).and_return(123)
    field, nested_field = create_ticket_nested_field({workspace_id: ws.id})
    mapping = Helpdesk::TicketFieldWsMapping.find_by(position: field.position, field_id: field.id, workspace_id: ws.display_id)
    Helpdesk::TicketFieldWsMapping.create(position: field.position, field_id: field.id, workspace_id: ws.display_id) unless mapping
    return [field, nested_field]
  end

  def lookup_ws_mapping(**overrides)
    data_source = overrides.fetch(:data_source, LookupFields::Constants::DATA_SOURCES[4][0].to_s)
    field = create_lookup_field(overrides[:ws].id, data_source)
    mapping = Helpdesk::TicketFieldWsMapping.find_by(position: field.position, field_id: field.id, workspace_id: overrides[:ws].display_id)
    Helpdesk::TicketFieldWsMapping.create(position: field.position, field_id: field.id, workspace_id: overrides[:ws].display_id) unless mapping
    field
  end

  def create_service_item_with_custom_num_field(category_id, options = {})
    item = create_service_item(category_id, options)
    item.fields = [get_field({ type: :custom_big_number, label: options[:label], required: options[:required], visible_in_portal: options[:visible_in_portal] })]
    item.save!
    item
  end

  def lookup_ws_mapping_with_custom_object(workspace, bo_id)
    field = create_lookup_field(workspace.id, "bo_#{bo_id}", { bo_id: bo_id })
    mapping = Helpdesk::TicketFieldWsMapping.find_by(position: field.position, field_id: field.id, workspace_id: workspace.display_id)
    Helpdesk::TicketFieldWsMapping.create(position: field.position, field_id: field.id, workspace_id: workspace.display_id) unless mapping
    field
  end

  def create_service_item_with_custom_date_time_field(category_id, options = {})
    item = create_service_item(category_id, options)
    item.fields = [get_field({label: options[:field_label], type: :custom_date_time, generate_id: :true, required: false})]
    item.save!
    item
  end

  def create_service_item_with_custom_date_only_field(category_id, options = {})
    item = create_service_item(category_id, options)
    item.fields = [get_field({label: options[:field_label], type: :custom_date_time, generate_id: :true, required: false, date_only: true})]
    item.save!
    item
  end

  def create_sr_ticket(item, ws)
    sr = create_service_request({workspace_id: ws.display_id, status: 4})
    create_catalog_requested_item(sr.id, item.id, nil, nil)
  end

  context 'when data migration validate is triggered' do
    let(:mi_ticket_fields) { ['Major incident type', 'Business impact', 'Impacted locations', 'No. of customers impacted'] }
    before do
      login_admin
      @source_ws = Workspace.primary_workspace.make_current
      @target_ws = create_workspace({primary: false})
      @source_ws.clear_all_ticket_custom_fields
      @target_ws.clear_all_ticket_custom_fields
    end

    it 'should return the name change of api matched ticket fields when source and target fields are api matched' do
      field1 = field_ws_mapping(:text, @source_ws)
      field2 = field_ws_mapping(:text, @target_ws)
      field2.api_name = field1.api_name
      field2.save!
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response_body = JSON.parse(response.body)
      expect(response_body['ticket_fields_diff']).to match_array([{ old_name: field1.label, new_name: field2.label }.transform_keys(&:to_s)])
    end

    it 'should return the missing ticket fields when source and target fields are matched by api_name' do
      field1 = field_ws_mapping(:text, @source_ws)
      field2 = field_ws_mapping(:text, @source_ws)
      field3 = field_ws_mapping(:text, @target_ws)
      field3.api_name = field1.api_name
      field3.save!
      mi_ticket_fields.push(field2.label)
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response_body = JSON.parse(response.body)
      expect(response_body['ticket_fields']).to match_array(mi_ticket_fields)
    end

    it 'should return the missing ticket fields when source and target fields are matched by api_name but having different datatype' do
      field1 = field_ws_mapping(:number, @source_ws)
      field2 = field_ws_mapping(:text, @source_ws)
      field3 = field_ws_mapping(:text, @target_ws)
      field3.api_name = field1.api_name
      field3.label = field2.label
      field3.save!
      mi_ticket_fields.push(field1.label)
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response_body = JSON.parse(response.body)
      expect(response_body['ticket_fields']).to match_array(mi_ticket_fields)
    end

    it 'should return the missing ticket fields when source and target fields are present' do
      field1 = field_ws_mapping(:text, @source_ws)
      field2 = field_ws_mapping(:text, @source_ws)
      field3 = field_ws_mapping(:text, @target_ws)
      field3.label = field1.label
      field3.save!
      mi_ticket_fields.push(field2.label)
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response_body = JSON.parse(response.body)
      expect(response_body['ticket_fields']).to match_array(mi_ticket_fields)
    end

    it 'should ignore content field and should not show in missing fields ' do
      field1 = field_ws_mapping(:text, @source_ws)
      field1.field_type = 'custom_content'
      field1.save!(validate: false)
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response_body = JSON.parse(response.body)
      expect(response_body['ticket_fields']).to match_array(mi_ticket_fields)
    end

    it 'should return empty array when both source and target fields are not present' do
      allow_any_instance_of(Workspace).to receive(:all_ticket_custom_fields).and_return([])
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response_body = JSON.parse(response.body)
      expect(response_body['ticket_fields']).to match_array([])
    end

    it 'should return bad request when any of the mandatory fields are not present' do
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id }, format: :json)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should return bad request when status does not include resolved/closed with fallback' do
      allow_any_instance_of(Account).to receive(:restrict_open_mig?).and_return(true)
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}, {'value': '2', 'condition': 'status', 'operator': 'is', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should return bad request when status is not present with fallback' do
      allow_any_instance_of(Account).to receive(:restrict_open_mig?).and_return(true)
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should validate successfully when status includes resolved/closed with fallback' do
      allow_any_instance_of(Account).to receive(:restrict_open_mig?).and_return(true)
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should return missing fields from source when target fields are not present' do
      field1 = field_ws_mapping(:text, @source_ws)
      field2 = field_ws_mapping(:text, @source_ws)
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response_body = JSON.parse(response.body)
      mi_ticket_fields.push(field1.label, field2.label)
      expect(response_body['ticket_fields']).to match_array(mi_ticket_fields)
    end

    it 'should return all fields including nested_fields' do
      field1 = lookup_ws_mapping(ws: @source_ws)
      field2, nested_field1 = nested_field_ws_mapping(@source_ws)
      field4 = lookup_ws_mapping(ws: @target_ws)
      field4.label = field1.label
      field4.save!
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response_body = JSON.parse(response.body)
      expect(response_body['ticket_fields']).to match_array(mi_ticket_fields)
    ensure
      Thread.current["zenimport_#{Account.current.id}"] = false
    end

    it 'should not return any lookup fields that has data source as custom object' do
      @account.enable_ticket_custom_lookup!

      test_bo1 = create_business_object({'id' => '123', 'title' => 'dummy_bo1', 'workspace_id' => @source_ws.display_id})
      test_bo2 = create_business_object({'id' => '234', 'title' => 'dummy_bo1', 'workspace_id' => @target_ws.display_id})

      lookup_field1 = lookup_ws_mapping_with_custom_object(@source_ws, test_bo1.id)
      lookup_field2 = lookup_ws_mapping_with_custom_object(@target_ws, test_bo2.id)

      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)

      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response_body = JSON.parse(response.body)
      expect(response_body['ticket_fields']).to match_array(mi_ticket_fields)
    ensure
      lookup_field1&.destroy
      lookup_field2&.destroy
      @account.clear_ticket_custom_lookup!
      Thread.current["zenimport_#{Account.current.id}"] = false
    end
  end

  context 'Saving Filter Conditions via POST and Fetching via GET' do
    before do
      global_ws = create_workspaces({template_type: Workspace::TEMPLATE_TYPE[:global], display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID})
      @source_ws = create_workspaces({primary: true})
      @source_ws.make_current
      @target_ws = create_workspaces({primary: false})
      role_with_manage_users = create_role(name: "role_withAccess_#{SecureRandom.hex(6)}")
      user = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{role_id: role_with_manage_users.id, workspace_id: global_ws.display_id}, {role_id: role_with_manage_users.id, workspace_id: @source_ws.display_id}]}).user
      user.workspace_privileges.find_or_initialize_by(workspace_id: @source_ws.display_id).tap(&:save!)
      login_as(user)
    end

    it 'should save updated filter conditions to Redis via POST and return JSON response' do
      post(:filter_condition, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{ 'value': '2', 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, { 'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default' }],
                                        conditions: [ {'fieldName': 'status', 'selectedFieldChoice':[{ 'value': 'status', 'fieldType': 'default_status', 'domType': 'dropdown', 'options': [{ 'id': '4', 'name': 'Resolved' }, { 'id': '5', 'name': 'Closed' }] }]}]}, format: :json)
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should not save updated filter conditions to Redis via POST and return JSON response, when other than ticket module is passed.' do
      data_migration_delegator = DataMigrationDelegator.new(module: 'problem', filter: [{ type: 'custom_field', condition: 'field1' }])
      expect(data_migration_delegator).to be_valid
    end

    it 'should not save updated filter conditions to Redis via POST, when other than ticket and task module is passed' do
      post(:filter_condition, params: { module: 'problem', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{ 'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, { 'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default' }],
                                        conditions: [ {'fieldName': 'status', 'selectedFieldChoice':[{ 'value': 'status', 'fieldType': 'default_status', 'domType': 'dropdown', 'options': [{ 'id': '4', 'name': 'Resolved' }, { 'id': '5', 'name': 'Closed' }] }]}]}, format: :json)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should not save the set conditions when target workspace is deleted' do
      target_ws_id = @target_ws.display_id
      @target_ws.update(state: Workspace::WORKSPACE_STATE[:archived])
      post(:filter_condition, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: target_ws_id, filter: [{ 'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, { 'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default' }],
                                        conditions: [ {'fieldName': 'status', 'selectedFieldChoice':[{ 'value': 'status', 'fieldType': 'default_status', 'domType': 'dropdown', 'options': [{ 'id': '4', 'name': 'Resolved' }, { 'id': '5', 'name': 'Closed' }] }]}]}, format: :json)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['errors'].first['message']).to eq('Target Workspace does not exist. Review the condition.')
    end

    it 'should save updated filter conditions to Redis via POST and return JSON response, when target ws does not exist' do
      allow(Workspace).to receive(:exists?).with(display_id: @source_ws.display_id).and_return(true)
      allow(Workspace).to receive(:exists?).with(display_id: 0).and_return(true)
      post(:filter_condition, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: 0, filter: [{ 'value': '2', 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, { 'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default' }],
                                        conditions: [ {'fieldName': 'status', 'selectedFieldChoice':[{ 'value': 'status', 'fieldType': 'default_status', 'domType': 'dropdown', 'options': [{ 'id': '4', 'name': 'Resolved' }, { 'id': '5', 'name': 'Closed' }] }]}]}, format: :json)
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should save updated filter conditions to Redis via POST and return JSON response' do
      post(:filter_condition, params: { module: 'task', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{ 'value': '2', 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, { 'value': '3', 'condition': 'status', 'operator': 'is', 'type': 'default' }], conditions: [ {'fieldName': 'status', 'selectedFieldChoice':[{ 'value': 'status', 'fieldType': 'default_status', 'domType': 'dropdown', 'options': [{ 'id': '3', 'name': 'Completed' }] }]}]}, format: :json)
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'save set condition validation for supported modules' do
      post(:filter_condition, params: { module: 'problem', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, conditions: [{'fieldName': 'status', 'selectedFieldChoice':[{ 'value': 'status', 'fieldType': 'default_status', 'domType': 'dropdown', 'options': [{ 'id': '3', 'name': 'Completed' }] }]}]}, format: :json)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'save set condition validation for source workspace id and target workspace id' do
      post(:filter_condition, params: { module: 'ticket', source_workspace_id: Faker::Number.number(digits: 5) , target_workspace_id: Faker::Number.number(digits: 5), filter: [{ 'value': '2', 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, { 'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default' }], conditions: [{'fieldName': 'status', 'selectedFieldChoice':[{ 'value': 'status', 'fieldType': 'default_status', 'domType': 'dropdown', 'options': [{ 'id': '4', 'name': 'Resolved' }, { 'id': '5', 'name': 'Closed' }] }]}]}, format: :json)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'condition not present' do
      post(:filter_condition, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{ 'value': '2', 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, { 'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default' }], conditions: [ ]}, format: :json)
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'condition length greater than 2k' do
      post(:filter_condition, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{ 'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, { 'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default' }], conditions: [{'fieldName': 'status', 'selectedFieldChoice':[{ 'value': 'status', 'fieldType': 'default_status', 'domType': 'dropdown', 'options': [{ 'id': '4', 'name': 'Resolved' }, { 'id': '5', 'name': 'Closed' }] }]}] * 20001}, format: :json)
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should throw error when condition are in arrays and length crosses 2000' do
      post(:filter_condition, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{ 'value': '2', 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, { 'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default' }],
                                        conditions: [ {'fieldName': 'requester_id', 'conditionName': 'is_in', 'conditionalField': 'autocomplete', 'value': [{'value': 't' * 3000, 'email': 'testone@yopmail.com'}]}]}, format: :json)
      response_body = JSON.parse(response.body)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(response_body['errors'].first['message']).to eq('Conditions length should not exceed 2000 characters')
    end

    it 'should throw error when condition are is in string and length crosses 2000' do
      post(:filter_condition, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{ 'value': '2', 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, { 'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default' }],
                                        conditions: [ { 'value': 'a' * 3000, 'conditionName': 'is', 'fieldName': 'priority' } ]}, format: :json)
      response_body = JSON.parse(response.body)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(response_body['errors'].first['message']).to eq('Conditions length should not exceed 2000 characters')
    end

    it 'should throw error when condition is in date format and length crosses 2000' do
      post(:filter_condition, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{ 'value': '2', 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, { 'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default' }],
                                        conditions: [ { 'value': { 'from': 'a' * 3000, 'to': '2025-09-15T18:30:00.000Z' }, 'conditionName': 'is_greater_than', 'conditionalField': 'date', 'fieldName': 'planned_end_date' } ]}, format: :json)
      response_body = JSON.parse(response.body)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(response_body['errors'].first['message']).to eq('Conditions length should not exceed 2000 characters')
    end

    it 'should throw error when condition value is a hash with value key and length crosses 2000' do
      post(:filter_condition, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{ 'value': '2', 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, { 'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default' }],
                                        conditions: [ { 'value': { 'value': 'a' * 3000 }, 'conditionName': 'is', 'fieldName': 'custom_field' } ]}, format: :json)
      response_body = JSON.parse(response.body)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(response_body['errors'].first['message']).to eq('Conditions length should not exceed 2000 characters')
    end

    it 'should throw error when condition value is neither string nor hash and to_s length crosses 2000' do
      large_array = Array.new(2000) { |i| "item_#{i}_with_long_name_#{'x' * 10}" }
      post(:filter_condition, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{ 'value': '2', 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, { 'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default' }],
                                        conditions: [ { 'value': large_array, 'conditionName': 'is', 'fieldName': 'array_field' } ]}, format: :json)
      response_body = JSON.parse(response.body)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(response_body['errors'].first['message']).to eq('Conditions length should not exceed 2000 characters')
    end

    it 'should successfully save when condition value is a hash with value key and length does not exceed 2000' do
      post(:filter_condition, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{ 'value': '2', 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, { 'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default' }],
                                        conditions: [ { 'value': { 'value': 'short_value' }, 'conditionName': 'is', 'fieldName': 'custom_field' } ]}, format: :json)
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should successfully save when condition value is a hash without value key and without from/to keys' do
      post(:filter_condition, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{ 'value': '2', 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, { 'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default' }],
                                        conditions: [ { 'value': { 'other_key': 'some_value' }, 'conditionName': 'is', 'fieldName': 'custom_field' } ]}, format: :json)
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should successfully save when condition value is neither string nor hash and to_s length does not exceed 2000' do
      post(:filter_condition, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{ 'value': '2', 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, { 'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default' }],
                                        conditions: [ { 'value': 12345, 'conditionName': 'is', 'fieldName': 'numeric_field' } ]}, format: :json)
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should successfully save when total length does not exceed limit' do
      post(:filter_condition, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{ 'value': '2', 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, { 'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default' }],
                                        conditions: [ { 'value': 'a' * 100, 'conditionName': 'is', 'fieldName': 'priority' } ]}, format: :json)
      expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should fetch filter conditions from Redis via GET and return JSON response' do
      params = { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, conditions: [ {'fieldName': 'status', 'selectedFieldChoice':[{ 'value': 'status', 'fieldType': 'default_status', 'domType': 'dropdown', 'options': [{ 'id': '4', 'name': 'Resolved' }, { 'id': '5', 'name': 'Closed' }] }]}]}
      BaseRedis.set_key(Itil::RedisKeys::SAVE_CONDITION_REDIS_KEY % { account_id: @account.id, module: 'ticket' }, params.to_json)
      get(:fetch_filter_redis_key, params: {format: :json, module: 'ticket'})
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should fetch filter conditions from Redis via GET and return JSON response with module as task' do
      params = { module: 'task', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, conditions: [ {'fieldName': 'status', 'selectedFieldChoice':[{ 'value': 'status', 'fieldType': 'default_status', 'domType': 'dropdown', 'options': [{ 'id': '5', 'name': 'Completed' }] }]}]}
      BaseRedis.set_key(Itil::RedisKeys::SAVE_CONDITION_REDIS_KEY % { account_id: @account.id, module: 'task' }, params.to_json)
      get(:fetch_filter_redis_key, params: {format: :json, module: 'task'})
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end
  end

  context 'data migration validation for catalog item fields' do
    before do
      global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @source_ws = Workspace.primary_workspace
      @source_ws.make_current
      @target_ws = create_workspaces({primary: false, display_id: @source_ws.display_id + 1})
      role_with_manage_agents = create_role(name: "role_withAccess_#{SecureRandom.hex(6)}", privilege_list: %w[manage_agents])
      user = add_agent_to_account(@account, {first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{role_id: role_with_manage_agents.id, workspace_id: global_ws.display_id}, {role_id: role_with_manage_agents.id, workspace_id: @source_ws.display_id}]}).user
      user.workspace_privileges.find_or_initialize_by(workspace_id: @source_ws.display_id).tap(&:save!)
      allow_any_instance_of(User).to receive(:privileged_workspaces_groups_by_scope).and_return({ all: { ws: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, @target_ws.display_id ]}})
      login_as(user)
      @source_category = create_service_category(nil, name: 'category1', workspace_id: @source_ws.display_id)
      @target_category = create_service_category(nil, name: 'category1', workspace_id: @target_ws.display_id)
    end

    it 'should return the service item name change when api name is matched' do
      source_item = create_service_item(@source_category.id, {name: 'category1-item1', item_type: 1, workspace_id: @source_ws.display_id})
      target_item = create_service_item(@target_category.id, {name: 'category1-item2', item_type: 1, workspace_id: @target_ws.display_id})
      target_item.api_name = source_item.api_name
      target_item.save(validate: false)
      create_sr_ticket(source_item, @source_ws)
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)
      response_body = JSON.parse(response.body)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(response_body['service_item_diff']).to eq([{category_name: @target_category.name, old_name: source_item.name, new_name: target_item.name, field_diff: []}.transform_keys(&:to_s)])
    end

    it 'should return the empty array if service item api or name does not match' do
      source_item = create_service_item(@source_category.id, {name: 'category1-item1', item_type: 1, workspace_id: @source_ws.display_id})
      target_item = create_service_item(@target_category.id, {name: 'category1-item2', item_type: 1, workspace_id: @target_ws.display_id})
      target_item.save(validate: false)
      create_sr_ticket(source_item, @source_ws)
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)
      response_body = JSON.parse(response.body)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(response_body['service_item_diff']).to eq([])
    end

    it 'should return the name change of catalog item fields if they match' do
      source_item = create_service_item_with_custom_num_field(@source_category.id, {name: 'category1-item1', item_type: 1, workspace_id: @source_ws.display_id, label: 'cf_item1_1'})
      target_item = create_service_item_with_custom_num_field(@target_category.id, {name: 'category1-item2', item_type: 1, workspace_id: @target_ws.display_id, label: 'cf_item1_1'})
      target_item.name = source_item.name
      target_item.fields[0].update_values(label: 'cf_item1_2')
      target_item.save(validate: false)
      create_sr_ticket(source_item, @source_ws)
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)
      response_body = JSON.parse(response.body)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(response_body['service_item_diff'][0]['field_diff']).to eq([{old_name: source_item.fields[0].label, new_name: target_item.fields[0].label}.transform_keys(&:to_s)])
    end

    it 'should return empty array if the item type does not match with destination ws' do
      source_item = create_service_item_with_custom_num_field(@source_category.id, {name: 'category1-item1', item_type: 1, workspace_id: @source_ws.display_id, label: 'cf_item1_1'})
      target_item = create_service_item_with_custom_num_field(@target_category.id, {name: 'category1-item1', item_type: 2, workspace_id: @target_ws.display_id, label: 'cf_item1_1'})
      target_item.fields[0].update_values(label: 'cf_item1_2')
      target_item.save(validate: false)
      create_sr_ticket(source_item, @source_ws)
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)
      response_body = JSON.parse(response.body)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(response_body['service_item_diff']).to eq([])
    end

    it 'should return the name change of sr fields if destination type is also loaner' do
      source_item = create_service_item_with_custom_num_field(@source_category.id, {name: 'category1-item1', item_type: 2, workspace_id: @source_ws.display_id, label: 'cf_item1_1'})
      target_item = create_service_item_with_custom_num_field(@target_category.id, {name: 'category1-item1', item_type: 2, workspace_id: @target_ws.display_id, label: 'cf_item1_1'})
      target_item.fields.first.update_values(label: 'cf_item1_2')
      target_item.save(validate: false)
      create_sr_ticket(source_item, @source_ws)
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)
      response_body = JSON.parse(response.body)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(response_body['service_item_diff'][0]['field_diff']).to eq([{old_name: source_item.fields[0].label, new_name: target_item.fields[0].label}.transform_keys(&:to_s)])
    end

    it 'should list missing fields of catalog items that are not matching in both source and target' do
      source_item = create_service_item_with_custom_num_field(@source_category.id, {name: 'category1-item1', item_type: 1, workspace_id: @source_ws.display_id})
      target_item = create_service_item_with_custom_num_field(@target_category.id, {item_type: 1, workspace_id: @target_ws.display_id})
      target_item.name = source_item.name
      target_item.save(validate: false)
      create_sr_ticket(source_item, @source_ws)
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)
      response_body = JSON.parse(response.body)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(response_body['sr_fields']).to include("#{@source_ws.name} / #{@source_category.name} / #{source_item.name} / #{source_item.fields.last.label}")
    end

    it 'should list missing fields of catalog items that are matching in both source and target - date/dateonly' do
      source_item = create_service_item_with_custom_date_time_field(@source_category.id, {name: 'category1-item1', item_type: 1, workspace_id: @source_ws.display_id, field_label: 'test field1'})
      target_item = create_service_item_with_custom_date_only_field(@target_category.id, {item_type: 1, workspace_id: @target_ws.display_id, field_label: 'test field1'})
      target_item.name = source_item.name
      target_item.save(validate: false)
      create_sr_ticket(source_item, @source_ws)
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)
      response_body = JSON.parse(response.body)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(response_body['sr_fields']).to include("#{@source_ws.name} / #{@source_category.name} / #{source_item.name} / test field1")
    end

    it 'should list missing fields of catalog items when we have both api and name match in source' do
      source_item1 = create_service_item(@source_category.id, {name: 'category1-item1', item_type: 1, workspace_id: @source_ws.display_id})
      source_item2 = create_service_item_with_custom_num_field(@source_category.id, {name: 'category1-item2', item_type: 1, workspace_id: @source_ws.display_id, label: 'ci_field_1'})
      target_item = create_service_item_with_custom_num_field(@target_category.id, {name: 'category1-item1', item_type: 1, workspace_id: @target_ws.display_id, label: 'ci_field_1'})
      target_item.name = source_item2.name
      target_item.fields.last.label = 'ci_field_2'
      target_item.save(validate: false)
      create_sr_ticket(source_item1, @source_ws)
      create_sr_ticket(source_item2, @source_ws)
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)
      response_body = JSON.parse(response.body)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expected_result = [
        { category_name: @source_category.name, old_name: source_item1.name, new_name: target_item.name, field_diff: []}.transform_keys(&:to_s),
        { category_name: @source_category.name, old_name: source_item2.name, new_name: target_item.name, field_diff: [{old_name: source_item2.fields.last.label, new_name: target_item.fields.last.label}.transform_keys(&:to_s)]}.transform_keys(&:to_s)
      ]
      expect(response_body['service_item_diff']).to eq(expected_result)
    end

    it 'should only match with one of the target which has same category there there is same name for both target item' do
      sr1 = create_service_item_with_custom_num_field(@source_category.id, {name: 'category1-item1', item_type: 1, workspace_id: @source_ws.display_id, label: 'ci_field_1'})
      ct2 = create_service_category(nil, name: 'category2', workspace_id: @target_ws.display_id)
      sr2 = create_service_item(@target_category.id, {name: 'category1-item2', item_type: 1, workspace_id: @target_ws.display_id})
      sr3 = create_service_item(ct2.id, {name: 'category2-item3', item_type: 1, workspace_id: @target_ws.display_id})
      sr2.name = sr1.name
      sr3.name = sr1.name
      sr2.save(validate: false)
      sr3.save(validate: false)
      create_sr_ticket(sr1, @source_ws)
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)
      response_body = JSON.parse(response.body)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(response_body['sr_fields']).to include("#{@source_ws.name} / #{@source_category.name} / #{sr1.name} / #{sr1.fields.first.label}")
    end

    it 'should consider both source item  in source ws if there is a same name and different category in target' do
      ct2 = create_service_category(nil, name: 'category2', workspace_id: @source_ws.display_id)
      sr1 = create_service_item_with_custom_num_field(@source_category.id, {name: 'category1-item1', item_type: 1, workspace_id: @source_ws.display_id, label: 'ci_field_1'})
      sr2 = create_service_item_with_custom_num_field(ct2.id, {name: 'category2-item2', item_type: 1, workspace_id: @source_ws.display_id, label: 'ci_field_2'})
      ct3 = create_service_category(nil, name: 'category2', workspace_id: @target_ws.display_id)
      sr3 = create_service_item(ct3.id, {name: 'category1-item3', item_type: 1, workspace_id: @target_ws.display_id})
      sr1.name = sr3.name
      sr2.name = sr3.name
      sr1.save(validate: false)
      sr2.save(validate: false)
      create_sr_ticket(sr1, @source_ws)
      create_sr_ticket(sr2, @source_ws)
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)
      response_body = JSON.parse(response.body)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(response_body['sr_fields']).to match_array(["#{@source_ws.name} / #{ct2.name} / #{sr2.name} / #{sr2.fields.first.label}", "#{@source_ws.name} / #{@source_category.name} / #{sr1.name} / #{sr1.fields.first.label}"])
    end

    it 'should not list missing fields of catalog items that do not match in both source and target - date' do
      source_item = create_service_item_with_custom_date_only_field(@source_category.id, {name: 'category1-item1', item_type: 1, workspace_id: @source_ws.display_id, field_label: 'test field1'})
      target_item = create_service_item_with_custom_date_only_field(@target_category.id, {item_type: 1, workspace_id: @target_ws.display_id, field_label: 'test field1'})
      target_item.name = source_item.name
      target_item.save(validate: false)
      create_sr_ticket(source_item, @source_ws)
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)
      response_body = JSON.parse(response.body)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(response_body['sr_fields']).to eq([])
    end

    it 'should not list missing fields of catalog items that do not match in both source and target - lookup' do
      source_item = create_service_item_with_requester_lookup_fields(@source_category.id, {name: 'category1-item1', item_type: 1, workspace_id: @source_ws.display_id})
      target_item = create_service_item_with_agent_lookup_fields(@target_category.id, {item_type: 1, workspace_id: @target_ws.display_id})
      target_item.name = source_item.name
      target_item.fields.last.label = source_item.fields.last.label
      target_item.save(validate: false)
      create_sr_ticket(source_item, @source_ws)
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)
      response_body = JSON.parse(response.body)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(response_body['sr_fields']).to include("#{@source_ws.name} / #{@source_category.name} / #{source_item.name} / #{source_item.fields.last.label}")
    end

    it 'should return the missing field when api name is matched but field type is not' do
      source_item = create_service_item_with_custom_num_field(@source_category.id, {name: 'category1-item1', item_type: 1, workspace_id: @source_ws.display_id})
      target_item = create_service_item_with_custom_date_time_field(@target_category.id, {name: 'category1-item1', item_type: 1, workspace_id: @target_ws.display_id, field_label: 'test field1'})
      target_item.api_name = source_item.api_name
      target_item.fields.last.label = source_item.fields.last.label
      target_item.save(validate: false)
      create_sr_ticket(source_item, @source_ws)
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)
      response_body = JSON.parse(response.body)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(response_body['sr_fields']).to include("#{@source_ws.name} / #{@source_category.name} / #{source_item.name} / #{source_item.fields.last.label}")
    end

    it 'should list not missing fields of catalog items if items are not present' do
      source_item = create_service_item_with_requester_lookup_fields(@source_category.id, {name: 'category1-item1', item_type: 1, workspace_id: @source_ws.display_id})
      target_item = create_service_item_with_agent_lookup_fields(@target_category.id, {item_type: 1, workspace_id: @target_ws.display_id})
      create_sr_ticket(source_item, @source_ws)
      source_item.destroy!
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)
      response_body = JSON.parse(response.body)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(response_body['sr_fields']).to eq([])
    end

    it 'should list not missing fields of catalog items if fields are not present' do
      source_item = create_service_item(@source_category.id, {name: 'category1-item1', item_type: 1, workspace_id: @source_ws.display_id})
      target_item = create_service_item(@target_category.id, {item_type: 1, workspace_id: @target_ws.display_id})
      target_item.name = source_item.name
      target_item.save(validate: false)
      create_sr_ticket(source_item, @source_ws)
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)
      response_body = JSON.parse(response.body)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(response_body['sr_fields']).to eq([])
    end

    it 'should list not missing fields of catalog items if categories do not match' do
      new_category = create_service_category(nil, name: 'category2', workspace_id: @target_ws.display_id)
      source_item = create_service_item(@source_category.id, {name: 'category1-item1', item_type: 1, workspace_id: @source_ws.display_id})
      target_item = create_service_item(new_category.id, {item_type: 1, workspace_id: @target_ws.display_id})
      target_item.name = source_item.name
      target_item.save(validate: false)
      create_sr_ticket(source_item, @source_ws)
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)
      response_body = JSON.parse(response.body)
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(response_body['sr_fields']).to eq([])
    end

    it 'should skip fields_deleted and return the validate api error response, when problem module is passed' do
      field1 = field_ws_mapping(:text, @source_ws)
      field2 = field_ws_mapping(:text, @target_ws)
      field2.api_name = field1.api_name
      field2.save!
      params = { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, conditions: [ {'fieldName': 'status', 'selectedFieldChoice':[{ 'value': 'status', 'fieldType': 'default_status', 'domType': 'dropdown', 'options': [{ 'id': '4', 'name': 'Resolved' }, { 'id': '5', 'name': 'Closed' }] }]}]}
      BaseRedis.set_key(Itil::RedisKeys::SAVE_CONDITION_REDIS_KEY % { account_id: @account.id, module: 'ticket' }, params.to_json)
      post(:validate, params: { module: 'problem', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, filter: [{'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is', 'type': 'default'}, {'value': ['Service Request'], 'condition': 'ticket_type', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}], triggered_at: Time.zone.now }, format: :json)
      response_body = JSON.parse(response.body)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      expect(response_body['errors'].first['message']).to eq('Module type not supported')
    end

    it 'should return bad request when source and target workspace are the same' do
      params = { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, conditions: [ {'fieldName': 'status', 'selectedFieldChoice':[{ 'value': 'status', 'fieldType': 'default_status', 'domType': 'dropdown', 'options': [{ 'id': '4', 'name': 'Resolved' }, { 'id': '5', 'name': 'Closed' }] }]}]}
      BaseRedis.set_key(Itil::RedisKeys::SAVE_CONDITION_REDIS_KEY % { account_id: @account.id, module: 'ticket' }, params.to_json)
      post(:validate, params: { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @source_ws.display_id }, format: :json)
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
    end
  end

  context 'When data migration is triggered' do
    before(:each) do
      @admin_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
      login_as(@admin_agent)
      @source_ws = Workspace.primary_workspace
      @target_ws = create_workspace({primary: false})
      BaseRedis.remove_key(Itil::RedisKeys::WS_DATA_MIGRATION % { account_id: Account.current.id })
      Sidekiq::Worker.clear_all
    end

    it 'should trigger a data migration sidekiq job when redis key does not exist with module as ticket' do
      allow_any_instance_of(DataMigrationController).to receive(:validate_ticket_fields).and_return({ticket_fields_diff: [{old_name: 'Location', new_name: 'Region'}, {old_name: 'City', new_name: 'Town'}]})
      allow_any_instance_of(DataMigrationController).to receive(:validate_sr_fields).and_return({service_item_diff: [{category_name: 'Desktop', old_name: 'dell', new_name: 'hp'}, {category_name: 'Laptop', old_name: 'mac', new_name: 'apple'}]})
      Sidekiq::Testing.fake! do
        post(:trigger_migration, params: {'source_workspace_id': @source_ws.display_id,
                                          'target_workspace_id': @target_ws.display_id,
                                          'module': 'ticket',
                                          'filter': [{'value': [{'id':5002310293, 'name': 'Merin Jose'}], 'condition': 'requester_id', 'operator': 'is_in', 'type': 'default'}, {'value': ['2'], 'condition': 'status', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}],
                                          'count': 200,
                                          'triggered_at': Time.zone.now}, format: :json)
        expect(response).to have_http_status(202)
        expect(WorkspaceDataMigrationWorker.jobs.size).to(eq(1))
      end
    end

    it 'should not trigger a data migration job when another job is in progress/redis key exists' do
      Sidekiq::Testing.fake! do
        BaseRedis.set_key(Itil::RedisKeys::WS_DATA_MIGRATION % { account_id: Account.current.id }, { "total": 200, "completed": 100, "failed": 0, "job_id": "sxv-khjsk-hkw21s" }.to_json)
        post(:trigger_migration, params: {'source_workspace_id': @source_ws.display_id,
                                          'target_workspace_id': @target_ws.display_id,
                                          'module': 'ticket',
                                          'filter': [{'value': [{'id':5002310293, 'name': 'Merin Jose'}], 'condition': 'requester_id', 'operator': 'is_in', 'type': 'default'}, {'value': ['2'], 'condition': 'status', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}],
                                          'count': 200,
                                          'triggered_at': Time.zone.now}, format: :json)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(WorkspaceDataMigrationWorker.jobs.size).to(eq(0))
      end
    end

    it 'should not trigger a data migration job when failure reached threshold' do
      Sidekiq::Testing.fake! do
        begin
          failure_counter_key = "#{Itil::RedisKeys::WS_DATA_MIGRATION_FAILURE_COUNTER % { account_id: Account.current.id }}"
          BaseRedis.set_key(failure_counter_key, DataMigrationConstants::DATA_MIGRATION_BLOCK_THRESHOLD + 1)

          post(:trigger_migration, params: { 'source_workspace_id': @source_ws.display_id,
                                             'target_workspace_id': @target_ws.display_id,
                                             'module': 'ticket',
                                             'filter': [{ 'value': [{ 'id': 5002310293, 'name': 'Merin Jose' }], 'condition': 'requester_id', 'operator': 'is_in', 'type': 'default' }, { 'value': ['2'], 'condition': 'status', 'operator': 'is_in', 'type': 'default' }, { 'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default' }],
                                             'count': 200,
                                             'triggered_at': Time.zone.now }, format: :json)
          expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
          expect(WorkspaceDataMigrationWorker.jobs.size).to(eq(0))
          expect(response.body).to include('workspace_data_migration_blocked')
        end
      ensure
        BaseRedis.remove_key(failure_counter_key)
      end
    end

    it 'should not trigger data migration when any of the mandatory params not present' do
      Sidekiq::Testing.fake! do
        post(:trigger_migration, params: {'source_workspace_id': @source_ws.display_id,
                                          'module': 'ticket',
                                          'filter': [{'value': [{'id':5002310293, 'name': 'Merin Jose'}], 'condition': 'requester_id', 'operator': 'is_in', 'type': 'default'}, {'value': ['2'], 'condition': 'status', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}],
                                          'count': 200,
                                          'triggered_at': Time.zone.now}, format: :json)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(WorkspaceDataMigrationWorker.jobs.size).to(eq(0))
      end
    end

    it 'should not trigger data migration when status is not present' do
      Sidekiq::Testing.fake! do
        post(:trigger_migration, params: {'source_workspace_id': @source_ws.display_id,
                                          'target_workspace_id': @target_ws.display_id,
                                          'module': 'ticket',
                                          'filter': [{'value': [{'id':5002310293, 'name': 'Merin Jose'}], 'condition': 'requester_id', 'operator': 'is_in', 'type': 'default'}, {'value': ['2'], 'condition': 'status', 'operator': 'is_in', 'type': 'default'}],
                                          'count': 200,
                                          'triggered_at': Time.zone.now}, format: :json)
        expect(response).to have_http_status(202)
        expect(WorkspaceDataMigrationWorker.jobs.size).to(eq(1))
      end
    end

    it 'should return the trigger migration api error response, when set condition fields validation is failed' do
      allow_any_instance_of(DataMigrationController).to receive(:validate_ticket_fields).and_return({ticket_fields_diff: [{old_name: 'Location', new_name: 'Region'}, {old_name: 'City', new_name: 'Town'}]})
      allow_any_instance_of(DataMigrationController).to receive(:validate_sr_fields).and_return({service_item_diff: [{category_name: 'Desktop', old_name: 'dell', new_name: 'hp'}, {category_name: 'Laptop', old_name: 'mac', new_name: 'apple'}]})
      Sidekiq::Testing.fake! do
        post(:trigger_migration, params: {'source_workspace_id': @source_ws.display_id,
                                          'target_workspace_id': @target_ws.display_id,
                                          'module': 'ticket',
                                          'filter': [{'value': '1', 'condition': 'test100', 'operator': 'is_in', 'type': 'custom_field'}, {'value': ['2'], 'condition': 'status', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}],
                                          'count': 200,
                                          'triggered_at': Time.zone.now}, format: :json)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        response_body = JSON.parse(response.body)
        expect(JSON.parse(response_body['errors'].first['message'])['error']).to eq('One or more fields have been deleted. Review the condition.')
      end
    end

    it 'should not trigger data migration when problem module is passed' do
      params = { module: 'problem', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, conditions: [ {'fieldName': 'status', 'selectedFieldChoice':[{ 'value': 'status', 'fieldType': 'default_status', 'domType': 'dropdown', 'options': [{ 'id': '4', 'name': 'Resolved' }, { 'id': '5', 'name': 'Closed' }] }]}]}
      BaseRedis.set_key(Itil::RedisKeys::SAVE_CONDITION_REDIS_KEY % { account_id: @account.id, module: 'ticket' }, params.to_json)
      Sidekiq::Testing.fake! do
        post(:trigger_migration, params: {'source_workspace_id': @source_ws.display_id,
                                          'target_workspace_id': @source_ws.display_id,
                                          'module': 'problem',
                                          'filter': [{'value': [{'id':5002310293, 'name': 'Merin Jose'}], 'condition': 'requester_id', 'operator': 'is_in', 'type': 'default'}, {'value': ['2'], 'condition': 'status', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}],
                                          'count': 200,
                                          'triggered_at': Time.zone.now}, format: :json)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        response_body = JSON.parse(response.body)
        expect(response_body['errors'].first['message']).to eq('Module type not supported')
      end
    end

    it 'should not trigger data migration when source and target params are the same' do
      params = { module: 'ticket', source_workspace_id: @source_ws.display_id, target_workspace_id: @target_ws.display_id, conditions: [ {'fieldName': 'status', 'selectedFieldChoice':[{ 'value': 'status', 'fieldType': 'default_status', 'domType': 'dropdown', 'options': [{ 'id': '4', 'name': 'Resolved' }, { 'id': '5', 'name': 'Closed' }] }]}]}
      BaseRedis.set_key(Itil::RedisKeys::SAVE_CONDITION_REDIS_KEY % { account_id: @account.id, module: 'ticket' }, params.to_json)
      Sidekiq::Testing.fake! do
        post(:trigger_migration, params: {'source_workspace_id': @source_ws.display_id,
                                          'target_workspace_id': @source_ws.display_id,
                                          'module': 'ticket',
                                          'filter': [{'value': [{'id':5002310293, 'name': 'Merin Jose'}], 'condition': 'requester_id', 'operator': 'is_in', 'type': 'default'}, {'value': ['2'], 'condition': 'status', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}],
                                          'count': 200,
                                          'triggered_at': Time.zone.now}, format: :json)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(WorkspaceDataMigrationWorker.jobs.size).to(eq(0))
      end
    end
  end

  context '#trigger_migration' do
    before(:each) do
      @admin_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
      login_as(@admin_agent)
      @source_ws = Workspace.primary_workspace
      @target_ws = create_workspace({primary: false})
      BaseRedis.remove_key(Itil::RedisKeys::WS_DATA_MIGRATION % { account_id: Account.current.id })
      Sidekiq::Worker.clear_all
      DataMigrationController.skip_before_action :persist_data, only: [:trigger_migration]
      @migration_history = double('MigrationHistory', id: '345345345342342')
      controller.instance_variable_set(:@migration_history, @migration_history)
    end

    it 'should trigger data migration and return the target workspace as nil in status when target ws display id does not exist' do
      ws = Account.current.workspaces.visible.find_by(display_id: @target_ws.display_id)
      ws.display_id = @target_ws.display_id + 1000
      allow_any_instance_of(DataMigrationController).to receive(:get_workspace).and_return(ws)
      allow_any_instance_of(DataMigrationController).to receive(:validate_ticket_fields).and_return({ticket_fields_diff: [{old_name: 'Location', new_name: 'Region'}, {old_name: 'City', new_name: 'Town'}]})
      allow_any_instance_of(DataMigrationController).to receive(:validate_sr_fields).and_return({service_item_diff: [{category_name: 'Desktop', old_name: 'dell', new_name: 'hp'}, {category_name: 'Laptop', old_name: 'mac', new_name: 'apple'}]})
      Sidekiq::Testing.fake! do
        post(:trigger_migration, params: {'source_workspace_id': @source_ws.display_id,
                                          'target_workspace_id': @target_ws.display_id,
                                          'module': 'ticket',
                                          'filter': [{'value': [{'id':5002310293, 'name': 'Merin Jose'}], 'condition': 'requester_id', 'operator': 'is_in', 'type': 'default'}, {'value': ['2'], 'condition': 'status', 'operator': 'is_in', 'type': 'default'}, {'value': '4', 'condition': 'status', 'operator': 'is', 'type': 'default'}],
                                          'count': 200,
                                          'triggered_at': Time.zone.now}, format: :json)
        expect(response).to have_http_status(202)
        expect(DataMigrationStatus.fetch&.target_workspace).to be_nil
      end
    end
  end

  context 'when data migration status is fetched' do
    before_all do
      @admin_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
      @admin_agent.make_current
    end

    before do
      login_as(@admin_agent)
    end

    it 'should return success response when redis key is set' do
      BaseRedis.set_key(Itil::RedisKeys::WS_DATA_MIGRATION % { account_id: Account.current.id }, { "total": 200, "completed": 50, "failed": 50, "job_id": 'sxv-khjsk-hkw21s', "status": 1, module: 'ticket' }.to_json)
      DataMigrationStatus.fetch&.update_progress(100, 0)
      get(:migration_status, params: controller_params[:params])
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response_data = JSON.parse(response.body)
      expect(response_data['progress_percentage']).to eq(50.0)
    end

    it 'should return success response and completed when migration is complete' do
      BaseRedis.set_key(Itil::RedisKeys::WS_DATA_MIGRATION % { account_id: Account.current.id }, { "total": 200, "completed": 200, "failed": 0, "job_id": 'sxv-khjsk-hkw21s', "status": 2, module: 'ticket' }.to_json)
      DataMigrationStatus.fetch&.complete
      get(:migration_status, params: controller_params[:params])
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response_data = JSON.parse(response.body)
      expect(response_data['progress_percentage']).to eq(100.0)
    end

    it 'should return not-triggered status response when redis key is not present' do
      BaseRedis.remove_key(Itil::RedisKeys::WS_DATA_MIGRATION % { account_id: Account.current.id })
      get(:migration_status, params: controller_params[:params])
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response_data = JSON.parse(response.body)
      expect(response_data['status']).to eq(0)
      expect(response_data['progress_percentage']).to eq(0)
    end

    it 'should return percentage as 0 when total count is 0' do
      BaseRedis.set_key(Itil::RedisKeys::WS_DATA_MIGRATION % { account_id: Account.current.id }, { "total": 0, "completed": 0, "failed": 0, "job_id": 'sxv-khjsk-hkw21s', "status": 1, module: 'ticket' }.to_json)
      DataMigrationStatus.fetch&.error
      get(:migration_status, params: controller_params[:params])
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response_data = JSON.parse(response.body)
      expect(response_data['progress_percentage']).to eq(0)
    end

    it 'should return ticket module which is currently migrating, when tickets are migrating' do
      BaseRedis.set_key(Itil::RedisKeys::WS_DATA_MIGRATION % { account_id: Account.current.id }, { "total": 200, "completed": 100, "failed": 0, "job_id": 'sxv-khjsk-hkw21s', "status": 1, module: 'ticket', target_workspace: 'HR' }.to_json)
      DataMigrationStatus.fetch&.update_progress(100, 0)
      get(:migration_status, params: controller_params[:params])
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response_data = JSON.parse(response.body)
      expect(response_data['module']).to eq('ticket')
      expect(response_data['target_workspace']).to eq('HR')
    end

    it 'should return task module which is currently migrating, when tasks are migrating' do
      BaseRedis.set_key(Itil::RedisKeys::WS_DATA_MIGRATION % { account_id: Account.current.id }, { "total": 200, "completed": 100, "failed": 0, "job_id": 'sxv-khjsk-hkw21s', "status": 1, module: 'task', target_workspace: 'Legal' }.to_json)
      DataMigrationStatus.fetch&.update_progress(100, 0)
      get(:migration_status, params: controller_params[:params])
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response_data = JSON.parse(response.body)
      expect(response_data['module']).to eq('task')
      expect(response_data['target_workspace']).to eq('Legal')
    end

    it 'should return module as nil, when migration is completed or not started' do
      BaseRedis.set_key(Itil::RedisKeys::WS_DATA_MIGRATION % { account_id: Account.current.id }, { "total": 200, "completed": 200, "failed": 0, "job_id": 'sxv-khjsk-hkw21s', "status": 1, module: 'ticket', target_workspace: 'HR' }.to_json)
      DataMigrationStatus.fetch&.complete
      DataMigrationStatus.fetch&.purge
      get(:migration_status, params: controller_params[:params])
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response_data = JSON.parse(response.body)
      expect(response_data['module']).to eq(nil)
      expect(response_data['target_workspace']).to eq(nil)
    end
  end

  context 'Index of data migration' do
    before(:each) do
      @admin_agent = add_test_agent(@account, role: Role.find_by(name: 'Account Admin').id)
      @admin_agent.make_current
      args = {
          account_id: Account.current.id,
          migration_type: 'ticket',
          created_by: User.current,
          status: 4,
          total_count: 100,
          triggered_at: Time.now,
          source_workspace_id: 2,
          target_workspace_id: 4,
          config: {"filter_hash": [{"value":[{"id":5002310293,"name":"Merin Jose"}],"condition":"requester_id","operator":"is_in","type":"default"}]}
      }

      migration_history = DataMigration.new(args)
      migration_history.save!
    end

    it 'should return all migrations for index' do
      allow_any_instance_of(DataMigrationController).to receive(:check_user_workspace).and_return(true)
      allow_any_instance_of(DataMigrationController).to receive(:allowed_to_access?).and_return(true)
      get(:index, controller_params(module: "ticket"))
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      response_data = JSON.parse(response.body)
      data_migrations = Account.current.data_migrations
      expect(response_data["data_migrations"].size).to eq( data_migrations.count)
      expect(response_data["data_migrations"][0]["source_workspace_id"]).to eq(data_migrations.last.source_workspace_id)
      expect(response_data["data_migrations"][0]["target_workspace_id"]).to eq(data_migrations.last.target_workspace_id)
    end
  end

  context 'when workspace filter fields is triggered' do
    before do
      @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @primary_ws = create_ws_with_ticket_field_mapping(primary: true)
      @primary_ws.make_current
      allow(controller).to receive(:esm_allowed?).and_return(true)
    end

    it 'should return the filter component response' do
      params = { workspace_id: @primary_ws.display_id, module: 'ticket' }
      lookup_field = create_lookup_field(@primary_ws.display_id)
      mapping = Helpdesk::TicketFieldWsMapping.find_by(position: lookup_field.position, field_id: lookup_field.id, workspace_id: @primary_ws.display_id)
      Helpdesk::TicketFieldWsMapping.create(position: lookup_field.position, field_id: lookup_field.id, workspace_id: @primary_ws.display_id) unless mapping
      get(:filter_module_fields, params: request_params.merge(params))
      response_data = JSON.parse(response.body)
      expect(response_data.first['choices'].size).to be > 0
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should return the filter component response with only resolved statuses when open mig is restricted' do
      params = { workspace_id: @primary_ws.display_id, module: 'ticket' }
      lookup_field = create_lookup_field(@primary_ws.display_id)
      mapping = Helpdesk::TicketFieldWsMapping.find_by(position: lookup_field.position, field_id: lookup_field.id, workspace_id: @primary_ws.display_id)
      Helpdesk::TicketFieldWsMapping.create(position: lookup_field.position, field_id: lookup_field.id, workspace_id: @primary_ws.display_id) unless mapping
      allow_any_instance_of(Account).to receive(:restrict_open_mig?).and_return(true)
      get(:filter_module_fields, params: request_params.merge(params))
      response_data = JSON.parse(response.body)
      expect(response_data.first['choices'].size).to be > 0
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should return the task filter fields response' do
      params = { workspace_id: @primary_ws.display_id, module: 'task' }
      get(:filter_module_fields, params: request_params.merge(params))
      response_data = JSON.parse(response.body)
      expect(response_data.first['choices'].size).to be > 0
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should return the task filter fields response with only resolved statuses when open mig is restricted' do
      allow_any_instance_of(Account).to receive(:restrict_open_mig?).and_return(true)
      params = { workspace_id: @primary_ws.display_id, module: 'task' }
      get(:filter_module_fields, params: request_params.merge(params))
      response_data = JSON.parse(response.body)
      expect(response_data.first['choices'].size).to be > 0
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    end

    it 'should not return the filter fields response if unsupported module passed' do
      param = { workspace_id: @primary_ws.display_id, module: 'test1' }
      allow_any_instance_of(DataMigrationController).to receive(:params).and_return(param)
      response = described_class.new.filter_module_fields
      expect(response).to be_falsey
    end

    it 'should return filter component data including nested fields' do
      clear_workspace_cache
      Thread.current["zenimport_#{Account.current.id}"] = true
      allow_any_instance_of(Helpdesk::TicketField).to receive(:import_id).and_return(123)
      field, nested_field = create_ticket_nested_field({workspace_id: @primary_ws.display_id})
      mapping = Helpdesk::TicketFieldWsMapping.find_by(position: field.position, field_id: field.id, workspace_id: @primary_ws.display_id)
      Helpdesk::TicketFieldWsMapping.create(position: field.position, field_id: field.id, workspace_id: @primary_ws.display_id) unless mapping
      params = { workspace_id: @primary_ws.display_id, module: 'ticket' }
      get(:filter_module_fields, params: request_params.merge(params))
      response_data = JSON.parse(response.body)
      expect(response_data.first['choices'].size).to be > 0
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    ensure
      Thread.current["zenimport_#{Account.current.id}"] = false
    end

    it 'should return bad request when module is not supported' do
      params = { workspace_id: @primary_ws.display_id, module: 'test' }
      get(:filter_module_fields, params: request_params.merge(params))
      assert_response(400)
    end

    it 'should return access denied when agent does not have global manage workspaces privilege' do
      allow(controller).to receive(:esm_allowed?).and_return(false)
      params = { workspace_id: @primary_ws.display_id, module: 'ticket' }
      get(:filter_module_fields, params: request_params.merge(params))
      assert_response(403)
    end
  end

  context 'trigger task migration' do
    before(:each) do
      @admin_agent = add_test_agent(@account, role: Role.find_by(name: 'Account Admin').id)
      login_as(@admin_agent)
      @source_ws = create_workspace({primary: true})
      @target_ws = create_workspace({primary: false})
      BaseRedis.remove_key(Itil::RedisKeys::WS_DATA_MIGRATION % { account_id: Account.current.id })
      Sidekiq::Worker.clear_all
    end

    it 'should not trigger a data migration sidekiq job when redis key already exist with module as task' do
      allow_any_instance_of(DataMigrationController).to receive(:validate_ticket_fields).and_return({ticket_fields_diff: [{old_name: 'Location', new_name: 'Region'}, {old_name: 'City', new_name: 'Town'}]})
      allow_any_instance_of(DataMigrationController).to receive(:validate_sr_fields).and_return({service_item_diff: [{category_name: 'Desktop', old_name: 'dell', new_name: 'hp'}, {category_name: 'Laptop', old_name: 'mac', new_name: 'apple'}]})
      Sidekiq::Testing.fake! do
        BaseRedis.set_key(Itil::RedisKeys::WS_DATA_MIGRATION % { account_id: Account.current.id }, { "total": 200, "completed": 100, "failed": 0, "job_id": 'sxv-khjsk-hkw21s' }.to_json)
        post(:trigger_migration, params: {'source_workspace_id': @source_ws.display_id,
                                                              'target_workspace_id': @target_ws.display_id,
                                                              'module': 'task',
                                                              'filter': [{'value': ['5'], 'condition': 'taskable_type', 'operator': 'is_in', 'type': 'default'}, {'value': @source_ws.display_id, 'condition': 'workspace_id', 'operator': 'is_in', 'type': 'default'}, {'value': ['3'], 'condition': 'status', 'operator': 'is_in', 'type': 'default'}],
                                                              'count': 200,
                                                              'triggered_at': Time.zone.now}, format: :json)
        expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
        expect(WorkspaceDataMigrationWorker.jobs.size).to(eq(0))
      end
    end
  end

  context '#get_joins' do
    it 'should return empty, when custom fields is not present' do
      all_conditions = ['and itil_tasks.workspace_id = ? and itil_tasks.status = ? and deleted = ?', 2, 3, false]
      response = Task::Filters::CustomTaskFilter.new.get_joins(all_conditions)
      expect(response).to eq([''])
    end

    it 'should return custom fields table join condition, when task custom fields is present' do
      all_conditions = ['and itil_tasks.workspace_id = ? and itil_task_field_data.cf_number01 = ? and itil_tasks.status = ? and deleted = ?', 5, 2, 3, false]
      response = Task::Filters::CustomTaskFilter.new.get_joins(all_conditions)
      expect(response).to eq(['INNER JOIN itil_task_field_data ON itil_task_field_data.it_task_id = itil_tasks.id and  itil_task_field_data.account_id = itil_tasks.account_id '])
    end
  end

  context 'task_common_ff' do
    it 'returns filtered fields including default and additional fields' do
      allow(FormService::ItTaskFields).to receive(:default_field_params).and_return([{ name: 'owner_id', label: 'Owner' }, { name: 'due_date', label: 'Due Date' },
                                                                                     { name: 'status', label: 'Status', choices: [{ value: 'Completed', id: 3, position: 3, editable: false,
                                                                                                                                    custom: false, choice_options: { ola_timer: false, deleted: false }}] } ])
      filtered_field = task_common_ff(DataMigrationConstants::TASK_COMMON_FILTER_FIELD_NAMES)
      expect(filtered_field.first[:field_type]).to eq(nil)
    end
  end

  describe 'fetch ticket dynamic sections' do

    # Mocking ticket fields
    let(:source_ticket_fields) do
      [
        double('SourceField1', id: 1, field_type: 'text', field_options: { 'section_present' => true }, label: 'Source Field 1', api_name: 'source_field_1'),
        double('SourceField2', id: 2, field_type: 'text', field_options: { 'section_present' => true }, label: 'Source Field 2', api_name: 'source_field_2')
      ]
    end

    let(:target_ticket_fields) do
      [
        double('TargetField1', id: 3, field_type: 'text', field_options: { 'section_present' => true }, label: 'Source Field 1', api_name: 'target_field_1'),
        double('TargetField2', id: 4, field_type: 'text', field_options: { 'section_present' => true }, label: 'Source Field 2', api_name: 'target_field_2')
      ]
    end

    let(:missing_fields) { [] }

    # Mocking Id's
    let(:source_field_ids) { [1, 2] }
    let(:target_field_ids) { [3, 4] }

    # Mocking dynamic sections
    let(:source_sections) do
      [
        double('SourceSection1', field_id: 1, label:'Source Field 1' , api_name:'source_field_1', section_fields: [double('Field', base_field_id: 1)], section_picklist_mappings: [double('Mapping', picklist_id: 1)]),
        double('SourceSection2', field_id: 2, label:'Source Field 2' , api_name:'source_field_2', section_fields: [double('Field', base_field_id: 2)], section_picklist_mappings: [double('Mapping', picklist_id: 2)])
      ]
    end

    let(:target_sections) do
      [
        double('TargetSection1', field_id: 3, label:'Target Field 3' , api_name:'target_field_3', section_fields: [double('Field', base_field_id: 3)], section_picklist_mappings: [double('Mapping', picklist_id: 3)]),
        double('TargetSection2', field_id: 4, label:'Target Field 4' , api_name:'target_field_4', section_fields: [double('Field', base_field_id: 4)], section_picklist_mappings: [double('Mapping', picklist_id: 4)])
      ]
    end

    # Mocking section data
    let(:source_dynamic_sections) do
      [
        {
          sectionFields: [double('Field1', api_name: 'source_field_1', label: 'Source Field 1'), double('Field2', api_name: 'source_field_2', label: 'Source Field 2')],
          sectionChoice: ['source_value_1']
        },
        {
          sectionFields: [double('Field1', api_name: 'source_field_3', label: 'Source Field 3')],
          sectionChoice: ['source_value_2']
        }
      ]
    end

    let(:target_dynamic_sections) do
      [
        {
          sectionFields: [double('Field1', api_name: 'target_field_1', label: 'Target Field 1')],
          sectionChoice: ['target_value_1']
        },
        {
          sectionFields: [double('Field1', api_name: 'target_field_3', label: 'Target Field 3')],
          sectionChoice: ['target_value_2']
        }
      ]
    end

    # Mocking choices
    let(:source_fields_api_names) do
      [
        { sectionFields: [double('Field1', api_name: 'source_field_1', label: 'Source Field 1')], sectionChoice: ['Choice 1'],  label: 'Parent Source Field 1', api_name: 'parent_source_field_1'},
        { sectionFields: [double('Field1', api_name: 'source_field_2', label: 'Source Field 2')], sectionChoice: ['Choice 2'],  label: 'Parent Source Field 2', api_name: 'parent_source_field_2'}
      ]
    end

    let(:target_fields_api_names) do
      [
        { sectionFields: [double('Field1', api_name: 'target_field_1', label: 'Target Field 1')], sectionChoice: ['target_choice_1'] , label: 'Parent Target Field 1', api_name: 'parent_target_field_1'},
        { sectionFields: [double('Field1', api_name: 'target_field_1', label: 'Target Field 2')], sectionChoice: ['target_choice_2'] , label: 'Parent Target Field 1', api_name: 'parent_target_field_1' }
      ]
    end

    let(:mock_sections) do
      [
        double(
          'Section1',
          api_name: 'parent_api_name_1',
          label: 'Parent label Field 1',
          section_fields: [
            double('Field1', base_field_id: 0),
            double('Field2', base_field_id: 0)
          ],
          section_picklist_mappings: [
            double('Mapping1', picklist_id: 101),
            double('Mapping2', picklist_id: 102)
          ]
        ),
        double(
          'Section2',
          api_name: 'parent_api_name_2',
          label: 'Parent label Field 2',
          section_fields: [
            double('Field3', base_field_id: 3),
            double('Field4', base_field_id: 4)
          ],
          section_picklist_mappings: [
            double('Mapping3', picklist_id: 103),
            double('Mapping4', picklist_id: 104)
          ]
        )
      ]
    end

    let(:mismatched_fields) { ['Source Field 1', 'Source Field 2'] }

    before do
      allow(DataMigrationHelper).to receive(:fetch_ticket_ds_present_ids).with(source_ticket_fields).and_return(source_field_ids)
      allow(DataMigrationHelper).to receive(:fetch_ticket_ds_present_ids).with(target_ticket_fields).and_return(target_field_ids)
      allow(DataMigrationHelper).to receive(:fetch_dynamic_sections).with(source_field_ids).and_return(source_dynamic_sections)
      allow(DataMigrationHelper).to receive(:fetch_dynamic_sections).with(target_field_ids).and_return(target_dynamic_sections)
      allow(DataMigrationHelper).to receive(:check_mismatch_field_choices).and_return(mismatched_fields)

      allow(Account).to receive_message_chain(:current, :ticket_sections, :includes).and_return(source_sections + target_sections)
      allow(Account).to receive_message_chain(:current, :ticket_fields_from_cache).and_return(source_ticket_fields + target_ticket_fields)
      allow(Account).to receive_message_chain(:current, :ticket_picklist_data_from_cache).and_return({
                                                                                                       1 => [double('Choice', id: 1, api_name: 'source_api_name_1', value: 'source_value_1')],
                                                                                                       2 => [double('Choice', id: 2, api_name: 'source_api_name_2', value: 'source_value_2')],
                                                                                                       3 => [double('Choice', id: 3, api_name: 'target_api_name_1', value: 'target_value_1')],
                                                                                                       4 => [double('Choice', id: 4, api_name: 'target_api_name_2', value: 'target_value_2')]
                                                                                                     })

      allow(DataMigrationHelper).to receive(:find_ticket_field).with(1).and_return(double('Field', label: 'Source Field 1'))
      allow(DataMigrationHelper).to receive(:find_ticket_field).with(2).and_return(double('Field', label: 'Source Field 2'))
      allow(DataMigrationHelper).to receive(:find_ticket_field).with(3).and_return(double('Field', label: 'Target Field 1'))
      allow(DataMigrationHelper).to receive(:find_ticket_field).with(4).and_return(double('Field', label: 'Target Field 2'))

      allow(DataMigrationHelper).to receive(:find_ticket_field_section_choices).with(1).and_return(double('Choice', api_name: 'source_api_name_1', value: 'source_value_1'))
      allow(DataMigrationHelper).to receive(:find_ticket_field_section_choices).with(2).and_return(double('Choice', api_name: 'source_api_name_2', value: 'source_value_2'))
      allow(DataMigrationHelper).to receive(:find_ticket_field_section_choices).with(3).and_return(double('Choice', api_name: 'target_api_name_1', value: 'target_value_1'))
      allow(DataMigrationHelper).to receive(:find_ticket_field_section_choices).with(4).and_return(double('Choice', api_name: 'target_api_name_2', value: 'target_value_2'))
    end

    context '#fetch_ticket_dynamic_section_fields' do
      it 'fetches, checks dynamic section fields and finds mismatched choices' do
        result = fetch_ticket_dynamic_section_fields(source_ticket_fields, target_ticket_fields)
        expect(result.flatten).to eq(mismatched_fields)
      end
    end

    context '#fetch_ticket_ds_present_ids' do
      context 'when no ticket fields are present' do
        it 'returns an empty array' do
          result = fetch_ticket_ds_present_ids([])
          expect(result).to eq([])
        end

        it 'should return empty when the ticket fields not having field_type' do
          source_ticket_fields = [
            double('SourceField1', id: 1, field_options: { 'section_present' => true }, label: 'Source Field 1'),
            double('SourceField2', id: 2, field_options: { 'section_present' => true }, label: 'Source Field 2')
          ]
          result = fetch_ticket_ds_present_ids(source_ticket_fields)
          expect(result).to be_empty
        end
      end

      context 'when no fields match the criteria' do
        let(:ticket_fields) do
          [
            double('Field1', field_type: 'nested_field', field_options: { 'section_present' => false }),
            double('Field2', field_type: nil, field_options: { 'section_present' => false }),
            double('Field3', field_type: 'text', field_options: {})
          ]
        end

        it 'returns an empty array' do
          result = fetch_ticket_ds_present_ids(ticket_fields)
          expect(result).to eq([])
        end
      end

      context 'when fields match the criteria' do
        let(:ticket_fields) do
          [
            double('Field1', id: 1, field_type: 'text', field_options: { 'section_present' => true }),
            double('Field2', id: 2, field_type: 'text', field_options: { 'section_present' => true }),
            double('Field3', id: 3, field_type: 'nested_field', field_options: { 'section_present' => false })
          ]
        end

        it 'returns the ids of the fields that match the criteria' do
          result = fetch_ticket_ds_present_ids(ticket_fields)
          expect(result).to eq([1, 2])
        end
      end

      context 'when no ticket fields are present' do
        it 'returns an empty array' do
          result = fetch_ticket_ds_present_ids([])
          expect(result).to eq([])
        end
      end

      context 'when fields do not respond to :field_type' do
        let(:ticket_fields) do
          [
            double('Field1', field_options: { 'section_present' => true })
          ]
        end

        it 'does not include fields that do not respond to :field_type' do
          result = fetch_ticket_ds_present_ids(ticket_fields)
          expect(result).to eq([])
        end
      end

      context 'when fields have field_type as nested_field' do
        let(:ticket_fields) do
          [
            double('Field1', field_type: 'nested_field', field_options: { 'section_present' => true })
          ]
        end

        it 'does not include fields with field_type nested_field' do
          result = fetch_ticket_ds_present_ids(ticket_fields)
          expect(result).to eq([])
        end
      end

      context 'when fields have field_type and section_present but are not nested_field' do
        let(:ticket_fields) do
          [
            double('Field1', id: 1, field_type: 'text', field_options: { 'section_present' => true }),
            double('Field2', id: 2, field_type: 'checkbox', field_options: { 'section_present' => true })
          ]
        end

        it 'returns the ids of the fields that match the criteria' do
          result = fetch_ticket_ds_present_ids(ticket_fields)
          expect(result).to eq([1, 2])
        end
      end

      context 'when fields have field_type but section_present is false' do
        let(:ticket_fields) do
          [
            double('Field1', field_type: 'text', field_options: { 'section_present' => false })
          ]
        end

        it 'does not include fields where section_present is false' do
          result = fetch_ticket_ds_present_ids(ticket_fields)
          expect(result).to eq([])
        end
      end

      context 'when fields have field_type but field_options is nil' do
        let(:ticket_fields) do
          [
            double('TestField', field_type: 'custom_dropdown', field_options: nil)
          ]
        end

        it 'should skip the field and gracefully handle the NilClass error' do
          result = fetch_ticket_ds_present_ids(ticket_fields)
          expect(result).to eq([])
        end
      end
    end

    context '#map_ticket_section_data' do
      it 'should return nil in sectionFields when the ticket field not exist' do
        allow(DataMigrationHelper).to receive(:find_ticket_field).and_return(nil)
        result = map_ticket_section_data(mock_sections)
        expect(result.first[:sectionFields]).to eq([nil, nil])
      end
    end

    context '#check_mismatch_field_choices' do

      it 'should return the ticket fields which sectionChoices are different but sectionFields are matching in source and target ws by label match' do
        target_fields_api_names = [
          { sectionFields: [double('Field1', api_name: 'source_field_1', label: 'Source Field 1')], sectionChoice: ['Choice 1'], label: 'Parent Source Field 1', api_name: 'parent_source_field_1' },
          { sectionFields: [double('Field2', api_name: 'target_field_2', label: 'Target Field 2')], sectionChoice: ['Choice 4'], label: 'Parent Target Field 2', api_name: 'parent_target_field_2'  },
        ]
        result = check_mismatch_field_choices(source_fields_api_names, target_fields_api_names)
        expect(result.flatten).to eq(['Source Field 2'])
      end

      it 'should return the empty array when sectionChoices and sectionFields are matching in source and target ws' do
        target_fields_api_names = [
          { sectionFields: [double('Field1', api_name: 'source_field_1', label: 'Source Field 1')], sectionChoice: ['Choice 1'], label: 'Parent Source Field 1', api_name: 'parent_source_field_1' },
          { sectionFields: [double('Field1', api_name: 'source_field_2', label: 'Source Field 2')], sectionChoice: ['Choice 2'], label: 'Parent Source Field 1', api_name: 'parent_source_field_2' }
        ]
        result = check_mismatch_field_choices(source_fields_api_names, target_fields_api_names)
        expect(result.flatten).to eq([])
      end

      it 'should return the ticket fields which sectionChoices are different but sectionFields are matching in source and target ws by api match' do
        target_fields_api_names = [
          { sectionFields: [double('Field1', api_name: 'source_field_1', label: 'Source Field 1')], sectionChoice: ['Choice 2'], label: 'Parent Source Field 1', api_name: 'parent_source_field_1' },
          { sectionFields: [double('Field2', api_name: 'source_field_1', label: 'Source Field 2')], sectionChoice: ['Choice 4'], label: 'Parent Source Field 2', api_name: 'parent_source_field_2' }
        ]
        result = check_mismatch_field_choices(source_fields_api_names, target_fields_api_names)
        expect(result.flatten).to eq(['Source Field 1', 'Source Field 2'])
      end

      it 'should return the empty when more than one field has same  section choices ' do
        source_fields_api_names = [
          { sectionFields: [double('Field1', api_name: 'source_field_1', label: 'Source Field 1')], sectionChoice: ['Choice 1'] , label: 'Parent Source Field 1', api_name: 'parent_source_field_1' },
          { sectionFields: [double('Field2', api_name: 'source_field_2', label: 'Source Field 2')], sectionChoice: ['Choice 1'] , label: 'Parent Source Field 2', api_name: 'parent_source_field_2' }
        ]

        target_fields_api_names = [
          { sectionFields: [double('Field1', api_name: 'source_field_1', label: 'Source Field 1')], sectionChoice: ['Choice 1'], label: 'Parent Source Field 1', api_name: 'parent_source_field_1' },
          { sectionFields: [double('Field2', api_name: 'source_field_1', label: 'Source Field 2')], sectionChoice: ['Choice 1'], label: 'Parent Source Field 2', api_name: 'parent_source_field_2' }
        ]
        result = check_mismatch_field_choices(source_fields_api_names, target_fields_api_names)
        expect(result.flatten).to eq([])
      end

      it 'should return the source Field 2 when more than one filed has same  section choices but updated in target ws' do
        source_fields_api_names = [
          { sectionFields: [double('Field1', api_name: 'source_field_1', label: 'Source Field 1')], sectionChoice: ['Choice 1'], label: 'Parent Source Field 1', api_name: 'parent_source_field_1'  },
          { sectionFields: [double('Field2', api_name: 'source_field_2', label: 'Source Field 2')], sectionChoice: ['Choice 1'], label: 'Parent Source Field 2', api_name: 'parent_source_field_2'  }
        ]

        target_fields_api_names = [
          { sectionFields: [double('Field1', api_name: 'source_field_1', label: 'Source Field 1')], sectionChoice: ['Choice 1'], label: 'Parent Source Field 1', api_name: 'parent_source_field_1'  },
          { sectionFields: [double('Field2', api_name: 'target_field_1', label: 'Target Field 2')], sectionChoice: ['Choice 1'], label: 'Parent target Field 1', api_name: 'parent_target_field_2'  }
        ]
        result = check_mismatch_field_choices(source_fields_api_names, target_fields_api_names)
        expect(result.flatten).to eq([ 'Source Field 2'])
      end
    end
  end

  describe 'fetching CI dynamic sections' do
    let(:source_fields) do
      [
        double('SourceField1', id: 1, field_options: { 'section_info' => '[{"sectionFields": [1], "sectionChoices": ["Choice 1"]}]' }, api_name: 'source_api_name_1', choices: ['Choice 1'], label: 'Label 1'),
        double('SourceField2', id: 2, field_options: { 'section_info' => '[{"sectionFields": [2], "sectionChoices": ["Choice 2"]}]' }, api_name: 'source_api_name_2', choices: ['Choice 2'], label: 'Label 2')
      ]
    end

    let(:target_fields) do
      [
        double('TargetField1', id: 1, field_options: { 'section_info' => '[{"sectionFields": [1], "sectionChoices": ["Choice 1"]}]' }, api_name: 'target_api_name_1', choices: ['Choice 1'], label: 'Label 1'),
        double('TargetField2', id: 2, field_options: { 'section_info' => '[{"sectionFields": [2], "sectionChoices": ["Choice 3"]}]' }, api_name: 'source_api_name_2', choices: ['Choice 3'], label: 'Label 2')
      ]
    end

    context 'when there are matching fields but choices mismatch' do
      it 'returns the mismatched section fields' do
        result = get_ds_choices_mismatch(source_fields, target_fields)
        expect(result.flatten).to eq(['Label 2'])
      end
    end

    context 'when all fields and choices match' do
      let(:target_fields) do
        [
          double('TargetField1', id: 1, field_options: { 'section_info' => '[{"sectionFields": [1], "sectionChoices": ["Choice 1"]}]' }, api_name: 'source_api_name_1', choices: ['Choice 1'], label: 'Label 1'),
          double('TargetField2', id: 2, field_options: { 'section_info' => '[{"sectionFields": [2], "sectionChoices": ["Choice 2"]}]' }, api_name: 'source_api_name_2', choices: ['Choice 2'], label: 'Label 2')
        ]
      end

      it 'returns an empty array' do
        result = get_ds_choices_mismatch(source_fields, target_fields)
        expect(result).to eq([])
      end
    end

    context '#map_ci_fields_and_choices' do
      let(:section_info) do
        [
          { sectionFields: [1, 2], sectionChoices: ['Choice 1', 'Choice 2'] },
          { sectionFields: [3], sectionChoices: ['Choice 3'] }
        ]
      end

      let(:fields) do
        [
          double('Field1', id: 4, api_name: 'source_api_name_1', choices: ['Choice 1', 'Choice 2'], label: 'Label 1'),
          double('Field2', id: 5, api_name: 'source_api_name_2', choices: ['Choice 3'], label: 'Label 2')
        ]
      end

      it 'handles nil case for field ids' do
        result = map_ci_fields_and_choices(section_info, [], fields)
        expected_result = [
          { sectionFields: [nil, nil], sectionChoice: ['Choice 1', 'Choice 2'], api_name: nil, label: nil },
          { sectionFields: [nil], sectionChoice: ['Choice 3'], api_name: nil, label: nil}
        ]
        expect(result.inspect).to eq(expected_result.to_s)
      end
    end
  end

  describe '#catalog_item_changes' do
    let(:source_catalog_items) do
      [
        double('SourceCatalogItem1', name: 'Item1', api_name: 'api1', loaned?: false),
        double('SourceCatalogItem2', name: 'Item2', api_name: 'api2', loaned?: true)
      ]
    end

    let(:target_catalog_items) do
      [
        double('TargetCatalogItem1', name: 'Item1', api_name: 'api1', loaned?: false),
        double('TargetCatalogItem2', name: 'Item2', api_name: 'api2', loaned?: true)
      ]
    end

    before do
      allow(self).to receive(:ci_field_diff).with(source_catalog_items[0], target_catalog_items[0], false)
                                            .and_return(['ci_name_changes1', ['missing_field1'], ['df_mismatch_choice1']])
      allow(self).to receive(:ci_field_diff).with(source_catalog_items[1], target_catalog_items[1], false)
                                            .and_return(['ci_name_changes2', ['missing_field2'], ['df_mismatch_choice2']])
    end

    it 'concatinates df_mismatch_choices when present' do
      missing_fields, ci_name_changes, df_missing_choices = catalog_item_changes(source_catalog_items, target_catalog_items)

      expect(missing_fields).to eq(%w[missing_field1 missing_field2])
      expect(ci_name_changes).to eq(%w[ci_name_changes1 ci_name_changes2])
      expect(df_missing_choices).to eq(%w[df_mismatch_choice1 df_mismatch_choice2])
    end
  end

  describe '#ci_field_diff' do
    let(:source_ci) { double('source_ci', custom_fields: source_fields, name: 'SourceName', category_name: 'SourceCategory') }
    let(:target_ci) { double('target_ci', custom_fields: target_fields, name: 'TargetName') }
    let(:source_fields) do
      [
        double('SourceField1', id: 1, field_options: { 'section_info' => '[{"sectionFields": [1], "sectionChoices": ["Choice 1"]}]' }, api_name: 'source_api_name_1', choices: ['Choice 1'], label: 'Label 1', field_type: 'number'),
        double('SourceField2', id: 2, field_options: { 'section_info' => '[{"sectionFields": [2], "sectionChoices": ["Choice 2"]}]' }, api_name: 'source_api_name_2', choices: ['Choice 2'], label: 'Label 2', field_type: 'number')
      ]
    end
    let(:target_fields) do
      [
        double('TargetField1', id: 1, field_options: { 'section_info' => '[{"sectionFields": [1], "sectionChoices": ["Choice 1"]}]' }, api_name: 'target_api_name_1', choices: ['Choice 1'], label: 'Label 1', field_type: 'number'),
        double('TargetField2', id: 2, field_options: { 'section_info' => '[{"sectionFields": [2], "sectionChoices": ["Choice 3"]}]' }, api_name: 'source_api_name_2', choices: ['Choice 3'], label: 'Label 2', field_type: 'number')
      ]
    end
    let(:ci_api_match) { true }
    let(:source_workspace) { double('source_workspace', name: 'SourceWorkspace') }

    before do
      allow(source_ci).to receive(:workspace).and_return(source_workspace)
      allow(target_ci).to receive(:workspace).and_return(source_workspace)
      allow_any_instance_of(described_class).to receive(:get_field_label_changes).and_return(field_label_changes)
      allow_any_instance_of(described_class).to receive(:sr_diff).and_return(name_changes_result)
      allow_any_instance_of(described_class).to receive(:compare_fields_with_fallback).and_return(source_missing_fields)
      allow_any_instance_of(described_class).to receive(:get_ds_choices_mismatch).with(source_fields, target_fields).and_return(source_ds_missing_fields)

      instance_variable_set(:@source_workspace, source_workspace)
    end

    let(:field_label_changes) { { 'field1' => 'Field 1 Updated' } }
    let(:name_changes_result) { { 'name_change' => 'NameChange' } }
    let(:source_missing_fields) { [double('Field', label: 'Field 2', field_type: 'number')] }

    context 'when ds missing fields are present' do
      let(:source_ds_missing_fields) { [['Field DS Missing']] }

      it 'returns ds missing fields formatted correctly' do
        result = ci_field_diff(source_ci, target_ci, ci_api_match)
        expected_ds_missing_fields = ['SourceWorkspace / SourceCategory / SourceName / Label 2']
        expect(result[2]).to eq(expected_ds_missing_fields)
      end
    end
  end
end
