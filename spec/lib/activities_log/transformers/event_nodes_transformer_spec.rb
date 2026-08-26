# frozen_string_literal: true
require 'spec_helper'

describe ActivitiesLog::Transformers::Modules::EventNodesTransformer do
  setup :activate_authlogic
  include ActivitiesLog::Transformers::Modules::EventNodesTransformer
  include ActivitiesLog::Transformers::Modules::WorkflowNodesTransformer

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  context 'event' do
    it 'should transform event create for change fields' do
      changes = {'actor':{'id':78275, 'name':'TestAgent', 'type':0}, 'timestamp':1628779643703, 'object':{'type':'workflow', 'module_type':'change', 'id':48145, 'module_id':3}, 'account_id':'603341', 'content':{'system_changes':[], 'changes':{'name':[nil, 'Status is changed from planning to pending release '], '1_status':{'from_id':[nil, '2'], 'to_id':[nil, '4'], 'from_name':[nil, 'Planning'], 'to_name':[nil, 'Pending Release']}}, 'properties':{'node_name':'Status is changed from planning to pending release ', 'wf_node':1, 'module_type':'change', 'workflow_id':48145, 'wf_node_id':59246, 'module_id':3}, 'actor_name':'TestAgent', 'type':'workflow_event'}, 'action':'workflow_event_create'}
      result = workflow_event_create(changes)
      # rubocop:disable Style/StringLiterals
      compare = {content: 'added event <b>Status is changed from planning to pending release</b>', sub_contents:["Added \"Status is changed from\" : \"Planning to Pending Release\"", "Added label \"Status is changed from planning to pending release\""]}
      # rubocop:enable Style/StringLiterals
      expect(result).to eq(compare)
    end

    it 'should transform event create' do
      changes = {'actor':{'id':78275, 'name':'TESTAgent', 'type':0}, 'timestamp':1628699310935, 'object':{'type':'workflow', 'module_type':'ticket', 'id':48143, 'module_id':1}, 'account_id':'603341', 'content':{'system_changes':[], 'changes':{'name':[nil, 'Set priority is changed from low to medium '], 'performer':{'type_id':[nil, '3']}, '1_priority':{'from_id':[nil, '1'], 'to_id':[nil, '2']}}, 'properties':{'node_name':'set priority is changed from low to medium ', 'wf_node':1, 'module_type':'ticket', 'workflow_id':48143, 'wf_node_id':59244, 'module_id':1}, 'actor_name':'TESTAgent1', 'type':'workflow_event'}, 'action':'workflow_event_create'}
      result = workflow_event_create(changes)
      # rubocop:disable Style/StringLiterals
      compare = {content: 'added event <b>set priority is changed from low to medium</b>', sub_contents:["Added \"Priority is changed from\" : \"Low to Medium\"", "Set \"These events can be performed by\" \"Anyone\"", "Added label \"Set priority is changed from low to medium\""]}
      expect(result).to eql(compare)
    end

    it 'transforms event create when a system event (e.g. SLA violated) is added to a ticket workflow' do
      # Real case: workflow event create with a SYSTEM_EVENTS key (sla_violated) so that
      # get_event_labels uses I18n.t("observer_events.#{module_type}_events.#{key}")
      changes = {
        'name': [nil, 'Resolution SLA is violated'],
        '1_sla_violated': { 'operation': 'created' }
      }
      changes_payload = workflow_event_payload('create', changes)
      changes_payload[:content][:properties][:node_name] = 'Resolution SLA is violated '
      result = workflow_event_create(changes_payload)
      expect(result[:content]).to eq('added event <b>Resolution SLA is violated</b>')
      expect(result[:sub_contents]).to include('Added "Resolution SLA is violated"')
      expect(result[:sub_contents]).to include('Added label "Resolution SLA is violated"')
    end

    context 'when workflow_event_update includes a system event' do
      it 'transforms event update when a system event (e.g. SLA violated) is removed from a ticket workflow' do
        changes = {
          'name': ['Resolution SLA is violated', 'Resolution SLA is violated'],
          '1_sla_violated': { 'operation': 'destroyed' }
        }
        changes_payload = workflow_event_payload('update', changes)
        changes_payload[:content][:properties][:node_name] = 'Resolution SLA is violated '
        result = workflow_event_update(changes_payload)
        expect(result[:content]).to eq('changed event <b>Resolution SLA is violated</b>')
        expect(result[:sub_contents]).to include('Deleted "Resolution SLA is violated"')
      end
    end

    context 'system events (SYSTEM_EVENTS)' do
      it 'covers :sla_violated via workflow_event_create (ticket)' do
        changes = { 'name': [nil, 'Resolution SLA is violated'], '1_sla_violated': { 'operation': 'created' } }
        payload = workflow_event_payload('create', changes)
        payload[:content][:properties][:node_name] = 'Resolution SLA is violated '
        result = workflow_event_create(payload)
        expect(result[:sub_contents]).to include('Added "Resolution SLA is violated"')
      end

      it 'covers :email_delivery_failed via workflow_event_create (ticket)', testID: %w[61797522] do
        changes = { 'name': [nil, 'Email delivery failed'], '1_email_delivery_failed': { 'operation': 'created' } }
        payload = workflow_event_payload('create', changes)
        payload[:content][:properties][:node_name] = 'Email delivery failed '
        result = workflow_event_create(payload)
        expect(result[:sub_contents]).to include('Added "Email delivery failed"')
      end

      it 'covers :fr_response_sla_violated via workflow_event_create (ticket)', testID: %w[61797486] do
        changes = { 'name': [nil, 'First Response SLA is violated'], '1_fr_response_sla_violated': { 'operation': 'created' } }
        payload = workflow_event_payload('create', changes)
        payload[:content][:properties][:node_name] = 'First Response SLA is violated '
        result = workflow_event_create(payload)
        expect(result[:sub_contents]).to include('Added "First Response SLA is violated"')
      end

      it 'covers :ola_violated via workflow_event_create (task)', testID: %w[61797508] do
        changes = { 'name': [nil, 'OLA is violated (System)'], '1_ola_violated': { 'operation': 'created' } }
        payload = workflow_event_payload('create', changes)
        payload[:content][:properties][:node_name] = 'OLA is violated (System) '
        payload[:content][:properties][:module_type] = 'ittask'
        payload[:object][:module_type] = 'ittask'
        result = workflow_event_create(payload)
        expect(result[:sub_contents]).to include('Added "OLA is violated (System)"')
      end
    end
  end

  context 'condition' do
    it 'should transform event create' do
      changes = {'actor':{'id':78275, 'name':'TESTAgent1', 'type':0}, 'timestamp':1628699310935, 'object':{'type':'workflow', 'module_type':'ticket', 'id':48143, 'module_id':1}, 'account_id':'603341', 'content':{'system_changes':[], 'changes':{'name':[nil, 'Set priority is changed from low to medium '], 'performer':{'type_id':[nil, '3']}, '1_priority':{'from_id':[nil, '1'], 'to_id':[nil, '2']}}, 'properties':{'node_name':'set priority is changed from low to medium ', 'wf_node':1, 'module_type':'ticket', 'workflow_id':48143, 'wf_node_id':59244, 'module_id':1}, 'actor_name':'TESTAgent1', 'type':'workflow_event'}, 'action':'workflow_event_create'}
      result = workflow_event_create(changes)
      # rubocop:disable Style/StringLiterals
      compare = {content: 'added event <b>set priority is changed from low to medium</b>', sub_contents:["Added \"Priority is changed from\" : \"Low to Medium\"", "Set \"These events can be performed by\" \"Anyone\"", "Added label \"Set priority is changed from low to medium\""]}
      # rubocop:enable Style/StringLiterals
      expect(result).to eql(compare)
    end

    it 'should transform change event create' do
      changes = {'actor':{'id':78275, 'name':'TESTAgent1', 'type':0}, 'timestamp':1628779643703, 'object':{'type':'workflow', 'module_type':'change', 'id':48145, 'module_id':3}, 'account_id':'603341', 'content':{'system_changes':[], 'changes':{'name':[nil, 'Status is changed from planning to pending release '], '1_status':{'from_id':[nil, '2'], 'to_id':[nil, '4'], 'from_name':[nil, 'Planning'], 'to_name':[nil, 'Pending Release']}}, 'properties':{'node_name':'Status is changed from planning to pending release ', 'wf_node':1, 'module_type':'change', 'workflow_id':48145, 'wf_node_id':59246, 'module_id':3}, 'actor_name':'TESTAgent1', 'type':'workflow_event'}, 'action':'workflow_event_create'}
      result = workflow_event_create(changes)
      # rubocop:disable Style/StringLiterals
      compare = {content: 'added event <b>Status is changed from planning to pending release</b>', sub_contents:["Added \"Status is changed from\" : \"Planning to Pending Release\"", "Added label \"Status is changed from planning to pending release\""]}
      # rubocop:enable Style/StringLiterals
      expect(result).to eql(compare)
    end
  end
  # rubocop:disable Style/WordArray
  # rubocop:disable Style/StringLiterals
  context 'workflow events' do
    it 'should transform event create' do
      changes = {
            'name': [ nil, 'Ticket is updated ' ],
            'performer': {
               'type_id': [ nil, '1' ],
               'type_name': [ nil, 'Agent' ],
               'member_id': [nil, ['1563', '1558']],
               'member_name': [ nil, [ 'aaawgent lname3', 'acs admin' ] ]
            },
            '1_ticket_action': [ nil, 'update' ],
          }
      changes_payload = workflow_event_payload('create', changes)
      result = workflow_event_create(changes_payload)
      compare = { content: "added event <b>Ticket is updated</b>", sub_contents: ["The  \"Set action fields\" links to this event", "Added \"Ticket is\" : \"updated\"", "Set \"These events can be performed by\" \"Agent\"", "Added label \"Ticket is updated\""]}
      expect(result).to eq(compare)
    end

    it 'should transform event update' do
      test_object = Object.new.extend(ActivitiesLog::Transformers::Modules::EventNodesTransformer)
      test_object.instance_variable_set('@humanized_changes', { sub_contents: [] })
      allow_any_instance_of(Account).to receive(:system_trigger_workflow_enabled?).and_return(true)
      changes = { type_id: %w[0 0], system: [nil, [0]] }
      result = test_object.get_performer(changes)
      compare = ['Changed "These events can be performed by" from "Any Agent except" to "Any Agent except"',
                 'Enabled the workflow to trigger on system generated events']
      expect(result).to eq(compare)
    end

    it 'should transform event update' do
      test_object = Object.new.extend(ActivitiesLog::Transformers::Modules::EventNodesTransformer)
      test_object.instance_variable_set('@humanized_changes', { sub_contents: [] })
      allow_any_instance_of(Account).to receive(:system_trigger_workflow_enabled?).and_return(true)
      changes = { type_id: [nil, '1'], members: { id: [nil, ['--']], name: [nil, ['Any']] },
                  system: [[0], nil] }
      result = test_object.get_performer(changes)
      compare = ['Set "These events can be performed by" "Agent : Any"',
                 'Disabled the workflow to trigger on system generated events']
      expect(result).to eq(compare)
    end

    it 'should transform event update' do
      test_object = Object.new.extend(ActivitiesLog::Transformers::Modules::EventNodesTransformer)
      test_object.instance_variable_set('@humanized_changes', { sub_contents: [] })
      allow_any_instance_of(Account).to receive(:system_trigger_workflow_enabled?).and_return(true)
      changes = { type_id: ['1', nil], members: { id: [['--'], nil], name: [['Any'], nil] },
                  system: [nil, [0]] }
      result = test_object.get_performer(changes)
      compare = ['Disabled the workflow to trigger on user generated events',
                 'Enabled the workflow to trigger on system generated events']
      expect(result).to eq(compare)
    end

    it 'should transform event update' do
      test_object = Object.new.extend(ActivitiesLog::Transformers::Modules::EventNodesTransformer)
      test_object.instance_variable_set('@humanized_changes', { sub_contents: [] })
      allow_any_instance_of(Account).to receive(:system_trigger_workflow_enabled?).and_return(true)
      changes = { type_id: ['1', nil, '1'], members: { id: [['--'], nil], name: [['Any'], nil] },
                  system: [nil, [0]] }
      result = test_object.get_performer(changes)
      compare = ['Disabled the workflow to trigger on user generated events',
                 'Enabled the workflow to trigger on system generated events']
      expect(result).to eq(compare)
    end

    it 'should transform event update' do
      test_object = Object.new.extend(ActivitiesLog::Transformers::Modules::EventNodesTransformer)
      test_object.instance_variable_set('@humanized_changes', { sub_contents: [] })
      allow_any_instance_of(Account).to receive(:system_trigger_workflow_enabled?).and_return(true)
      changes = { system: [nil, [0]] }
      result = test_object.get_performer(changes)
      compare = ['Enabled the workflow to trigger on system generated events']
      expect(result).to eq(compare)
    end

    it 'should transform event update' do
      test_object = Object.new.extend(ActivitiesLog::Transformers::Modules::EventNodesTransformer)
      test_object.instance_variable_set('@humanized_changes', { sub_contents: [] })
      allow_any_instance_of(Account).to receive(:system_trigger_workflow_enabled?).and_return(true)
      changes = { system: [[1], nil, [1]] }
      result = test_object.get_performer(changes)
      expect(result).to eq(nil)
    end

    it 'should transform event update' do
      changes = {
            'name': [ 'Ticket is updated', 'Ticket is created' ],
            'performer': {
               'type_id': [ nil, '1' ],
               'type_name': [ nil, 'Agent' ],
               'member_id': [ nil, [ '1563', '1558' ] ],
               'member_name': [ nil, [ 'aaawgent lname3', 'acs admin' ] ]
            },
            '1_ticket_action': [ 'update', 'create' ],
            '18_custom_nested_field': {
              'from_category': [['category 2', 'subcategory 1', 'Any Value'], ['category 2', 'None', 'None']],
              'to_category': [['category 1', 'subcategory 1', 'Any Value'], ['category 1', 'subcategory 2', 'item 1']],
              'field_name': 'custom_nested_level1'
            }
          }
      changes_payload = workflow_event_payload('update', changes)
      result = workflow_event_update(changes_payload)
      compare = { content: "changed event <b>Ticket is updated</b>", sub_contents: ["Changed \"Ticket is\" from \"updated\" to \"raised\"", "Changed \"custom_nested_level1 is updated from\" from \"category 2, subcategory 1, Any Value to category 1, subcategory 1, Any Value\" to \"category 2, None, None to category 1, subcategory 2, item 1\"", "Set \"These events can be performed by\" \"Agent\"", "Changed label from \"Ticket is updated\" to \"Ticket is created\""]}
      expect(result).to eq(compare)
    end
  end

  # rubocop:disable Metrics/MethodLength
  def workflow_event_payload(action, changes)
    {
      'content': {
        'changes': changes,
        'system_changes': [],
        'properties': {
          'wf_node_id': 161,
          'node_name': 'Ticket is updated ',
          'wf_node': 2,
          'workflow_id': 9,
          'module_id': 1,
          'module_type': 'ticket',
          'prev_node': {
            'id': 40001,
            'name': 'Set action fields '
          }
        },
        'type': 'workflow_event',
        'actor_name': 'FSAgentaudit bsj hf',
      },
      'object': {
         'type': 'workflow',
         'id': 9,
         'module_id': 1,
         'module_type': 'ticket'
      },
      'actor': {
         'id': 1186,
         'name': 'FSAgentaudit bsj hf',
         'type': 0
      },
      'timestamp': 1.600099625242E12,
      'action': 'workflow_event_#{action}',
      'account_id': '1591866594',
    }
  end

  describe '#handle_custom_field_changes' do
    let(:test_instance) { Object.new.extend(ActivitiesLog::Transformers::Modules::EventNodesTransformer) }
    let(:key) { :custom_dropdown }

    before do
      test_instance.instance_variable_set('@humanized_changes', { sub_contents: [] })
    end

    context 'when field_deleted is present' do
      let(:changes_hash) { { field_name: 'Custom Field Name', field_deleted: true, value: ['old', 'new'] } }

      it 'returns early with field deleted message and does not process other logic' do
        allow(test_instance).to receive(:event_trans).with('node.destroy.event_without_values', { label: 'Custom Field Name' }).and_return('Removed "Custom Field Name"')
        expect(test_instance).not_to receive(:get_custom_label_for_event)
        expect(test_instance).not_to receive(:get_changes_for_event_without_values)

        result = test_instance.handle_custom_field_changes(key, changes_hash)

        expect(test_instance.instance_variable_get('@humanized_changes')[:sub_contents]).to eq(['Removed "Custom Field Name"'])
        expect(result).to eq(['Removed "Custom Field Name"'])
      end

      it 'handles field_deleted with different field names' do
        changes_hash[:field_name] = 'Priority Field'
        allow(test_instance).to receive(:event_trans).with('node.destroy.event_without_values', { label: 'Priority Field' }).and_return('Removed "Priority Field"')

        test_instance.handle_custom_field_changes(key, changes_hash)

        expect(test_instance.instance_variable_get('@humanized_changes')[:sub_contents]).to eq(['Removed "Priority Field"'])
      end

      it 'handles field_deleted with nil field_name' do
        changes_hash[:field_name] = nil
        allow(test_instance).to receive(:event_trans).with('node.destroy.event_without_values', { label: nil }).and_return('Removed field')

        test_instance.handle_custom_field_changes(key, changes_hash)

        expect(test_instance.instance_variable_get('@humanized_changes')[:sub_contents]).to eq(['Removed field'])
      end

      it 'works with different field_deleted truthy values' do
        changes_hash[:field_deleted] = 'true'  # String instead of boolean
        allow(test_instance).to receive(:event_trans).with('node.destroy.event_without_values', { label: 'Custom Field Name' }).and_return('Removed "Custom Field Name"')

        test_instance.handle_custom_field_changes(key, changes_hash)

        expect(test_instance.instance_variable_get('@humanized_changes')[:sub_contents]).to eq(['Removed "Custom Field Name"'])
      end

      it 'appends to existing sub_contents' do
        test_instance.instance_variable_set('@humanized_changes', { sub_contents: ['Existing content'] })
        allow(test_instance).to receive(:event_trans).with('node.destroy.event_without_values', { label: 'Custom Field Name' }).and_return('Removed "Custom Field Name"')

        test_instance.handle_custom_field_changes(key, changes_hash)

        expect(test_instance.instance_variable_get('@humanized_changes')[:sub_contents]).to eq(['Existing content', 'Removed "Custom Field Name"'])
      end
    end

    context 'when field_deleted is not present' do
      let(:changes_hash) { { field_name: 'Custom Field Name', value: ['old', 'new'] } }

      it 'does not return early and processes normal field change logic' do
        allow(test_instance).to receive(:get_custom_label_for_event).and_return('Custom Field Label')
        allow(test_instance).to receive(:get_changes_for_event_without_values)
        expect(test_instance).not_to receive(:event_trans).with('node.destroy.event_without_values', anything)

        test_instance.handle_custom_field_changes(key, changes_hash)

        expect(test_instance).to have_received(:get_custom_label_for_event)
      end

      it 'does not return early when field_deleted is false' do
        changes_hash[:field_deleted] = false
        allow(test_instance).to receive(:get_custom_label_for_event).and_return('Custom Field Label')
        allow(test_instance).to receive(:get_changes_for_event_without_values)
        expect(test_instance).not_to receive(:event_trans).with('node.destroy.event_without_values', anything)

        test_instance.handle_custom_field_changes(key, changes_hash)

        expect(test_instance).to have_received(:get_custom_label_for_event)
      end

      it 'does not return early when field_deleted is nil' do
        changes_hash[:field_deleted] = nil
        allow(test_instance).to receive(:get_custom_label_for_event).and_return('Custom Field Label')
        allow(test_instance).to receive(:get_changes_for_event_without_values)
        expect(test_instance).not_to receive(:event_trans).with('node.destroy.event_without_values', anything)

        test_instance.handle_custom_field_changes(key, changes_hash)

        expect(test_instance).to have_received(:get_custom_label_for_event)
      end
    end

    context 'integration with event_trans method' do
      let(:changes_hash) { { field_name: 'Status Field', field_deleted: true } }

      it 'calls event_trans with correct translation key and parameters' do
        expect(test_instance).to receive(:event_trans).with('node.destroy.event_without_values', { label: 'Status Field' }).and_call_original
        allow(I18n).to receive(:t).with('audit_log.workflow.event.node.destroy.event_without_values', label: 'Status Field').and_return('Removed "Status Field"')

        test_instance.handle_custom_field_changes(key, changes_hash)

        expect(test_instance.instance_variable_get('@humanized_changes')[:sub_contents]).to eq(['Removed "Status Field"'])
      end
    end
  end

  describe '#get_event_labels' do
    let(:test_instance) { Object.new.extend(ActivitiesLog::Transformers::Modules::EventNodesTransformer) }

    before do
      test_instance.instance_variable_set('@humanized_changes', { sub_contents: [] })
      test_instance.instance_variable_set('@module_type', :ticket)
    end

    context 'when key is :department_id_value and module_type is :ticket' do
      it 'returns company_is_updated when account has msp_plugin feature' do
        allow(::Account).to receive(:current).and_return(@account)
        allow(@account).to receive(:features_included?).with(:msp_plugin).and_return(true)

        result = test_instance.get_event_labels(:department_id_value)

        expect(result).to eq(I18n.t('observer_events.company_is_updated'))
      end

      it 'returns department_is_updated when account does not have msp_plugin feature' do
        allow(::Account).to receive(:current).and_return(@account)
        allow(@account).to receive(:features_included?).with(:msp_plugin).and_return(false)

        result = test_instance.get_event_labels(:department_id_value)

        expect(result).to eq(I18n.t('observer_events.department_is_updated'))
      end
    end

    context 'when key is not :department_id_value' do
      it 'uses EVENT_LABELS for other keys' do
        allow(::Account).to receive(:current).and_return(@account)

        result = test_instance.get_event_labels(:priority)

        expect(result).to eq(I18n.t('observer_events.priority'))
      end
    end
  end
end
