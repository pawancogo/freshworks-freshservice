# frozen_string_literal: true

require 'spec_helper'

describe WorkflowNodes::Action::SendApprovalMail::TicketSendApproval, type: :unit do
  include Catalog::ItemHelper
  include Ticket::TicketFieldsTestHelper
  include Itil::ItilModuleHelper
  include WorkflowsHelper

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:can_populate_configuration?).and_return(true)
    allow(InstanceManagement::InstanceModulesConfiguration).to receive(:fetch_configuration).with(:instance_configurations, :CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:CONFIGURATIONS))
  end

  it 'should resolve params with all types for fields in it - Ticket' do
    service_request, params = get_params_with_only_v2
    allow_any_instance_of(Helpdesk::Ticket).to receive(:field_value).and_return(@agent.id)
    ticket_object = WorkflowNodes::Action::SendApprovalMail::TicketSendApproval.new(params.deep_symbolize_keys!, service_request)
    res = ticket_object.collect_approver_data
    expect([-10, -3, 0, @agent.id, 57, 84, 500, 777, 123].sort).to be_eql(res.sort)
  end

  it 'should resolve params with all types for fields in it - TicketTask' do
    service_request, params = get_params_with_only_v2
    allow_any_instance_of(Helpdesk::Ticket).to receive(:field_value).and_return(@agent.id)
    task = create_task({
                         title: Faker::Lorem.sentence,
                         description: Faker::Lorem.paragraph,
                         taskable_type: 'Helpdesk::Ticket',
                         taskable_id: service_request.id
                       })
    ticket_object = WorkflowNodes::Action::SendApprovalMail::TicketSendApproval.new(params.deep_symbolize_keys!, task)
    res = ticket_object.collect_approver_data
    expect([-10, -3, 0, @agent.id, 57, 84, 500, 777, 123].sort).to be_eql(res.sort)
  end

  it 'should resolve params from service' do
    service_request, params = get_params_with_only_v2
    allow_any_instance_of(Helpdesk::Ticket).to receive(:field_value).and_return(@agent.id)
    va_action = RuleEngine::Action.new(params)
    obj = Approval::Workflow::ServiceWorkflowApprovalCreationHandler.new(act_on: service_request, va_action: va_action, act_hash: params)
    expect(obj.send_approval_mail).to be_nil
    service_request.ticket_type = "Incident"
    service_request.save!(validate: false)
    obj = Approval::Workflow::ServiceWorkflowApprovalCreationHandler.new(act_on: service_request.reload, va_action: va_action, act_hash: params)
    expect(obj.send_approval_mail).to be_nil
  end

  it 'should resolve SR field value to nil when invalid requested item value in meta' do
    service_request = create_service_request
    params = ticket_params
    params[:meta][:sr_lookup_fields][500.to_s.to_sym] = {}
    params[:meta][:sr_lookup_fields][500.to_s.to_sym]['sr_lookup_field_name'] = { name: 'test', value: 'sr_lookup_field_name' }
    params[:value] << { type: 'sr_lookup_fields', value: "500.sr_lookup_field_name"}
    expect(params.dig(:meta, :sr_lookup_fields, :'500', 'sr_lookup_field_name', :value)).to be_eql('sr_lookup_field_name')
    WorkflowNodes::Action::SendApprovalMail::TicketSendApproval.new(params.deep_symbolize_keys!, service_request)
    expect(params.dig(:meta, :sr_lookup_fields, :'500', :sr_lookup_field_name, :value)).to be_nil
  end

  it 'should validate exceptions for invalid data in values' do
    params = ticket_params
    service_request = create_service_request
    obj = WorkflowNodes::Action::SendApprovalMail::TicketSendApproval.new(params.deep_symbolize_keys!, service_request)
    obj.fetch_values(:invalid_key, 'test')
    params[:value] << { type: 'invalid_key', value: 'test' }
    begin
      WorkflowNodes::Action::SendApprovalMail::TicketSendApproval.new(params.deep_symbolize_keys!, service_request)
    rescue => e
      expect(e.message).to be_eql('Unknown type: invalid_key')
    end
  end

  it 'should resolve reader data and replace is proper heirarchy' do
    params = ticket_params
    params[:meta][:readers][:R1][:approver][:value] = 'approver'
    service_request = create_service_request
    obj = Object.new.extend(Workflow::FunctionalNodesUtil)
    resolved_reader = { id: 'R1', node_id: 60_001, value: 789, name: 'R1.Approver', parent: 'reader' }
    allow(obj).to receive(:functional_node_value).and_return(resolved_reader)
    expect(params.dig(:meta, :readers, :R1, :approver, :value)).to be_eql('approver')
    obj.send(:handle_email_add_note, params, service_request)
    expect(params.dig(:meta, :readers, :R1, :approver, :value)).to be_eql(789)
  end

  context 'InstanceManagement Cases' do
    before_all do
      @params = get_new_format_with_v1
    end

    it 'should export and import data with v1 and v2 formats' do
      params = get_new_format_with_v1
      obj = TicketEventWorkflowTransformer.new
      transformed_params = obj.transform_send_approval_mail(params.deep_dup)

      # assert value
      transformed_params[:value].each do |value|
        case value[:type]
        when 'sr_lookup_fields'
          expect(value[:item_api_name]).to be_eql(@service_item.entity_api_name)
          expect(value[:field_api_name]).to be_eql(@sr_lookup_field.entity_api_name)
        when 'lookup_data'
          expect(value[:value]).to be_eql(@field.entity_api_name)
        when 'readers'
          expect(value[:value]).to be_eql('R1.approver')
        end
      end

      # assert V2 meta
      expect(params[:meta][:readers]).to be_eql(transformed_params[:meta][:readers])
      expect(params[:meta][:lookup_data]).to be_eql({ "#{@field.name}": { name: @field.label, value: @field.name } })
      expect(transformed_params[:meta][:lookup_data]).to be_eql({ "#{@field.api_name}": { name: @field.label, value: @field.api_name } }.stringify_keys)
      expect(params[:meta][:sr_lookup_fields]).to be_eql({ "#{@service_item.id}": { "#{@sr_lookup_field.name}": { name: 'test', value: @sr_lookup_field.name } } })
      expect(transformed_params[:meta][:sr_lookup_fields].deep_stringify_keys).to be_eql({ "#{@service_item.entity_api_name}": { "#{@sr_lookup_field.entity_api_name}": { name: 'test', value: @sr_lookup_field.entity_api_name } } }.deep_stringify_keys)

      # assert V1 meta
      expect(params['V1'][:readers]).to be_eql(transformed_params['V1'][:readers])
      expect(params['V1'][:lookup_data].first).to be_eql(@field.name)
      expect(transformed_params['V1'][:lookup_data].first).to be_eql(@field.api_name)
      expect(params['V1'][:sr_lookup_fields]).to be_eql({ "#{@service_item.id}": [{ name: 'test', value: @sr_lookup_field.name }] })
      expect(transformed_params['V1'][:sr_lookup_fields].deep_stringify_keys).to be_eql({ "#{@service_item.entity_api_name}": [{ name: 'test', value: @sr_lookup_field.entity_api_name }] }.deep_stringify_keys)

      resolve_obj = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
      resolve_obj.source_account_id = Account.current.id
      resolved_params = resolve_obj.resolve_send_approval_mail(transformed_params)

      expect(params[:value]).to be_eql(resolved_params[:value])
      expect(params[:meta]).to be_eql(resolved_params[:meta])
      expect(params['V1'][:value].map(&:to_s)).to be_eql(resolved_params['V1'][:value])
      expect(params['V1'][:readers].map(&:stringify_keys)).to be_eql(resolved_params['V1'][:readers])
      expect(params['V1'][:lookup_data]).to be_eql(resolved_params['V1'][:lookup_data])
      expect(params['V1'][:sr_lookup_fields]).to be_eql(resolved_params['V1'][:sr_lookup_fields].deep_symbolize_keys)
    end

    it 'should resolve v1 data without readers' do
      # Create params with only V1 data and no readers
      params = get_new_format_with_v1
      params['V1'].delete(:readers)

      # Transform the data
      obj = TicketEventWorkflowTransformer.new
      transformed_params = obj.transform_send_approval_mail(params.deep_dup)

      # Verify transformation
      expect(transformed_params['V1'][:lookup_data].first).to be_eql(@field.api_name)
      expect(transformed_params['V1'][:sr_lookup_fields].deep_stringify_keys).to be_eql({ "#{@service_item.entity_api_name}": [{ name: 'test', value: @sr_lookup_field.entity_api_name }] }.deep_stringify_keys)
      expect(transformed_params['V1'][:readers]).to be_nil

      # Resolve the transformed data
      resolve_obj = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
      resolve_obj.source_account_id = Account.current.id
      resolved_params = resolve_obj.resolve_send_approval_mail(transformed_params)

      # Verify resolution
      expect(params['V1'][:value].map(&:to_s)).to be_eql(resolved_params['V1'][:value])
      expect(params['V1'][:lookup_data]).to be_eql(resolved_params['V1'][:lookup_data])
      expect(params['V1'][:sr_lookup_fields]).to be_eql(resolved_params['V1'][:sr_lookup_fields].deep_symbolize_keys)
      expect(resolved_params['V1'][:readers]).to be_nil
    end

    it 'should tranform and resolve deleted SR items in meta' do
      params = @params.deep_dup

      # deleted SR items (id must not exist in catalog_items)
      transform_obj = TicketEventWorkflowTransformer.new
      item_id = @service_item.id + 1_000_000
      keys_to_delete = []
      item_api_name,  field_api_name, meta = transform_obj.send(:transform_sr_lookup_fields, item_id, @sr_lookup_field.name, params[:meta], keys_to_delete)
      expect(item_api_name).to be_eql(item_id)
      expect(field_api_name).to be_eql(@sr_lookup_field.name)
      expect(meta).to be_eql(params[:meta])

      resolve_obj = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
      resolve_obj.source_account_id = Account.current.id
      resolved_item_id, resolved_field_api_name, resolved_meta = resolve_obj.send(:resolve_sr_lookup_fields, item_api_name, field_api_name, meta, keys_to_delete)
      expect(resolved_item_id).to be_eql(item_id)
      expect(resolved_field_api_name).to be_eql(@sr_lookup_field.name)
      expect(resolved_meta).to be_eql(params[:meta])
    end

    it 'should tranform and resolve deleted SR items field in meta' do
      params = @params.deep_dup

      # deleted SR items
      transform_obj = TicketEventWorkflowTransformer.new
      keys_to_delete = []
      field_name = (@sr_lookup_field.name + '_deleted').to_sym
      params[:meta][:sr_lookup_fields][@service_item.id.to_s.to_sym][field_name] = params[:meta][:sr_lookup_fields][@service_item.id.to_s.to_sym][@sr_lookup_field.name.to_sym]
      params[:meta][:sr_lookup_fields][@service_item.id.to_s.to_sym].delete(@sr_lookup_field.name.to_sym)
      item_api_name, field_api_name, meta = transform_obj.send(:transform_sr_lookup_fields, @service_item.id.to_s.to_sym, field_name, params[:meta], keys_to_delete)
      expect(item_api_name).to be_eql(@service_item.entity_api_name)
      expect(meta[:sr_lookup_fields].keys.last).to be_eql(@service_item.entity_api_name)
      expect(field_api_name).to be_eql(field_name)
      expect(meta[:sr_lookup_fields][@service_item.entity_api_name].keys.first).to be_eql(field_api_name)

      resolve_obj = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
      resolve_obj.source_account_id = Account.current.id
      resolved_item_id, resolved_field_api_name, resolved_meta = resolve_obj.send(:resolve_sr_lookup_fields, item_api_name.to_s, field_api_name.to_s, meta.deep_symbolize_keys, keys_to_delete)
      expect(resolved_item_id).to be_eql(@service_item.id)
      expect(resolved_field_api_name.to_sym).to be_eql(field_name)
      expect(resolved_meta[:sr_lookup_fields].keys.first.to_s.to_i).to be_eql(@service_item.id)
    end

    it 'should tranform and resolve with only V2 data' do
      params = get_new_format_with_v1

      params.delete('V1')
      obj = TicketEventWorkflowTransformer.new
      transformed_params = obj.transform_send_approval_mail(params.deep_dup)

      transformed_params[:value].each do |value|
        case value[:type]
        when 'sr_lookup_fields'
          expect(value[:item_api_name]).to be_eql(@service_item.entity_api_name)
          expect(value[:field_api_name]).to be_eql(@sr_lookup_field.entity_api_name)
        when 'lookup_data'
          expect(value[:value]).to be_eql(@field.entity_api_name)
        when 'readers'
          expect(value[:value]).to be_eql('R1.approver')
        end
      end

      expect(params[:meta][:readers]).to be_eql(transformed_params[:meta][:readers])
      expect(params[:meta][:lookup_data]).to be_eql({ "#{@field.name}": { name: @field.label, value: @field.name } })
      expect(transformed_params[:meta][:lookup_data]).to be_eql({ "#{@field.api_name}": { name: @field.label, value: @field.api_name } }.stringify_keys)
      expect(params[:meta][:sr_lookup_fields]).to be_eql({ "#{@service_item.id}": { "#{@sr_lookup_field.name}": { name: 'test', value: @sr_lookup_field.name } } })
      expect(transformed_params[:meta][:sr_lookup_fields].deep_stringify_keys).to be_eql({ "#{@service_item.entity_api_name}": { "#{@sr_lookup_field.entity_api_name}": { name: 'test', value: @sr_lookup_field.entity_api_name } } }.deep_stringify_keys)

      resolve_obj = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
      resolve_obj.source_account_id = Account.current.id
      resolved_params = resolve_obj.resolve_send_approval_mail(transformed_params)

      expect(params[:value]).to be_eql(resolved_params[:value])
      expect(params[:meta]).to be_eql(resolved_params[:meta])
    end

    it 'should export and import data with only V1 data' do
      params = @params.deep_dup
      params = params['V1']
      obj = TicketEventWorkflowTransformer.new
      transformed_params = obj.transform_send_approval_mail(params.deep_dup)
      obj.transform_lookup_data(transformed_params)
      obj.transform_sr_fields(transformed_params)

      # assert V1 meta
      expect(params[:readers]).to be_eql(transformed_params[:readers])
      expect(params[:lookup_data].first).to be_eql(@field.name)
      expect(transformed_params[:lookup_data].first).to be_eql(@field.api_name)
      expect(params[:sr_lookup_fields]).to be_eql({ "#{@service_item.id}": [{ name: 'test', value: @sr_lookup_field.name }] })
      expect(transformed_params[:sr_lookup_fields].deep_stringify_keys).to be_eql({ "#{@service_item.entity_api_name}": [{ name: 'test', value: @sr_lookup_field.entity_api_name }] }.deep_stringify_keys)

      resolve_obj = InstanceManagement::Modules::TicketEventWorkflowConfiguration.new
      resolve_obj.source_account_id = Account.current.id
      resolved_params = resolve_obj.resolve_send_approval_mail(transformed_params)
      resolve_obj.resolve_lookup_data(resolved_params)
      resolve_obj.resolve_sr_fields(resolved_params)
      resolve_obj.resolve_node_value(resolved_params, :action)

      expect(params[:value].map(&:to_s)).to be_eql(resolved_params[:value])
      expect(params[:readers]).to be_eql(resolved_params[:readers])
      expect(params[:lookup_data]).to be_eql(resolved_params[:lookup_data])
      expect(params[:sr_lookup_fields]).to be_eql(resolved_params[:sr_lookup_fields].deep_symbolize_keys)

      resolved_params[:value] = nil
      resolve_obj.send(:resolve_approval_with_sr_fields, resolved_params)
      expect(resolved_params[:value]).to be_nil # handle nil values
    end
  end

  context 'Monitoring cases' do
    before_all do
      @workflow = create_workflow({ account_id: @account.id, module_id: 1,
                                    additional_config: { 1 => { c: '1', r: '1' }, 70_001 => { c: '2', r: '1' } } })
      @workflow.reload
      @first_event = create_event(
        { wf_node: 1, label: 'Priority is changed from any to any ',
          flow: { 1 => 20_001, 20_001 => { 1 => 40_003, 0 => 40_002 } }, data: { performer: { 'type' => '3' }, events: [{ name: 'ticket_action', value: 'create' }] } }, @workflow.id
      )
      @params = get_new_format_with_v1
    end

    it 'should run validate shadow execution when both formats are present' do
      allow(Rails.logger).to receive(:info)
      params = @params.deep_dup
      web_args = { label: Faker::Name.name, wf_node: 40_001, data: { target: 'ticket', actions: [params] },
                   additional_config: '--' }
      @node = create_node(web_args, @first_event.id)
      va_actions = @node.actions.first
      act_hash = va_actions.act_hash
      obj = ::Approval::Workflow::ServiceWorkflowApprovalCreationHandler.new(act_on: @sr, va_action: va_actions,
                                                                             act_hash: act_hash)
      obj.determine_approvers
      expect(Rails.logger).to have_received(:info).with('[SHADOW_EXECUTION]').at_least(:once)
      expect(Rails.logger).to have_received(:info).with('[RESOLVING_APPROVALS_USING_V1]').at_least(:once)
      expect(Rails.logger).to have_received(:info).with('[RESOLVING_APPROVALS_USING_V2]').at_least(:once)
    end

    it 'should log approval data mismatch when feature flag is enabled' do
      allow(Rails.logger).to receive(:info)
      allow_any_instance_of(Account).to receive(:er_wf_approval_group_ui_migration?).and_return(true)
      params = @params.deep_dup
      params = params['V1']
      web_args = { label: Faker::Name.name, wf_node: 40_001, data: { target: 'ticket', actions: [params] },
                   additional_config: '--' }
      @node = create_node(web_args, @first_event.id)
      va_actions = @node.actions.first
      act_hash = va_actions.act_hash
      obj = ::Approval::Workflow::ServiceWorkflowApprovalCreationHandler.new(act_on: @sr, va_action: va_actions,
                                                                             act_hash: act_hash)
      obj.determine_approvers

      expected_message = "[APPROVAL_DATA_MISMATCH] Account ID: #{Account.current.id} -- Node ID: #{va_actions.external_attr[:action_node]&.id}"
      expect(Rails.logger).to have_received(:info).with(expected_message).at_least(:once)
    end

    it 'should log approval data mismatch when feature flag is enabled and external_attr is not present' do
      allow(Rails.logger).to receive(:info)
      allow_any_instance_of(Account).to receive(:er_wf_approval_group_ui_migration?).and_return(true)
      params = @params.deep_dup
      params = params['V1']
      web_args = { label: Faker::Name.name, wf_node: 40_001, data: { target: 'ticket', actions: [params] },
                   additional_config: '--' }
      @node = create_node(web_args, @first_event.id)
      va_actions = @node.actions.first
      act_hash = va_actions.act_hash
      va_actions.external_attr[:action_node] = nil
      obj = ::Approval::Workflow::ServiceWorkflowApprovalCreationHandler.new(act_on: @sr, va_action: va_actions,
                                                                             act_hash: act_hash)
      obj.determine_approvers

      expected_message = "[APPROVAL_DATA_MISMATCH] Account ID: #{Account.current.id} -- Node ID: #{va_actions.external_attr[:action_node]&.id}"
      expect(Rails.logger).to have_received(:info).with(expected_message).at_least(:once)
    end

    it 'should not log approval data mismatch when feature flag is disabled' do
      allow(Rails.logger).to receive(:info)
      allow_any_instance_of(Account).to receive(:er_wf_approval_group_ui_migration?).and_return(false)
      params = @params.deep_dup
      params = params['V1']
      web_args = { label: Faker::Name.name, wf_node: 40_001, data: { target: 'ticket', actions: [params] },
                   additional_config: '--' }
      @node = create_node(web_args, @first_event.id)
      va_actions = @node.actions.first
      act_hash = va_actions.act_hash
      obj = ::Approval::Workflow::ServiceWorkflowApprovalCreationHandler.new(act_on: @sr, va_action: va_actions,
                                                                             act_hash: act_hash)
      obj.determine_approvers

      expected_message = "[APPROVAL_DATA_MISMATCH] Account ID: #{Account.current.id} -- Node ID: #{va_actions.external_attr[:action_node]&.id}"
      expect(Rails.logger).not_to have_received(:info).with(expected_message)
    end

    it 'should execute in V2 only even though V1 + V2 present - Execute_on_v2 flag enabled' do
      allow(Rails.logger).to receive(:info)
      Account.current.enable_er_wf_approval_v2_exec!
      params = @params.deep_dup
      web_args = { label: Faker::Name.name, wf_node: 40_001, data: { target: 'ticket', actions: [params] },
                   additional_config: '--' }
      @node = create_node(web_args, @first_event.id)
      va_actions = @node.actions.first
      act_hash = va_actions.act_hash
      obj = ::Approval::Workflow::ServiceWorkflowApprovalCreationHandler.new(act_on: @sr, va_action: va_actions,
                                                                             act_hash: act_hash)
      obj.determine_approvers
      expect(Rails.logger).not_to have_received(:info).with('[SHADOW_EXECUTION]')
      expect(Rails.logger).not_to have_received(:info).with('[RESOLVING_APPROVALS_USING_V1]')
      expect(Rails.logger).to have_received(:info).with('[RESOLVING_APPROVALS_USING_V2]').at_least(:once)
    ensure
      Account.current.clear_er_wf_approval_v2_exec!
    end

    it 'should ignore non tranformable data in the value array' do
      params = @params.deep_dup
      web_args = { label: Faker::Name.name, wf_node: 40_001, data: { target: 'ticket', actions: [params] },
                   additional_config: '--' }
      @node = create_node(web_args, @first_event.id)
      va_actions = @node.actions.first
      act_hash = va_actions.act_hash
      obj = ::Approval::Workflow::ServiceWorkflowApprovalCreationHandler.new(act_on: @sr, va_action: va_actions,
                                                                             act_hash: act_hash)
      approvers, _nil, _value = obj.filter_approvers(@sr, [0, 'test', 1])
      expect(approvers).to be_eql([0, 1])
    end

    it 'should execute in V1 if Execute_on_v2 flag enabled and v2 data not present' do
      allow(Rails.logger).to receive(:info)
      Account.current.enable_er_wf_approval_v2_exec!
      params = @params.deep_dup
      params = params['V1']
      web_args = { label: Faker::Name.name, wf_node: 40_001, data: { target: 'ticket', actions: [params] },
                   additional_config: '--' }
      @node = create_node(web_args, @first_event.id)
      va_actions = @node.actions.first
      act_hash = va_actions.act_hash
      obj = ::Approval::Workflow::ServiceWorkflowApprovalCreationHandler.new(act_on: @sr, va_action: va_actions,
                                                                             act_hash: act_hash)
      obj.determine_approvers
      expect(Rails.logger).not_to have_received(:info).with('[SHADOW_EXECUTION]')
      expect(Rails.logger).not_to have_received(:info).with('[RESOLVING_APPROVALS_USING_V2]')
      expect(Rails.logger).to have_received(:info).with('[RESOLVING_APPROVALS_USING_V1]').at_least(:once)
    ensure
      Account.current.clear_er_wf_approval_v2_exec!
    end

    it 'should not trigger alerts for valid V1 and V2' do
      allow(Rails.logger).to receive(:info)
      params = @params.deep_dup
      web_args = { label: Faker::Name.name, wf_node: 40_001, data: { target: 'ticket', actions: [params] },
                   additional_config: '--' }
      @node = create_node(web_args, @first_event.id)
      va_actions = @node.actions.first
      act_hash = va_actions.act_hash
      obj = ::Approval::Workflow::ServiceWorkflowApprovalCreationHandler.new(act_on: @sr, va_action: va_actions,
                                                                             act_hash: act_hash)
      allow(obj).to receive(:execute_with_v1).and_return([1])
      allow(obj).to receive(:execute_with_v2).and_return([1])
      obj.determine_approvers
      expect(Rails.logger).to have_received(:info).with('[SHADOW_EXECUTION]')
      expect(Rails.logger).not_to have_received(:info).with('INSIDE_TRIGGER_ALERTS')
    end

    it 'should raise exception when V1 and V2 are not same' do
      allow(Rails.logger).to receive(:info)
      params = @params.deep_dup
      web_args = { label: Faker::Name.name, wf_node: 40_001, data: { target: 'ticket', actions: [params] },
                   additional_config: '--' }
      @node = create_node(web_args, @first_event.id)
      va_actions = @node.actions.first
      act_hash = va_actions.act_hash
      Object.new.extend(Workflow::FunctionalNodesUtil).send(:handle_send_approval_mail_v2, params, @sr)
      obj = ::Approval::Workflow::ServiceWorkflowApprovalCreationHandler.new(act_on: @sr, va_action: va_actions,
                                                                             act_hash: act_hash)
      allow(obj).to receive(:execute_with_v1).and_return([1])
      allow(obj).to receive(:execute_with_v2).and_return([1, 2])
      obj.determine_approvers
      expect(Rails.logger).to have_received(:info).with(a_string_matching(/INSIDE_TRIGGER_ALERTS-1/)).once
      obj = ::Approval::Workflow::ServiceWorkflowApprovalCreationHandler.new(act_on: @sr, va_action: va_actions,
                                                                             act_hash: act_hash)
      allow(obj).to receive(:execute_with_v1).and_return([1])
      allow(obj).to receive(:execute_with_v2).and_return([1, 2])
      obj.va_action.external_attr[:action_node] = nil
      obj.determine_approvers
      expect(Rails.logger).to have_received(:info).with(a_string_matching(/INSIDE_TRIGGER_ALERTS-1/)).twice
    end

    it 'should run execution with only V2' do
      allow(Rails.logger).to receive(:info)
      params = @params.deep_dup
      params.delete('V1')
      web_args = { label: Faker::Name.name, wf_node: 40_001, data: { target: 'ticket', actions: [params] },
                   additional_config: '--' }
      @node = create_node(web_args, @first_event.id)
      va_actions = @node.actions.first
      act_hash = va_actions.act_hash
      obj = ::Approval::Workflow::ServiceWorkflowApprovalCreationHandler.new(act_on: @sr, va_action: va_actions,
                                                                             act_hash: act_hash)
      obj.determine_approvers
      expect(Rails.logger).not_to have_received(:info).with('[SHADOW_EXECUTION]')
      expect(Rails.logger).not_to have_received(:info).with('[RESOLVING_APPROVALS_USING_V1]')
      expect(Rails.logger).to have_received(:info).with('[RESOLVING_APPROVALS_USING_V2]').at_least(:once)
    end

    it 'should run execution with only V1' do
      allow(Rails.logger).to receive(:info)
      params = @params.deep_dup
      params = params['V1']
      web_args = { label: Faker::Name.name, wf_node: 40_001, data: { target: 'ticket', actions: [params] },
                   additional_config: '--' }
      @node = create_node(web_args, @first_event.id)
      va_actions = @node.actions.first
      act_hash = va_actions.act_hash
      obj = ::Approval::Workflow::ServiceWorkflowApprovalCreationHandler.new(act_on: @sr, va_action: va_actions,
                                                                             act_hash: act_hash)
      obj.determine_approvers
      expect(Rails.logger).not_to have_received(:info).with('[SHADOW_EXECUTION]')
      expect(Rails.logger).not_to have_received(:info).with('[RESOLVING_APPROVALS_USING_V2]')
      expect(Rails.logger).to have_received(:info).with('[RESOLVING_APPROVALS_USING_V1]').at_least(:once)
    end
  end

  def get_new_format_with_v1
    @sr, params = get_params_with_only_v2
    params['V1'] = get_v1(params)
    params
  end

  def get_v1(params)
    v1_hash = params.deep_dup
    v1_hash[:value] = v1_hash[:value].reject { |val| val[:type].eql?('lookup_data') }.map! do |val|
      case val[:type]
      when 'readers'
        val[:value].split('.', 2)[1]
      when 'sr_lookup_fields'
        val[:value].split('.', 2)[1]
      else
        val[:value]
      end
    end

    v1_hash[:meta].each_key do |key|
      case key
      when :readers
        v1_hash[:meta][:readers].each do |_reader_id, field_meta|
          field_meta.each do |_field, meta|
            v1_hash[:readers] ||= []
            v1_hash[:readers] << meta
          end
        end
      when :lookup_data
        v1_hash[:lookup_data] = v1_hash[:meta][:lookup_data].keys.map(&:to_s)
      when :sr_lookup_fields
        v1_hash[:meta][:sr_lookup_fields].each do |item, field_meta|
          v1_hash[:sr_lookup_fields] ||= {}
          v1_hash[:sr_lookup_fields][item] ||= []
          field_meta.each do |_field, meta|
            v1_hash[:sr_lookup_fields][item] << meta
          end
        end
      end
    end
    v1_hash.delete(:meta)
    v1_hash
  end

  def get_params_with_only_v2
    # create service item
    Account.current.ticket_fields.custom_fields.destroy_all
    Workspace.primary_workspace.make_current
    category = create_service_category(nil, workspace_id: 2)
    @service_item = create_service_item_with_agent_lookup_fields(category.id, {workspace_id: 2 })
    @service_item.safe_send(:populate_configuration)

    # create SR with item
    service_request = create_service_request
    @req_item = create_catalog_requested_item(service_request.id, @service_item.id, 1)

    field_name = @service_item.fields.first.name
    @req_item.requested_item_value_attributes = {"#{field_name}": 500 }.stringify_keys
    @req_item.save

    # ticket custom fields
    @field = create_lookup_field(Workspace.current.display_id, 3)
    @field.safe_send(:populate_configuration)
    Flexifield.all.map { |field| field.send(:workspace).clear_cached_fields(%w(@memoized_all_ticket_fields_by_name)) }
    Flexifield.all.map { |field| field.send(:workspace).clear_all_ticket_fields_from_cache }
    custom_field_hash = service_request.custom_field
    custom_field_hash[@field.name] = @agent.id
    service_request.update(custom_field: custom_field_hash)

    params = ticket_params
    @sr_lookup_field = @service_item.fields.first
    @sr_lookup_field.safe_send(:populate_configuration)
    params[:meta][:sr_lookup_fields][@service_item.id.to_s.to_sym] = {}
    params[:meta][:sr_lookup_fields][@service_item.id.to_s.to_sym][@sr_lookup_field.name.to_sym] = { name: 'test', value: @sr_lookup_field.name }
    params[:value] << { type: 'sr_lookup_fields', value: "#{@service_item.id}.#{@sr_lookup_field.name}"}
    params[:meta][:lookup_data][@field.name.to_sym] = {}
    params[:meta][:lookup_data][@field.name.to_sym] = { name: @field.label, value: @field.name }
    params[:value] << { type: 'lookup_data', value: @field.name }
    [service_request, params]
  end

  def ticket_params
    {
      name: 'send_approval_mail',
      approval_type: '2',
      group_name: 'Group 1',
      value:[
        { type: 'const_users', value: 0 },
        { type: 'const_users', value: -3 },
        { type: 'user_data', value: 84 },
        { type: 'user_data', value: 57 },
        { type: 'const_users', value: -10 },
        { type: 'readers', value: 'R1.approver' },
        { type: 'loop_data', value: 'L1.id' }
      ],
      meta:{
        readers:{
          R1:{
            approver:{
              id: 'R1',
              node_id: 60001,
              value: 777,
              name: 'R1.Approver',
              parent: 'reader'
            }
          }
        },
        loop_data:{
          L1: {
            id: {
              id: 'L1',
              node_id: 85001,
              value: 123,
              name: 'L1. Multi Agent Lkp',
              parent: 'loop_data'
            }
          }
        },
        lookup_data:{
        },
        sr_lookup_fields:{
        }
      }
    }
  end
end
