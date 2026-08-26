# frozen_string_literal: false

require 'spec_helper'
require 'json_drop'

describe Workflow::FunctionalNodesUtil, type: :unit do
  include TicketHelper
  include Itil::ApprovalHelper
  include Itil::ItilModuleHelper
  include Catalog::ItemHelper
  include Ticket::TicketFieldsTestHelper
  include WorkspaceHelper
  include Ticket::TicketFieldsSpecHelper
  include Itil::ChangeHelper
  include Itil::ReleaseHelper
  include Itil::ProblemHelper

  before(:each) do
    @account.reload
    @account.make_current
  end
  before_all do
    @test_object = Object.new.extend(Workflow::FunctionalNodesUtil)
  end

  context 'handle_node_value method coverage' do
    let(:node) { { name: 'test_field', parent_type: 'subflow', nested_rules: [], parent_value: '60001', value: 'test_field' } }
    let(:node_value) { { 'test_field' => 'test_value' } }
    let(:column_name) { 'test_field' }
    let(:column_type) { 'text' }

    before do
      stub_const('Workflow::FunctionalNodesUtil::NESTED_FIELD_TYPE', ['text'])
      stub_const('Workflow::FunctionalNodesUtil::PARENT_TYPE_SUBFLOW', ['subflow'])
      stub_const('Workflow::FunctionalNodesUtil::FIELD_TYPE', ['text'])
      stub_const('Workflow::FunctionalNodesUtil::STD_CUSTOM_OBJECT_FIELDS', ['id'])
      stub_const('Workflow::FunctionalNodesUtil::DEFAULT_FEILDS', [:test_field])
      allow(@test_object).to receive(:handle_subflow_nested_field).and_return([node, false])
      allow(@test_object).to receive(:handle_nested_field).and_return([node, false])
      allow(@test_object).to receive(:retrieve_node_context).and_return({ '60001' => node_value })
    end

    it 'covers handle_node_value with nested rules and subflow parent type' do
      allow(node[:nested_rules]).to receive(:present?).and_return(true)

      expect(@test_object).to receive(:handle_subflow_nested_field).with(node, node_value, column_name)
      result = @test_object.send(:functional_node_value, node, nil, column_type)
      expect(result).to eq([node, false])
    end

    it 'covers handle_node_value with nested rules and non-subflow parent type' do
      node[:parent_type] = 'reader'
      allow(node[:nested_rules]).to receive(:present?).and_return(true)

      expect(@test_object).to receive(:handle_nested_field).with(node, node_value, column_name)
      result = @test_object.send(:functional_node_value, node, nil, column_type)
      expect(result).to eq([node, false])
    end

    it 'covers handle_node_value with subflow parent type and id resolution' do
      node[:parent_type] = 'subflow'
      node_value['test_field'] = { 'id' => 123 }

      result = @test_object.send(:functional_node_value, node, nil, column_type)
      expect(result[0][:value]).to eq(123)
    end

    it 'covers handle_node_value with parser parent type' do
      node[:parent_type] = 'parser'
      node_value = double('JsonDrop')
      allow(node_value).to receive(:is_a?).with(JsonDrop).and_return(true)
      allow(node_value).to receive(:resolve_path).with(['test_field']).and_return('resolved_value')
      allow(node_value).to receive(:[]).and_return(nil)
      allow(@test_object).to receive(:retrieve_node_context).and_return({ '60001' => node_value })

      result = @test_object.send(:functional_node_value, node, node_value, column_name)
      expect(result[0][:value]).to eq('resolved_value')
    end
  end

  context 'handle_subflow_nested_field method coverage' do
    let(:node) { { name: 'test_field', nested_rules: [{ name: 'nested_field' }] } }
    let(:node_value) { { 'parent' => { 'nested_field' => 'nested_value' } } }
    let(:column_name) { 'parent.nested_field' }

    it 'covers handle_subflow_nested_field with nested rules' do
      result = @test_object.send(:handle_subflow_nested_field, node, node_value, column_name)
      expect(result[0][:value]).to eq('nested_value')
      expect(result[0][:nested_rules].first[:value]).to eq('nested_value')
    end

    it 'covers handle_subflow_nested_field without nested rules' do
      node[:nested_rules] = nil

      result = @test_object.send(:handle_subflow_nested_field, node, node_value, column_name)
      expect(result[0][:value]).to eq('nested_value')
    end
  end
  context 'function data util methods' do
    it 'send email to user from reader in change workflow ' do
      node = {
        name: 'send_email_to',
        email_to: {'user' => ['R1']},
        readers: [ {'id' => 'R1',
                    'node_id' => 60001,
                    'value' => 'user_1',
                    'name' => 'R1.user 1' } ],
        parent: 'reader'
      }
      user_id = Account.current.users.last.id.to_s
      allow(@test_object).to receive(:retrieve_node_context).and_return( {'60001' => {'user_1' => user_id } } )
      evaluate_on = @account.tickets.last
      response = @test_object.safe_send(:handle_email_add_note , node, evaluate_on)
      expect(response.dig(:email_to, 'user')).to eq([user_id.to_i])
    end

    it 'send email to user from reader in change workflow - new format' do
      node = {
        name: 'send_email_to',
        email_to: {'user' => ['R1']},
        readers: [ {'id' => 'R1',
                    'node_id' => 60001,
                    'value' => 'user_1',
                    'name' => 'R1.user 1', 'fieldName' => 'email_to' } ],
        parent: 'reader'
      }
      user_id = Account.current.users.last.id.to_s
      allow(@test_object).to receive(:retrieve_node_context).and_return( {'60001' => {'user_1' => user_id } } )
      evaluate_on = @account.tickets.last
      response = @test_object.safe_send(:handle_email_add_note , node, evaluate_on)
      expect(response.dig(:email_to, 'user')).to eq([user_id.to_i])
    end

    it 'send email to user from reader in change workflow - new format, user object nil case' do
      node = {
        name: 'send_email_to',
        email_to: {'user' => ['R1']},
        readers: [ {'id' => 'R1',
                    'node_id' => 60001,
                    'value' => 'user_1',
                    'name' => 'R1.user 1', 'fieldName' => 'email_to' } ],
        parent: 'reader'
      }
      user_id = nil
      allow(@test_object).to receive(:retrieve_node_context).and_return( {'60001' => {'user_1' => user_id } } )
      evaluate_on = @account.tickets.last
      response = @test_object.safe_send(:handle_email_add_note , node, evaluate_on)
      expect(response.dig(:email_to, 'user')).to eq([])
    end

    it 'send email to group from reader in change workflow ' do
      node = {
        name: 'send_email_to',
        email_to: {'user' => ['R1']},
        readers: [ {'id' => 'R1',
                    'node_id' => 60001,
                    'value' => 'grp_1',
                    'type' => 'group',
                    'name' => 'R1.grp 1' } ],
        parent: 'reader'
      }
      grp_id = Account.current.groups.last.id.to_s
      allow(@test_object).to receive(:retrieve_node_context).and_return( {'60001' => {'grp_1' => grp_id } } )
      evaluate_on = @account.tickets.last
      response = @test_object.safe_send(:handle_email_add_note , node, evaluate_on)
      expect(response.dig(:email_to, 'ag_list')).to eq([grp_id.to_i])
    end
    it 'send add note from reader in change workflow ' do
      node = {
        name: 'add_note',
        readers: [{'node_id' => 60001,
                    'name' => 'R1.Agent',
                    'value' => 'agent',
                    'id' => 'R1',
                    'parentID' => 'R1'}],
        value_add_note0: 'R1',
        body_html_add_note0: '<p><br></p>',
        public_add_note0: 'true',
        public_add_note: 'true',
        identity: 'add_note0'}
      user_id = Account.current.users.last.id.to_s
      user = Account.current.users.select(:name, :email, :string_uc02).find_by(id: user_id)
      allow(@test_object).to receive(:retrieve_node_context).and_return( {'60001' => {'agent' => user_id } } )
      evaluate_on = @account.tickets.last
      response = @test_object.safe_send(:handle_email_add_note , node, evaluate_on)
      expect(response.dig(:value_add_note0)).to eq("#{user.name} <#{user.email}>")
    end
    it 'send add note from reader in array in change workflow ' do
      node = {
        name: 'add_note',
        readers: [{'node_id' => 60001,
                    'name' => 'R1.Agent',
                    'value' => 'agent',
                    'id' => 'R1',
                    'parentID' => 'R1'}],
        value_add_note0: ['R1'],
        body_html_add_note0: '<p><br></p>',
        public_add_note0: 'true',
        public_add_note: 'true',
        identity: 'add_note0'}
      user_id = Account.current.users.last.id.to_s
      user = Account.current.users.select(:name, :email, :string_uc02).find_by(id: user_id)
      allow(@test_object).to receive(:retrieve_node_context).and_return( {'60001' => {'agent' => user_id } } )
      evaluate_on = @account.tickets.last
      response = @test_object.safe_send(:handle_email_add_note , node, evaluate_on)
      expect(response.dig(:value_add_note0)[0]).to eq("#{user.name} <#{user.email}>")
    end
    it 'send approval for multi stage cab from reader in change workflow ' do
      test_object = Object.new.extend(Workflow::FunctionalNodesUtil)
      node = {
        name: 'send_approval_mail',
        value: { 'reader_data' => 'cab_1' },
        readers: [ {'id' => 'R1',
                  'node_id' => 60001,
                  'value' => 'cab_1',
                  'name' => 'R1.cab 1' } ],
        parent: 'reader', approval_type: '2'
      }
      allow(test_object).to receive(:retrieve_node_context).and_return( {'60001' => {'cab_1' => '2' } } )
      evaluate_on = @account.tickets.last
      response = test_object.safe_send(:handle_email_add_note , node, evaluate_on)
      expect(response.dig(:value, 'reader_data')).to eq('2')
    end
    it 'send approval for multi stage cab from reader in ticket workflow ' do
      test_object = Object.new.extend(Workflow::FunctionalNodesUtil)
      node = {
        name: 'send_approval_mail',
        value: 'cab_1',
        readers: [ {'id' => 'R1',
                  'node_id' => 60001,
                  'value' => 'cab_1',
                  'name' => 'R1.cab 1' } ],
        parent: 'reader', approval_type: '2'
      }
      allow(test_object).to receive(:retrieve_node_context).and_return( {'60001' => {'cab_1' => '2' } } )
      evaluate_on = @account.tickets.last
      response = test_object.safe_send(:handle_email_add_note , node, evaluate_on)
      expect(response.dig(:value)).to eq('2')
    end

    it 'check for the date field only and return safely' do
      test_object = Object.new.extend(Workflow::FunctionalNodesUtil)
      node = {
        value: "06-06-2023 00:00:00",
        date_only: 'true'
      }
      response = test_object.send('handle_date_field', node, nil)
      expect(response).to eq(false)
    end

    it 'check for the date field only and return safely for SR when SR fields are present' do
      test_object = Object.new.extend(Workflow::FunctionalNodesUtil)
      category = create_service_category
      sr_item = create_service_item(category.id)
      add_custom_fields_to_item(sr_item)
      date_fields = sr_item.fs_visible_fields.filter { |i| i if i.field_type == 'custom_date' }
      node = {
        value: "06-06-2023 00:00:00",
        date_only: 'true',
        sr_fields: {
          "#{sr_item.id}" => {
            'name' => sr_item.name,
            'value' => date_fields.first.name
          }
        },
      }
      response = test_object.send('handle_date_field', node, nil)
      expect(response).to eq(false)
    end

    it 'check and return safely when there is no date only field ' do
      test_object = Object.new.extend(Workflow::FunctionalNodesUtil)
      node = {
        value: "2023-01-08 00:00:00 +0530",
        date_only: 'false'
      }
      response = test_object.send('handle_date_field', node, nil)
      expect(response).to eq(false)
    end

    it 'check for the date field only and return safely for SR when SR fields are blank' do
      test_object = Object.new.extend(Workflow::FunctionalNodesUtil)
      category = create_service_category
      sr_item = create_service_item(category.id)
      add_custom_fields_to_item(sr_item)
      node = {
        value: "06-06-2023 00:00:00",
        date_only: 'true',
        sr_fields: {}
      }
      response = test_object.send('handle_date_field', node, nil)
      expect(response).to eq(false)
    end
  end

  context 'functional data util method resolve placeholders for custom fields' do
    let(:users) { (1..(@users_count || 2)).inject([]) { |result| result << add_new_user(@account) } }
    let(:service_request) do
      create_ticket(ticket_type: 'Service Request')
    end
    let(:service_request_approval) do
      create_service_request_approval(approvable: service_request,
                                      member_id: users.first.id, delegatee_id: users.last.id
      )
    end

    before(:each) do
      service_request
      service_request_approval
    end

    it 'should populate custom text field with approver name in ticket workflow' do
      node = { name: 'shared_1',
               value: '{{approval.last_approver_name}}',
               field_type: 'custom_text' }
      service_request_approval.update({ approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved] })
      service_request.set_approval_status(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], service_request_approval)
      allow(@test_object).to receive(:map_class).and_return('ticket')
      evaluate_on = @account.tickets.last
      response = @test_object.safe_send(:resolve_placeholder, evaluate_on, node)
      expect(response).to eq("#{users.first.name}")
    end

    it 'should populate custom paragraph field with approver comments in ticket workflow' do
      node = { name: 'para_1',
               value: '{{approval.comments}}',
               field_type: 'custom_paragraph' }
      service_request_approval.update({ approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved] })
      service_request.set_approval_status(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], service_request_approval)
      allow(@test_object).to receive(:map_class).and_return('ticket')
      evaluate_on = @account.tickets.last
      response = @test_object.safe_send(:resolve_placeholder, evaluate_on, node)
      expect(response).to eq(service_request_approval.remark.last.second)
    end

    it 'should not populate custom fields with approval placeholders before ticket approval' do
      node = { name: 'para_1',
               value: '{{approval.comments}}',
               field_type: 'custom_paragraph' }
      allow(@test_object).to receive(:map_class).and_return('ticket')
      evaluate_on = @account.tickets.last
      response = @test_object.safe_send(:resolve_placeholder, evaluate_on, node)
      expect(response).to eq('')
    end
  end

  context 'test decode node method for condition and action based date' do

    it 'test decode node method for due_by case' do
      ticket = create_ticket
      allow(@test_object).to receive(:custom_eval).and_return(ticket)
      node = { value: 'due_by', parent_value: 'ticket', date_field: true }

      result = Object.new.extend(Va::ReaderNode).decode_node(node, ticket)

      expect(result[0][:value]).to be_eql(ticket.due_by)
    end

    it 'test decode node method for due_by setter case' do
      ticket = create_ticket
      date = '17 Mar, 2022'
      allow(@test_object).to receive(:custom_eval).and_return(ticket)
      node = { name: 'update_ticket_due_by', value: date, date_field: true }

      result = Object.new.extend(Va::ReaderNode).decode_node(node, ticket)

      expect(result[0][:value].to_date).to be_eql(date.to_date)
    end

    it 'test decode node method for task' do
      ticket = create_ticket
      task = create_task({
        taskable_type: 'Helpdesk::Ticket', taskable_id: ticket.id,
        status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: ticket.display_id
      })
      test_instance = Object.new.extend(Va::ReaderNode)
      allow(test_instance).to receive(:custom_eval).and_return(ticket)
      node = { value: 'due_by', parent_value: 'ticket', date_field: true }

      result = test_instance.decode_node(node, task)

      expect(result[0][:value]).to be_eql(ticket.due_by)
    end

    it 'test decode node method for requester and requester_for' do
      ticket = create_ticket
      allow(@test_object).to receive(:custom_eval).and_return(ticket)

      node = { value: 'name', parent_value: 'requester' }
      result1 = Object.new.extend(Va::ReaderNode).decode_node(node, ticket)

      node = { value: 'name', parent_value: 'requested_for' }
      result2 = Object.new.extend(Va::ReaderNode).decode_node(node, ticket)

      expect(result1[0][:value]).to be_eql(ticket.requester.name)
      expect(result2[0][:value]).to be_eql(ticket.requested_for_user.name)
    end

    it 'test decode method for SR item in reader for incident'  do
      ticket = create_ticket
      allow(@test_object).to receive(:custom_eval).and_return(ticket)
      node = {
        name: 'item_name',
        operator: 'is',
        parent_value: 'service_request_fields',
        value: 'requested_for',
        field_type: 'custom_dropdown'
      }
      test_instance = Object.new.extend(Va::ReaderNode)
      result = test_instance.decode_node(node, ticket)

      expect(result[0][:value]).to be_nil
    end

    it 'test decode method for sr_fields'  do
      category = create_service_category
      sr_item = create_service_item(category.id)
      add_custom_fields_to_item(sr_item)
      date_fields = sr_item.fs_visible_fields.filter { |i| i if i.field_type == 'custom_date' }
      sr_ticket = create_service_request
      sr_ticket.update({
        requested_catalog_items: [create_catalog_requested_item(sr_ticket.id, sr_item.id, 1)]
      })
      allow(@test_object).to receive(:custom_eval).and_return(sr_ticket)
      allow_any_instance_of(Catalog::RequestedItem).to receive(:custom_fields_hash).and_return({ date_fields.first.name => '17-07-2022' })
      node = {
        value: date_fields.first.name,
        sr_fields: {
          "#{sr_item.id}" => {
            'name' => sr_item.name,
            'value' => date_fields.first.name
          }
        },
        date_field: true
      }

      result = @test_object.decode_node(node, sr_ticket)

      expect(result[0][:value].to_date).to be_eql('17-07-2022'.to_date)
    end

    context 'Nested Field choices & field' do
      it 'test decode method for nested fields with valid Incident ticket - deleted choice'  do
        nested_field = create_ticket_nested_field
        create_ticket_field_mapping(Account.current.id, { workspace_id: Workspace.current.display_id })
        clear_all_ws_ticket_field_cache(Account.current)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:retrieve_ff_values).and_return({})
        allow_any_instance_of(Helpdesk::Ticket).to receive(nested_field.first.name).and_return('test')
        ticket = create_ticket
        node = {
            name: "category",
            operator: "is",
            field_type: "nested_field",
            value: nested_field.first.name,
            rule_type: "nested_rule",
            nested_rules: [
              {
                name: "sub_category",
                value: "",
                column_name: "sub_category"
              },
              {
                name: "item_category",
                value: "",
                column_name: "item_category"
              }
            ],
            parent_value: "ticket_fields",
            field_id: "921dcd6c-87d4-4008-8d3f-2394f24e302c",
            nested_label: "Ticket Fields.level1"
          }
        test_instance = Object.new.extend(Va::ReaderNode)
        allow(test_instance).to receive(:field).and_return(nested_field.first)
        expect { test_instance.decode_node(node, ticket) }.to raise_error(NoMethodError)
      end

      it 'test decode method for nested fields with valid Incident ticket - deleted choice - flag enabled'  do
        nested_field = create_ticket_nested_field
        create_ticket_field_mapping(Account.current.id, { workspace_id: Workspace.current.display_id })
        clear_all_ws_ticket_field_cache(Account.current)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:retrieve_ff_values).and_return({})
        allow_any_instance_of(Helpdesk::Ticket).to receive(nested_field.first.name).and_return('test')
        allow_any_instance_of(Account).to receive(:er_wf_sep_observability?).and_return(true)
        ticket = create_ticket
        node = {
            name: "category",
            operator: "is",
            field_type: "nested_field",
            value: nested_field.first.name,
            rule_type: "nested_rule",
            nested_rules: [
              {
                name: "sub_category",
                value: "",
                column_name: "sub_category"
              },
              {
                name: "item_category",
                value: "",
                column_name: "item_category"
              }
            ],
            parent_value: "ticket_fields",
            field_id: "921dcd6c-87d4-4008-8d3f-2394f24e302c",
            nested_label: "Ticket Fields.level1"
          }
        test_instance = Object.new.extend(Va::ReaderNode)
        allow(test_instance).to receive(:field).and_return(nested_field.first)
        result = test_instance.decode_node(node, ticket)
        expect(result[0][:value]).to be_nil
      end

      it 'test decode method for nested fields with valid Incident ticket - deleted field'  do
        nested_field = create_ticket_nested_field
        allow_any_instance_of(Helpdesk::Ticket).to receive(:retrieve_ff_values).and_return({})
        allow_any_instance_of(Helpdesk::Ticket).to receive(nested_field.first.name).and_return('test')
        ticket = create_ticket
        node = {
            name: "category",
            operator: "is",
            field_type: "nested_field",
            value: nested_field.first.name,
            rule_type: "nested_rule",
            nested_rules: [
              {
                name: "sub_category",
                value: "",
                column_name: "sub_category"
              },
              {
                name: "item_category",
                value: "",
                column_name: "item_category"
              }
            ],
            parent_value: "ticket_fields",
            field_id: "921dcd6c-87d4-4008-8d3f-2394f24e302c",
            nested_label: "Ticket Fields.level1"
          }
        test_instance = Object.new.extend(Va::ReaderNode)
        expect { test_instance.decode_node(node, ticket) }.to raise_error(NoMethodError)
      end

      it 'test decode method for nested fields with valid Incident ticket - deleted field - flag enabled'  do
        nested_field = create_ticket_nested_field
        allow_any_instance_of(Helpdesk::Ticket).to receive(:retrieve_ff_values).and_return({})
        allow_any_instance_of(Helpdesk::Ticket).to receive(nested_field.first.name).and_return('test')
        allow_any_instance_of(Account).to receive(:er_wf_sep_observability?).and_return(true)
        ticket = create_ticket
        node = {
            name: "category",
            operator: "is",
            field_type: "nested_field",
            value: nested_field.first.name,
            rule_type: "nested_rule",
            nested_rules: [
              {
                name: "sub_category",
                value: "",
                column_name: "sub_category"
              },
              {
                name: "item_category",
                value: "",
                column_name: "item_category"
              }
            ],
            parent_value: "ticket_fields",
            field_id: "921dcd6c-87d4-4008-8d3f-2394f24e302c",
            nested_label: "Ticket Fields.level1"
          }
        test_instance = Object.new.extend(Va::ReaderNode)
        result = test_instance.decode_node(node, ticket)

        expect(result[0][:value]).to be_nil
      end

      it 'test decode method for nested fields with valid Incident ticket - correct configs'  do
        nested_field = create_ticket_nested_field
        create_ticket_field_mapping(Account.current.id, { workspace_id: Workspace.current.display_id })
        clear_all_ws_ticket_field_cache(Account.current)
        choice = nested_field.first.picklist_values.first
        allow_any_instance_of(Helpdesk::Ticket).to receive(:retrieve_ff_values).and_return({})
        allow_any_instance_of(Helpdesk::Ticket).to receive(nested_field.first.name).and_return(choice.value)
        ticket = create_ticket
        node = {
            name: "category",
            operator: "is",
            field_type: "nested_field",
            value: nested_field.first.name,
            rule_type: "nested_rule",
            nested_rules: [
              {
                name: "sub_category",
                value: "",
                column_name: "sub_category"
              },
              {
                name: "item_category",
                value: "",
                column_name: "item_category"
              }
            ],
            parent_value: "ticket_fields",
            field_id: "921dcd6c-87d4-4008-8d3f-2394f24e302c",
            nested_label: "Ticket Fields.level1"
          }
        test_instance = Object.new.extend(Va::ReaderNode)
        allow(test_instance).to receive(:field).and_return(nested_field.first)
        result = test_instance.decode_node(node, ticket)
        expect(result[0][:value]).to be_eql(choice.display_id)
      end

      it 'test decode method for nested fields with valid Incident ticket - correct configs - flag enabled'  do
        nested_field = create_ticket_nested_field
        create_ticket_field_mapping(Account.current.id, { workspace_id: Workspace.current.display_id })
        clear_all_ws_ticket_field_cache(Account.current)
        choice = nested_field.first.picklist_values.first
        allow_any_instance_of(Helpdesk::Ticket).to receive(:retrieve_ff_values).and_return({})
        allow_any_instance_of(Helpdesk::Ticket).to receive(nested_field.first.name).and_return(choice.value)
        allow_any_instance_of(Account).to receive(:er_wf_sep_observability?).and_return(true)
        ticket = create_ticket
        node = {
            name: "category",
            operator: "is",
            field_type: "nested_field",
            value: nested_field.first.name,
            rule_type: "nested_rule",
            nested_rules: [
              {
                name: "sub_category",
                value: "",
                column_name: "sub_category"
              },
              {
                name: "item_category",
                value: "",
                column_name: "item_category"
              }
            ],
            parent_value: "ticket_fields",
            field_id: "921dcd6c-87d4-4008-8d3f-2394f24e302c",
            nested_label: "Ticket Fields.level1"
          }
        test_instance = Object.new.extend(Va::ReaderNode)
        allow(test_instance).to receive(:field).and_return(nested_field.first)
        result = test_instance.decode_node(node, ticket)
        expect(result[0][:value]).to be_eql(choice.display_id)
      end
    end

    it 'test decode method for nested fields with valid SR ticket'  do
      category = create_service_category
      sr_item = create_service_item_with_all_custom_fields(category.id)
      nested_field = sr_item.fs_visible_fields.filter { |i| i if i.field_type == 'nested_field' }
      sr_ticket = create_service_request
      req_item = create_catalog_requested_item(sr_ticket.id, sr_item.id, 1)
      req_item_value = req_item.build_requested_item_value
      req_item_value.requested_item_id = req_item.id
      req_item_value.save!
      sr_ticket.update({
        requested_catalog_items: [req_item]
      })
      allow(@test_object).to receive(:custom_eval).and_return(sr_ticket)
      node = {
          name: "category",
          operator: "is",
          field_type: "default_category",
          value: nested_field.first.name,
          rule_type: "nested_rule",
          nested_rules: [
            {
              name: "sub_category",
              value: "",
              column_name: "sub_category"
            },
            {
              name: "item_category",
              value: "",
              column_name: "item_category"
            }
          ],
          parent_value: "service_request_fields",
          item_id: sr_item.id,
          field_id: "921dcd6c-87d4-4008-8d3f-2394f24e302c",
          nested_label: "Service Request Fields.level1"
        }
      test_instance = Object.new.extend(Va::ReaderNode)
      result = test_instance.decode_node(node, sr_ticket)

      expect(result[0][:value]).to be_nil
    end

    it 'test decode method for nested fields with invalid incident ticket'  do
      category = create_service_category
      sr_item = create_service_item_with_all_custom_fields(category.id)
      nested_field = sr_item.fs_visible_fields.filter { |i| i if i.field_type == 'nested_field' }
      ticket = create_ticket
      allow(@test_object).to receive(:custom_eval).and_return(ticket)
      node = {
          name: "category",
          operator: "is",
          field_type: "default_category",
          value: nested_field.first.name,
          rule_type: "nested_rule",
          nested_rules: [
            {
              name: "sub_category",
              value: "",
              column_name: "sub_category"
            },
            {
              name: "item_category",
              value: "",
              column_name: "item_category"
            }
          ],
          parent_value: "service_request_fields",
          item_id: sr_item.id,
          field_id: "921dcd6c-87d4-4008-8d3f-2394f24e302c",
          nested_label: "Service Request Fields.level1"
        }
      test_instance = Object.new.extend(Va::ReaderNode)
      result = test_instance.decode_node(node, ticket)
      expect(result[0][:value]).to be_nil
    end

    it 'test decode method for custom_dropdown with invalid incident ticket'  do
      category = create_service_category
      sr_item = create_service_item_with_all_custom_fields(category.id)
      dropdown_fields = sr_item.fs_visible_fields.filter { |i| i if i.field_type == 'custom_dropdown' }
      ticket = create_ticket
      allow(@test_object).to receive(:custom_eval).and_return(ticket)
      node = {
          name: "dropdown",
          operator: "is",
          field_type: "custom_dropdown",
          value: dropdown_fields.first.name,
          parent_value: "service_request_fields",
          item_id: sr_item.id,
          field_id: "921dcd6c-87d4-4008-8d3f-2394f24e302c",
        }
      test_instance = Object.new.extend(Va::ReaderNode)
      result = test_instance.decode_node(node, ticket)
      expect(result[0][:value]).to be_nil
    end

    it 'test display_id method' do

      @account.ticket_fields.where(field_type: 'custom_dropdown').destroy_all
      @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @primary_ws = Workspace.primary_workspace
      @primary_ws.make_current
      if Workspace.current.ticket_fields.blank?
        create_ticket_field_mapping(@account.id, { workspace_id: @primary_ws.display_id })
        Workspace.current.ticket_fields.reload
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
        Workspace.current.clear_ticket_fields_from_cache
      end
      ticket_drop_field = create_custom_field_dropdown(Faker::Lorem.characters(number: 5), %w(India Australia England), true, @primary_ws.display_id)
      ticket = create_ticket
      allow(ticket).to receive(:"#{ticket_drop_field.name}").and_return('India')
      allow_any_instance_of(Workspace).to receive(:ticket_fields_from_cache).and_return(@account.ticket_fields_from_cache)
      node = { name: 'placeholder_display_id', value: ticket_drop_field.name, field_type: :custom_dropdown }
      test_instance = Object.new.extend(Va::ReaderNode)
      # custom dropdown test case
      result = test_instance.safe_send(:display_id, ticket, node)
      expect(result[:value]).to be_eql(ticket_drop_field.reload.picklist_values.find_by(value: 'India').display_id)
      # custom user test case
      user = User.new(name: Faker::Lorem.characters(number: 10))
      node = { name: 'user_display_id', value: :name, field_type: :custom_dropdown }
      result = test_instance.safe_send(:display_id, user, node)
      expect(result[:value]).to be_nil
      # default category test case
      node = { value: :category, nested_rules: []}
      picklist_val = @account.shared_picklist_value_from_cache.first
      result = test_instance.safe_send(:tpcr_nested_display_id, node, ticket, 'category', picklist_val[:value], :ticket)
      expect(result[:value]).to be_eql(picklist_val[:display_id])
    end

    it 'logs warning for result value without parent type' do
      ticket = create_ticket
      allow(Rails.logger).to receive(:info)
      node = { value: 'result', parent_value: 'E1 - test' }

      Object.new.extend(Va::ReaderNode).decode_node(node, ticket)

      expect(Rails.logger).to have_received(:info).with(
        "#Decode Node - expression without parent type for acc #{Account.current.id}"
      )
    end

    it 'does not log warning for result value with parent type' do
      ticket = create_ticket
      task = create_task({
        taskable_type: 'Helpdesk::Ticket',
        taskable_id: ticket.id,
        status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
        taskable_display_id: ticket.display_id
      })
      allow(Rails.logger).to receive(:info)
      node = { value: 'result', parent_type: 'expression', parent_value: 'E1 - test' }

      Object.new.extend(Va::ReaderNode).decode_node(node, task)

      expect(Rails.logger).not_to have_received(:info)
    end

    it 'does not log warning for non-result value' do
      ticket = create_ticket
      task = create_task({
        taskable_type: 'Helpdesk::Ticket',
        taskable_id: ticket.id,
        status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
        taskable_display_id: ticket.display_id
      })
      allow(Rails.logger).to receive(:info)
      node = { value: 'some_other_value', parent_value: 'E1 - test' }

      Object.new.extend(Va::ReaderNode).decode_node(node, task)

      expect(Rails.logger).not_to have_received(:info)
    end
  end

  context '#decode method for drop fields' do
    it 'test decode method for SR drop fields with values - present case' do
      service_request = create_service_request
      category = create_service_category
      item = create_service_item(category.id)
      add_custom_fields_to_item(item)
      service_request.update({
        requested_catalog_items: [create_catalog_requested_item(service_request.id, item.id, 1)]
      })
      requested_item = service_request.requested_catalog_items.first
      field = requested_item.item.fields.detect { |i| i if i.field_type == 'custom_dropdown' }
      requested_item.requested_item_value_attributes = { field.name => field.choices.map(&:value).first }
      requested_item.save!
      test_instance = Object.new.extend(Va::ReaderNode)
      node = { name: 'drop', operator: 'is', parent_value: 'service_request_fields', value: field.name, field_type: 'custom_dropdown', item_id: item.id, field_id: field.id }
      allow(test_instance).to receive(:custom_eval).and_return(requested_item)
      result = test_instance.decode_node(node, service_request)
      expect(result[0][:value]).to be_eql(field.choices.first.id)
    end

    it 'test decode method for SR drop fields - not present' do
      service_request = create_service_request
      category = create_service_category
      item = create_service_item(category.id)
      add_custom_fields_to_item(item)
      service_request.update({
        requested_catalog_items: [create_catalog_requested_item(service_request.id, item.id, 1)]
      })
      requested_item = service_request.requested_catalog_items.first
      field = requested_item.item.fields.detect { |i| i if i.field_type == 'custom_dropdown' }
      test_instance = Object.new.extend(Va::ReaderNode)
      field_name = "cf_#{Faker::Lorem.characters(number: 5)}_#{Account.current.id}"
      node = { name: 'drop', operator: 'is', parent_value: 'service_request_fields', value: field_name, field_type: 'custom_dropdown', item_id: item.id, field_id: field.id }
      allow(test_instance).to receive(:custom_eval).and_return(requested_item)
      expect { test_instance.decode_node(node, service_request) }.to raise_error(Workflow::Exceptions::Reader::NotFoundError)
      expect { requested_item.safe_send(field.name) }.to raise_error(NoMethodError)
    end

    it 'test decode method for requester drop fields - not present case' do
      ticket = create_ticket
      test_instance = Object.new.extend(Va::ReaderNode)
      field_name = "cf_#{Faker::Lorem.characters(number: 5)}_#{Account.current.id}"
      node = { name: 'drop', operator: 'is', parent_value: 'requester_fields', value: field_name, field_type: 'custom_dropdown' }
      allow(test_instance).to receive(:custom_eval).and_return(ticket.requester)
      expect { test_instance.decode_node(node, ticket) }.to raise_error(Workflow::Exceptions::Reader::NotFoundError)
      expect { ticket.requester.safe_send(field_name) }.to raise_error(NoMethodError)
    end

    it 'test decode method for ticket drop fields - not present case' do
      ticket = create_ticket
      test_instance = Object.new.extend(Va::ReaderNode)
      field_name = "#{Faker::Lorem.characters(number: 5)}_#{Account.current.id}"
      node = { name: 'drop', operator: 'is', parent_value: 'ticket_fields', value: field_name, field_type: 'custom_dropdown' }
      allow(test_instance).to receive(:custom_eval).and_return(ticket)
      expect { test_instance.decode_node(node, ticket) }.to raise_error(Workflow::Exceptions::Reader::NotFoundError)
      expect { ticket.safe_send(field_name) }.to raise_error(NoMethodError)
    end

    it 'test decode method for change drop fields - not present case' do
      change = create_change
      test_instance = Object.new.extend(Va::ReaderNode)
      field_name = "#{Faker::Lorem.characters(number: 5)}_#{Account.current.id}"
      node = { name: 'drop', operator: 'is', parent_value: 'change_fields', value: field_name, field_type: 'custom_dropdown' }
      allow(test_instance).to receive(:custom_eval).and_return(change)
      expect { test_instance.decode_node(node, change) }.to raise_error(Workflow::Exceptions::Reader::NotFoundError)
      expect { change.safe_send(field_name) }.to raise_error(NoMethodError)
    end

    it 'test decode method for release drop fields - not present case' do
      release = create_release
      test_instance = Object.new.extend(Va::ReaderNode)
      field_name = "#{Faker::Lorem.characters(number: 5)}_#{Account.current.id}"
      node = { name: 'drop', operator: 'is', parent_value: 'release_fields', value: field_name, field_type: 'custom_dropdown' }
      allow(test_instance).to receive(:custom_eval).and_return(release)
      expect { test_instance.decode_node(node, release) }.to raise_error(Workflow::Exceptions::Reader::NotFoundError)
      expect { release.safe_send(field_name) }.to raise_error(NoMethodError)
    end

    it 'test decode method for problem drop fields - not present case' do
      problem = create_problem
      test_instance = Object.new.extend(Va::ReaderNode)
      field_name = "#{Faker::Lorem.characters(number: 5)}_#{Account.current.id}"
      node = { name: 'drop', operator: 'is', parent_value: 'problem_fields', value: field_name, field_type: 'custom_dropdown' }
      allow(test_instance).to receive(:custom_eval).and_return(problem)
      expect { test_instance.decode_node(node, problem) }.to raise_error(Workflow::Exceptions::Reader::NotFoundError)
      expect { problem.safe_send(field_name) }.to raise_error(NoMethodError)
    end
  end

  context '#test decode_node for action node default field configs' do
    it 'should test decode for default fields in reader node - context data present' do
      ticket = create_ticket
      urgency_field_name = Faker::Lorem.characters(number: 10)
      urgency_value = 3
      node = {name: 'urgency', value: urgency_field_name, parent_type: 'reader', parent_value: '60001', multilevel_key: 'R1', multilevel_label: 'R1.triche'}
      test_instance = Object.new.extend(Va::ReaderNode)
      allow(test_instance).to receive(:custom_eval).and_return(ticket)
      allow(test_instance).to receive(:retrieve_node_context).and_return({'60001' => { Va::Constants::BO_RECORDS => true, "#{urgency_field_name}" => urgency_value }})
      node, skip_action = test_instance.decode_node(node, ticket)
      expect(skip_action).to be_eql(false)
      expect(node[:value]).to be_eql(urgency_value)
    end

    it 'should test decode for default fields in reader node - context data not present' do
      ticket = create_ticket
      urgency_field_name = Faker::Lorem.characters(number: 10)
      node = {name: 'urgency', value: urgency_field_name, parent_type: 'reader', parent_value: '60001', multilevel_key: 'R1', multilevel_label: 'R1.triche'}
      test_instance = Object.new.extend(Va::ReaderNode)
      allow(test_instance).to receive(:custom_eval).and_return(ticket)
      allow(test_instance).to receive(:retrieve_node_context).and_return({'60001' => {Va::Constants::BO_RECORDS => false }})
      node, skip_action = test_instance.decode_node(node, ticket)
      expect(skip_action).to be_eql(true)
      expect(node[:value]).to be_nil
    end

    it 'should test decode for default fields in reader node when name is not present - context data not present' do
      ticket = create_ticket
      urgency_field_name = Faker::Lorem.characters(number: 10)
      node = { value: urgency_field_name, parent_type: 'reader', parent_value: '60001', multilevel_key: 'R1', multilevel_label: 'R1.triche'}
      test_instance = Object.new.extend(Va::ReaderNode)
      allow(test_instance).to receive(:custom_eval).and_return(ticket)
      allow(test_instance).to receive(:retrieve_node_context).and_return({'60001' => {Va::Constants::BO_RECORDS => false }})
      node, skip_action = test_instance.decode_node(node, ticket)
      expect(skip_action).to be_eql(false)
      expect(node[:value]).to be_nil
    end
  end

  describe '#raise_user_field_error' do
    let(:cf_deleted_field_error) { NoMethodError.new("undefined method `cf_ultimo_dia' for an instance of User") }
    let(:cf_field_different_error) { NoMethodError.new("undefined method `cf_other_field' for an instance of User") }
    let(:non_cf_no_method_error) { NoMethodError.new("undefined method `some_regular_method' for an instance of User") }
    let(:other_error) { StandardError.new("some other error") }
    let(:no_undefined_method_error) { NoMethodError.new("some other NoMethodError message") }

    before do
      allow(Rails.logger).to receive(:info)
    end

    context 'when all conditions are met for custom field detection' do
    it 'raises InvalidConfiguration with custom field not found message' do
      expect do
          @test_object.send(:raise_user_field_error, 'cf_ultimo_dia', cf_deleted_field_error)
        end.to raise_error(Workflow::Exceptions::Common::InvalidConfiguration) do |error|
          expect(error.message).to include("Custom field 'cf_ultimo_dia' not found")
          expect(error.message).to include("undefined method `cf_ultimo_dia' for an instance of User")
        end
    end

    it 'logs the error message to Rails logger' do
      expect(Rails.logger).to receive(:info) do |message|
        expect(message).to include("Custom field 'cf_ultimo_dia' not found")
        expect(message).to include("undefined method `cf_ultimo_dia'")
      end

      expect do
        @test_object.send(:raise_user_field_error, 'cf_ultimo_dia', cf_deleted_field_error)
      end.to raise_error(Workflow::Exceptions::Common::InvalidConfiguration)
    end

    it 'works for any cf_ field even if error mentions different field' do
    expect do
      @test_object.send(:raise_user_field_error, 'cf_other_field', cf_field_different_error)
    end.to raise_error(Workflow::Exceptions::Common::InvalidConfiguration) do |error|
      expect(error.message).to include("Custom field 'cf_other_field' not found")
      expect(error.message).to include("undefined method `cf_other_field'")
    end
  end
  end

    context 'when conditions are NOT met for custom field detection' do
      context 'field name does not start with cf_' do
    it 'raises UnexpectedError with generic error message' do
    expect do
      @test_object.send(:raise_user_field_error, 'some_regular_method', non_cf_no_method_error)
    end.to raise_error(Workflow::Exceptions::Common::UnexpectedError) do |error|
      expect(error.message).to include("Unexpected Error")
      expect(error.message).to include("undefined method `some_regular_method'")
      expect(error.message).to include("NoMethodError")
    end
  end

    it 'does not log to Rails logger' do
      expect(Rails.logger).not_to receive(:info)

      expect do
        @test_object.send(:raise_user_field_error, 'some_regular_method', non_cf_no_method_error)
      end.to raise_error(Workflow::Exceptions::Common::UnexpectedError)
    end
  end

      context 'error message does not contain "undefined method"' do
    it 'raises UnexpectedError with generic error message' do
    expect do
      @test_object.send(:raise_user_field_error, 'cf_ultimo_dia', no_undefined_method_error)
    end.to raise_error(Workflow::Exceptions::Common::UnexpectedError) do |error|
  expect(error.message).to include("Unexpected Error")
  expect(error.message).to include("some other NoMethodError message")
end
  end

  end

      context 'error is not a NoMethodError' do
    it 'raises UnexpectedError with generic error message' do
    expect do
      @test_object.send(:raise_user_field_error, 'cf_ultimo_dia', other_error)
    end.to raise_error(Workflow::Exceptions::Common::UnexpectedError) do |error|
      expect(error.message).to include("Unexpected Error")
      expect(error.message).to include("some other error")
      expect(error.message).to include("StandardError")
    end
  end

  end
    end

    context 'edge cases' do
    it 'handles nil field_value gracefully' do
  expect do
    @test_object.send(:raise_user_field_error, nil, cf_deleted_field_error)
  end.to raise_error(Workflow::Exceptions::Common::UnexpectedError) do |error|
    expect(error.message).to include("Unexpected Error")
  end
end

    it 'handles empty string field_value gracefully' do
    expect do
      @test_object.send(:raise_user_field_error, '', cf_deleted_field_error)
    end.to raise_error(Workflow::Exceptions::Common::UnexpectedError) do |error|
        expect(error.message).to include("Unexpected Error")
      end
  end

    it 'handles field_value that is not a string' do
      expect do
        @test_object.send(:raise_user_field_error, 123, cf_deleted_field_error)
      end.to raise_error(Workflow::Exceptions::Common::UnexpectedError) do |error|
        expect(error.message).to include("Unexpected Error")
      end
    end
  end

    context 'real-world integration scenarios' do
    it 'handles errors from requester field access' do
    real_error = NoMethodError.new("undefined method 'cf_ultimo_dia' for an instance of User")

    expect do
      @test_object.send(:raise_user_field_error, 'cf_ultimo_dia', real_error)
    end.to raise_error(Workflow::Exceptions::Common::InvalidConfiguration) do |error|
  expect(error.message).to include("Custom field 'cf_ultimo_dia' not found")
end
  end

    it 'handles errors from requested_for_user field access' do
    real_error = NoMethodError.new("undefined method 'cf_department' for an instance of User")

    expect do
      @test_object.send(:raise_user_field_error, 'cf_department', real_error)
    end.to raise_error(Workflow::Exceptions::Common::InvalidConfiguration) do |error|
      expect(error.message).to include("Custom field 'cf_department' not found")
    end
  end

    it 'logs the error for debugging purposes' do
      real_error = NoMethodError.new("undefined method 'cf_ultimo_dia' for an instance of User")

      expect(Rails.logger).to receive(:info) do |message|
        expect(message).to include("Custom field 'cf_ultimo_dia' not found")
      end

      expect do
        @test_object.send(:raise_user_field_error, 'cf_ultimo_dia', real_error)
      end.to raise_error(Workflow::Exceptions::Common::InvalidConfiguration)
    end
  end
  end

  context 'decode_node method with set_requester and set_request_for logic' do
    it 'should handle set_requester node with readers present' do
      node = {
        name: 'set_requester',
        readers: [{ 'id' => 'R1', 'node_id' => '60001', 'value' => 'user_1' }]
      }
      user_id = Account.current.users.first.id.to_s
      allow(@test_object).to receive(:functional_node_value).and_return([{ value: user_id }, false])
      evaluate_on = @account.tickets.last
      result, status = @test_object.decode_node(node, evaluate_on)
      expect(result[:value]).to eq(user_id)
      expect(status).to eq(false)
    end

    it 'should handle set_request_for node with readers present' do
      node = {
        name: 'set_request_for',
        readers: [{ 'id' => 'R1', 'node_id' => '60002', 'value' => 'user_2' }]
      }
      user_id = Account.current.users.last.id.to_s
      allow(@test_object).to receive(:functional_node_value).and_return([{ value: user_id }, true])
      evaluate_on = @account.tickets.last
      result, status = @test_object.decode_node(node, evaluate_on)
      expect(result[:value]).to eq(user_id)
      expect(status).to eq(true)
    end

    it 'should return node and false when readers not present' do
      node = {
        name: 'set_requester',
        readers: nil
      }
      evaluate_on = @account.tickets.last
      result, status = @test_object.decode_node(node, evaluate_on)
      expect(result).to eq(node)
      expect(status).to eq(false)
    end
  end

  context 'handle_date_field method' do
    it 'should return true when node value is nil for default date fields' do
      node = { name: 'due_by', value: nil, date_only: 'false' }
      result = @test_object.safe_send(:handle_date_field, node, nil)
      expect(result).to eq(true)
    end

    it 'should return false when node value is present for default date fields' do
      node = { name: 'due_by', value: '2023-01-01', date_only: 'false' }
      result = @test_object.safe_send(:handle_date_field, node, nil)
      expect(result).to eq(false)
    end

    it 'should return false for non-default date fields' do
      node = { name: 'custom_date', value: nil, date_only: 'false' }
      result = @test_object.safe_send(:handle_date_field, node, nil)
      expect(result).to eq(false)
    end
  end

  context 'resolve_sr_fields method' do
    it 'should return custom fields hash when req_item is present' do
      service_request = create_service_request
      # Build inputs but don't rely on real Catalog::Item internals
      item_id = 12345
      node = { sr_fields: { item_id.to_s => { 'value' => 'test_field' } } }
      # Stub the chain requested_catalog_items.includes(:item).find_by to return a double
      fake_relation = double('RequestedItemsRelation')
      fake_req_item = double('RequestedItem', custom_fields_hash: { 'test_field' => 'test_value' })
      allow(service_request).to receive(:requested_catalog_items).and_return(fake_relation)
      allow(fake_relation).to receive(:includes).with(:item).and_return(fake_relation)
      allow(fake_relation).to receive(:find_by).with(item_id: item_id.to_s).and_return(fake_req_item)
      result = @test_object.safe_send(:resolve_sr_fields, node, service_request)
      expect(result).to eq('test_value')
    end

    it 'should return nil when req_item is not present' do
      service_request = create_service_request
      node = { sr_fields: { '123' => { 'value' => 'test_field' } } }
      allow(service_request.requested_catalog_items).to receive(:includes).and_return(service_request.requested_catalog_items)
      allow(service_request.requested_catalog_items).to receive(:find_by).and_return(nil)
      result = @test_object.safe_send(:resolve_sr_fields, node, service_request)
      expect(result).to be_nil
    end
  end

  context 'parse_time_value method' do
    it 'should return nil when value is blank' do
      result = @test_object.safe_send(:parse_time_value, '')
      expect(result).to be_nil
      result = @test_object.safe_send(:parse_time_value, nil)
      expect(result).to be_nil
    end

    it 'should return value when value is already Time or Date' do
      time_val = Time.zone.now
      date_val = Time.zone.today
      result = @test_object.safe_send(:parse_time_value, time_val)
      expect(result).to eq(time_val)
      result = @test_object.safe_send(:parse_time_value, date_val)
      expect(result).to eq(date_val)
    end

    it 'should parse string value to time' do
      result = @test_object.safe_send(:parse_time_value, '2023-01-01')
      expect(result).to be_a(Time)
    end
  end

  context 'functional_node_value method with nested fields and JsonDrop' do
    it 'should handle nested field when nested_rules present and column_type in NESTED_FIELD_TYPE' do
      node = {
        parent_value: '60001',
        value: 'nested_field',
        nested_rules: [{ name: 'sub_field', value: '', column_name: 'sub_field' }]
      }
      node_value = { 'nested_field' => { 'nested_fields' => { 'sub_field' => 'sub_value' } } }
      data = { '60001' => node_value }
      allow(@test_object).to receive(:retrieve_node_context).and_return(data)
      result, skip_action = @test_object.safe_send(:functional_node_value, node, nil, :nested_field)
      expect(result[:value]).to eq('sub_value')
      expect(skip_action).to eq(false)
    end

    it 'should handle JsonDrop with resolve_path when parent_type is parser' do
      node = {
        parent_value: '60001',
        value: 'field.subfield',
        parent_type: 'parser'
      }
      json_drop = double('JsonDrop')
      allow(json_drop).to receive(:is_a?).with(JsonDrop).and_return(true)
      allow(json_drop).to receive(:resolve_path).with(%w[field subfield]).and_return('resolved_value')
      node_value = json_drop
      data = { '60001' => node_value }
      allow(@test_object).to receive(:retrieve_node_context).and_return(data)
      result, _skip_action = @test_object.safe_send(:functional_node_value, node, nil)
      expect(result[:value]).to eq('resolved_value')
    end

    it 'should not resolve when parent_type is parser but value is not JsonDrop' do
      node = {
        parent_value: '60001',
        value: 'field.subfield',
        parent_type: 'parser'
      }
      non_drop = double('NonDrop')
      allow(non_drop).to receive(:is_a?).with(JsonDrop).and_return(false)
      data = { '60001' => non_drop }
      allow(@test_object).to receive(:retrieve_node_context).and_return(data)

      result, _skip_action = @test_object.safe_send(:functional_node_value, node, nil)

      expect(result[:value]).to be_nil
    end

    it 'should handle dig operation and set data_source_type for cab' do
      node = {
        parent_value: '60001',
        value: 'cab_field'
      }
      node_value = {
        'cab_field' => 'cab_value',
        'cab_field_data_source_type' => Itil::BusinessObject::BoConstants::LOOKUP_ID_BY_NAME[:cab]
      }
      data = { '60001' => node_value }
      allow(@test_object).to receive(:retrieve_node_context).and_return(data)
      result, _skip_action = @test_object.safe_send(:functional_node_value, node, nil)
      expect(result[:value]).to eq('cab_value')
      expect(result[:data_source_type]).to eq(Itil::BusinessObject::BoConstants::LOOKUP_ID_BY_NAME[:cab])
    end

    it 'should handle dig operation without setting data_source_type when non-cab or missing' do
      node = {
        parent_value: '60001',
        value: 'normal_field'
      }
      node_value = {
        'normal_field' => 'normal_value',
        'normal_field_data_source_type' => 'non_cab_type'
      }
      data = { '60001' => node_value }
      allow(@test_object).to receive(:retrieve_node_context).and_return(data)
      result, _skip_action = @test_object.safe_send(:functional_node_value, node, nil)
      expect(result[:value]).to eq('normal_value')
      expect(result.key?(:data_source_type)).to be_falsey
    end
  end

  context 'label_prefix method' do
    it 'should return R for reader node type' do
      result = @test_object.safe_send(:label_prefix, :reader)
      expect(result).to eq('R')
    end

    it 'should return nil for other node types' do
      result = @test_object.safe_send(:label_prefix, :other)
      expect(result).to be_nil
    end
  end

  context 'handle_nested_field method' do
    it 'should handle nested field with present nested_columns' do
      node = { nested_rules: [{ name: 'sub1' }, { name: 'sub2' }] }
      node_value = {
        'test_field' => {
          'nested_fields' => {
            'field1' => 'value1',
            'field2' => 'value2',
            'test_field_value' => 'skip_this'
          }
        }
      }
      result_node, skip_action = @test_object.safe_send(:handle_nested_field, node, node_value, 'test_field')
      expect(result_node[:value]).to eq('value1')
      expect(result_node[:nested_rules][0][:value]).to eq('value2')
      expect(skip_action).to eq(false)
    end

    it 'should return skip_action true when nested_columns not present' do
      node = { nested_rules: [] }
      node_value = { 'test_field' => nil }
      skip_action = @test_object.safe_send(:handle_nested_field, node, node_value, 'test_field')
      expect(skip_action).to include(true)
    end

    it 'should skip fields ending with _value' do
      node = { nested_rules: [{}] }
      node_value = {
        'test_field' => {
          'nested_fields' => {
            'test_field_value' => 'should_skip',
            'field1' => 'value1'
          }
        }
      }
      result_node, _skip_action = @test_object.safe_send(:handle_nested_field, node, node_value, 'test_field')
      expect(result_node[:value]).to eq('value1')
    end

    it 'should not set nested_rules when level - 1 rule is absent' do
      node = { nested_rules: [] }
      node_value = {
        'test_field' => {
          'nested_fields' => {
            'field1' => 'value1',
            'field2' => 'value2'
          }
        }
      }
      result_node, skip_action = @test_object.safe_send(:handle_nested_field, node, node_value, 'test_field')
      expect(result_node[:value]).to eq('value1')
      expect(result_node[:nested_rules]).to eq([])
      expect(skip_action).to eq(false)
    end
  end

  context 'handle_send_email_to method' do
    it 'should set cab key when data_type is cab' do
      node = {
        email_to: { 'user' => ['R1'] },
        field_name: :email_to
      }
      cab_data_type = Itil::BusinessObject::BoConstants::LOOKUP_ID_BY_NAME[:cab]
      result = @test_object.safe_send(:handle_send_email_to, node, 123, 'R1', nil, cab_data_type)
      expect(result[:email_to]['cab']).to include(123)
      expect(result[:email_to]['user']).not_to include('R1')
    end

    it 'should set ag_list key when type is group' do
      node = {
        email_to: { 'user' => ['R1'] },
        field_name: :email_to
      }
      result = @test_object.safe_send(:handle_send_email_to, node, 456, 'R1', 'group', false)
      expect(result[:email_to]['ag_list']).to include(456)
      expect(result[:email_to]['user']).not_to include('R1')
    end
  end

  context 'handle_add_note method' do
    it 'should return node when user is not present' do
      node = { identity: 'test_note' }
      allow(Account.current.users).to receive_message_chain(:select, :find_by).and_return(nil)
      result = @test_object.safe_send(:handle_add_note, node, 999, 'R1')
      expect(result).to eq(node)
    end

    it 'should format user name and email when user is present' do
      user = double('User', name: 'Test User', email: 'test@example.com')
      node = { identity: 'test_note', value_test_note: 'R1' }
      allow(Account.current.users).to receive_message_chain(:select, :find_by).and_return(user)
      result = @test_object.safe_send(:handle_add_note, node, user.object_id, 'R1')
      expect(result[:value_test_note]).to eq('Test User <test@example.com>')
    end
  end

  context 'handle_send_approval_mail method' do
    it 'should handle reader_data array deletion and flattening' do
      node = {
        value: {
          'reader_data' => %w[R1 existing_data]
        }
      }
      result = @test_object.safe_send(:handle_send_approval_mail, node, 123, 'R1', nil, false)
      expect(result[:value]['reader_data']).not_to include('R1')
      expect(result[:value]['reader_data']).to include('existing_data')
      expect(result[:value]['reader_data']).to include(123)
    end

    it 'should flatten reader_data when it becomes nested array' do
      node = {
        value: {
          'reader_data' => [['nested_array']]
        }
      }
      @test_object.safe_send(:handle_send_approval_mail, node, [456], 'R1', nil, false)
      expect(node[:value]['reader_data'].flatten).to eq(['nested_array', 456])
    end
  end

  context 'handle_send_email_to_agent method' do
    it 'should alter email_to value' do
      node = { email_to: [] }
      result = @test_object.safe_send(:handle_send_email_to_agent, node, 789, 'R1')
      expect(result[:email_to]).to include(789)
    end
  end

  context 'handle_wf_osr method' do
    it 'should return node when osr_config or parentID not present' do
      node_without_osr = { name: 'test' }
      result = @test_object.safe_send(:handle_wf_osr, node_without_osr, nil)
      expect(result).to eq(node_without_osr)
      node_without_parent = { osr_config: { 'some_key' => 'value' } }
      result = @test_object.safe_send(:handle_wf_osr, node_without_parent, nil)
      expect(result).to eq(node_without_parent)
    end

    it 'should process osr_config when parentID present' do
      node = {
        osr_config: {
          'parentID' => 'parent_123',
          'node_id' => '60001'
        }
      }
      allow(@test_object).to receive(:functional_node_value).and_return([{ value: 'osr_result' }, false])
      result = @test_object.safe_send(:handle_wf_osr, node, nil)
      expect(result).to eq('osr_result')
    end
  end

  context 'format_cab_value method' do
    it 'should return value as is when not cab data_type' do
      result = @test_object.safe_send(:format_cab_value, true, 'test_value', nil)
      expect(result).to eq('test_value')
      result = @test_object.safe_send(:format_cab_value, true, 'test_value', 'other_type')
      expect(result).to eq('test_value')
    end

    it 'should return cab_agents array when is_change_ms is true' do
      cab_data_type = Itil::BusinessObject::BoConstants::LOOKUP_ID_BY_NAME[:cab]
      group_id = 123
      agent_ids = [1, 2, 3]
      allow(Account.current.agent_groups).to receive_message_chain(:where, :pluck).and_return(agent_ids)
      result = @test_object.safe_send(:format_cab_value, true, group_id, cab_data_type)
      expect(result).to eq(agent_ids)
    end

    it 'should return hash when is_change_ms is false' do
      cab_data_type = Itil::BusinessObject::BoConstants::LOOKUP_ID_BY_NAME[:cab]
      group_id = 123
      agent_ids = [1, 2, 3]
      allow(Account.current.agent_groups).to receive_message_chain(:where, :pluck).and_return(agent_ids)
      result = @test_object.safe_send(:format_cab_value, false, group_id, cab_data_type)
      expect(result).to eq({ group_id => agent_ids })
    end
  end

  context 'cab? method' do
    it 'should return true when data_type is cab lookup' do
      cab_data_type = Itil::BusinessObject::BoConstants::LOOKUP_ID_BY_NAME[:cab]
      result = @test_object.safe_send(:cab?, cab_data_type)
      expect(result).to eq(true)
    end

    it 'should return false when data_type is not cab lookup' do
      result = @test_object.safe_send(:cab?, 'other_type')
      expect(result).to eq(false)

      result = @test_object.safe_send(:cab?, nil)
      expect(result).to eq(false)
    end
  end

  context 'resolve_placeholder method' do
    it 'should handle custom_text field_type with truncation' do
      node = {
        field_type: 'custom_text',
        value: 'This is a very long text that should be truncated according to the field limit for custom text fields'
      }
      allow(@test_object).to receive(:resolved_node_data).and_return(node[:value])
      @test_object.safe_send(:resolve_placeholder, nil, node)
      expect(node[:value].length).to be <= 255
    end

    it 'should handle custom_paragraph field_type with truncation' do
      long_text = 'a' * 70000  # Exceeds 65535 limit
      node = {
        field_type: 'custom_paragraph',
        value: long_text
      }
      allow(@test_object).to receive(:resolved_node_data).and_return(long_text)
      @test_object.safe_send(:resolve_placeholder, nil, node)
      expect(node[:value].length).to be <= 65535
    end

    it 'should handle custom_number field_type conversion' do
      node = {
        field_type: 'custom_number',
        value: '123'
      }
      allow(@test_object).to receive(:resolved_node_data).and_return('123')
      @test_object.safe_send(:resolve_placeholder, nil, node)
      expect(node[:value]).to eq(123)
      expect(node[:value]).to be_a(Integer)
    end

    it 'should handle assets evaluate_type with display_id' do
      node = {
        evaluate_type: 'assets',
        name: 'display_id',
        value: 'asset_placeholder'
      }
      allow(@test_object).to receive(:resolved_node_data).and_return('ASSET123')
      @test_object.safe_send(:resolve_placeholder, nil, node)
      expect(node[:value]).to eq('ASSET123')
    end
  end

  context 'decode_node method error handling for custom fields' do
    before do
      allow(Rails.logger).to receive(:info)
      allow(@test_object).to receive(:handle_email_add_note)
      allow(@test_object).to receive(:custom_eval) { |evaluate_on, _node| evaluate_on }
    end

    it 'triggers raise_user_field_error when requester field access fails' do
      node = {
        parent_value: 'requester',
        value: 'cf_ultimo_dia'
      }

      evaluate_on = double('evaluate_on')
      requester = double('requester')

      allow(evaluate_on).to receive(:requester).and_return(requester)
      allow(requester).to receive(:safe_send).with('cf_ultimo_dia').and_raise(NoMethodError.new("undefined method `cf_ultimo_dia' for an instance of User"))

      expect do
        @test_object.send(:decode_node, node, evaluate_on)
      end.to raise_error(Workflow::Exceptions::Common::InvalidConfiguration) do |error|
        expect(error.message).to include("Custom field 'cf_ultimo_dia' not found")
      end
    end

    it 'triggers raise_user_field_error when requested_for_user field access fails' do
      node = {
        parent_value: 'requested_for',
        value: 'cf_department'
      }

      evaluate_on = double('evaluate_on')
      requested_for_user = double('requested_for_user')

      allow(evaluate_on).to receive(:requested_for_user).and_return(requested_for_user)
      allow(requested_for_user).to receive(:safe_send).with('cf_department').and_raise(NoMethodError.new("undefined method `cf_department' for an instance of User"))

      expect do
        @test_object.send(:decode_node, node, evaluate_on)
      end.to raise_error(Workflow::Exceptions::Common::InvalidConfiguration) do |error|
        expect(error.message).to include("Custom field 'cf_department' not found")
      end
    end

    it 'allows non-custom field errors to bubble up normally for requester' do
      node = {
        parent_value: 'requester',
        value: 'some_regular_method'
      }

      evaluate_on = double('evaluate_on')
      requester = double('requester')

      allow(evaluate_on).to receive(:requester).and_return(requester)
      allow(requester).to receive(:safe_send).with('some_regular_method').and_raise(NoMethodError.new("undefined method `some_regular_method' for an instance of User"))

      expect do
        @test_object.send(:decode_node, node, evaluate_on)
      end.to raise_error(Workflow::Exceptions::Common::UnexpectedError) do |error|
        expect(error.message).to include("Unexpected Error")
        expect(error.message).to include("undefined method `some_regular_method'")
      end
    end

    it 'allows non-custom field errors to bubble up normally for requested_for_user' do
      node = {
        parent_value: 'requested_for',
        value: 'some_regular_method'
      }

      evaluate_on = double('evaluate_on')
      requested_for_user = double('requested_for_user')

      allow(evaluate_on).to receive(:requested_for_user).and_return(requested_for_user)
      allow(requested_for_user).to receive(:safe_send).with('some_regular_method').and_raise(NoMethodError.new("undefined method `some_regular_method' for an instance of User"))

      expect do
        @test_object.send(:decode_node, node, evaluate_on)
      end.to raise_error(Workflow::Exceptions::Common::UnexpectedError) do |error|
        expect(error.message).to include("Unexpected Error")
        expect(error.message).to include("undefined method `some_regular_method'")
      end
    end
  end

  context 'uncovered lines coverage' do
    context 'line 140 - subflow/input/output parent_type conditional' do
      it 'covers line 140 - handles subflow parent_type with Hash value' do
        node = { parent_type: 'subflow', name: 'test_field', parent_value: '1', value: 'test_field' }
        node_value = { 'test_field' => { 'id' => 123, 'bo_display_id' => 456 } }
        column_type = 'text'

        allow(@test_object).to receive(:retrieve_node_context).and_return({ '1' => node_value })
        allow(@test_object).to receive(:handle_subflow_nested_field).and_return([node, false])
        allow(@test_object).to receive(:handle_nested_field).and_return([node, false])

        result = @test_object.send(:functional_node_value, node, nil, column_type)

        expect(result[0][:value]).to eq(123) # Should use 'id' value
      end

      it 'covers line 140 - handles input parent_type with Hash value using bo_display_id' do
        node = { parent_type: 'input', name: 'test_field', parent_value: '1', value: 'test_field' }
        node_value = { 'test_field' => { 'bo_display_id' => 456 } } # No 'id' key
        column_type = 'text'

        allow(@test_object).to receive(:retrieve_node_context).and_return({ '1' => node_value })
        allow(@test_object).to receive(:handle_subflow_nested_field).and_return([node, false])
        allow(@test_object).to receive(:handle_nested_field).and_return([node, false])

        result = @test_object.send(:functional_node_value, node, nil, column_type)

        expect(result[0][:value]).to eq(456) # Should use 'bo_display_id' value
      end

      it 'covers line 140 - handles output parent_type with non-Hash value' do
        node = { parent_type: 'output', name: 'test_field', parent_value: '1', value: 'test_field' }
        node_value = { 'test_field' => 'simple_value' }
        column_type = 'text'

        allow(@test_object).to receive(:retrieve_node_context).and_return({ '1' => node_value })
        allow(@test_object).to receive(:handle_subflow_nested_field).and_return([node, false])
        allow(@test_object).to receive(:handle_nested_field).and_return([node, false])

        result = @test_object.send(:functional_node_value, node, nil, column_type)

        expect(result[0][:value]).to eq('simple_value') # Should use the value as-is
      end
    end

    context 'line 183 - nested_rules each loop' do
      it 'covers line 183 - processes nested_rules when present' do
        node = {
          name: 'test_field',
          nested_rules: [
            { name: 'rule1', value: nil },
            { name: 'rule2', value: nil }
          ]
        }
        node_value = { 'test_field' => { 'rule1' => 'value1', 'rule2' => 'value2' } }
        # keys = ['test_field'] # Not used in this test

        allow(@test_object).to receive(:retrieve_node_context).and_return({ '1' => node_value })

        result = @test_object.send(:handle_subflow_nested_field, node, node_value, 'test_field')

        expect(result[0][:nested_rules][0][:value]).to eq('value1')
        expect(result[0][:nested_rules][1][:value]).to eq('value2')
      end

      it 'covers line 183 - handles nested_rules when node_value is not present' do
        node = {
          name: 'test_field',
          nested_rules: [
            { name: 'rule1', value: nil }
          ]
        }
        node_value = { 'test_field' => nil }
        # keys = ['test_field'] # Not used in this test

        allow(@test_object).to receive(:retrieve_node_context).and_return({ '1' => node_value })

        result = @test_object.send(:handle_subflow_nested_field, node, node_value, 'test_field')

        expect(result[0][:nested_rules][0][:value]).to be_nil
      end

      it 'covers line 183 - handles nested_rules when key is not present' do
        node = {
          name: 'test_field',
          nested_rules: [
            { name: 'rule1', value: nil }
          ]
        }
        node_value = { 'test_field' => { 'other_key' => 'value' } }
        # keys = ['test_field'] # Not used in this test

        allow(@test_object).to receive(:retrieve_node_context).and_return({ '1' => node_value })

        result = @test_object.send(:handle_subflow_nested_field, node, node_value, 'test_field')

        expect(result[0][:nested_rules][0][:value]).to be_nil
      end
    end
  end
end
