require 'spec_helper'

describe ActivitiesLog::Transformers::Modules::ConditionNodesTransformer do
  setup :activate_authlogic
  include ActivitiesLog::Transformers::Modules::ConditionNodesTransformer
  include ActivitiesLog::Transformers::Modules::WorkflowNodesTransformer
  CONDITION_PAYLOAD = {actor: {id: 364, name: 'TESTAgent1', type: 0}, timestamp: 1626158719502, object: {type: 'workflow', module_type: 'ticket', id: 382, module_id: 1}, account_id: '1591866802', content: {system_changes: [], changes: {}, properties: {node_name: 'test', additional_config: {type: 3}, wf_node: 55001, prev_node: {id: 1, name: 'Priority is changed from any to any ', node_type: 'event'}, next_node: {}, module_type: 'ticket', workflow_id: 382, wf_node_id: 576, wf_event_id: 402, module_id: 1}, actor_name: 'TESTAgent1', type: 'workflow_expression'}}

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  # rubocop:disable Style/WordArray
  context 'reader / multilevel label path (er_wf_reader_audit_log)' do
    it 'treats R-prefixed multilevel labels as reader path when flag is on' do
      allow(Account.current).to receive(:er_wf_reader_audit_log?).and_return(true)
      expect(send(:condition_label_reader_multilevel_path?, 'R1.Ticket fields.priority')).to be true
      expect(send(:condition_label_reader_multilevel_path?, 'plain')).to be false
    end
  end

  context 'condition' do
    it 'should transform condition create' do
      changes = {'actor':{'id':364, 'name':'TESTAgent1', 'type':0}, 'timestamp':1626428047111, 'object':{'type':'workflow', 'module_type':'ticket', 'id':410, 'module_id':1}, 'account_id':'1591866802', 'content':{'system_changes':[], 'changes':{'1_webrequest':{'multilevel_key':'W1 - sv', 'operator':[nil, 'is_empty'], 'multilevel_label':'W1.Status code', 'value':nil}}, 'properties':{'node_name':'W1.status code is empty  ', 'additional_config':nil, 'wf_node':20001, 'prev_node':{'name':'sv', 'id':55001, 'node_type':'action'}, 'next_node':{}, 'module_type':'ticket', 'workflow_id':410, 'wf_node_id':668, 'wf_event_id':456, 'module_id':1}, 'actor_name':'TESTAgent1', 'type':'workflow_condition'}, 'action':'workflow_condition_create'}
      result = workflow_condition_create(changes)
      compare = {content: 'added condition <b>W1.status code is empty  </b>', sub_contents: ["The action \"sv\" links to this condition", "Added \"W1.Status code\" : \"is empty\""]}
      expect(result).to eq(compare)
    end

    it 'should transform condition update' do
      changes = {'actor':{'id':364, 'name':'TESTAgent1', 'type':0}, 'timestamp':1626428047111, 'object':{'type':'workflow', 'module_type':'ticket', 'id':410, 'module_id':1}, 'account_id':'1591866802', 'content':{'system_changes':[],
        'changes':{'1_webrequest':{'multilevel_key':'W1 - sv', 'operator':['any_of', 'none_of'], 'multilevel_label':'W1.Status code', 'value':{ old: ['hello', 'hi'], new: ['hello', 'hi'] }}}, 'properties':{'node_name':'W1.status code is empty  ', 'additional_config':nil, 'wf_node':20001, 'prev_node':{'name':'sv', 'id':55001, 'node_type':'action'}, 'next_node':{}, 'module_type':'ticket', 'workflow_id':410, 'wf_node_id':668, 'wf_event_id':456, 'module_id':1}, 'actor_name':'TESTAgent1', 'type':'workflow_condition'}, 'action':'workflow_condition_update'}
      result = workflow_condition_update(changes)
      compare = { content: 'changed condition <b>W1.status code is empty  </b>', sub_contents: ["Changed \"W1.Status code\" from \"has any of these words hello\", \"hi\" to \"has none of these words hello\", \"hi\""]}
      expect(result).to eq(compare)
    end

    it 'should transform condition update operator is a single value and value is an array' do
      changes = {'actor':{'id':364, 'name':'TESTAgent1', 'type':0}, 'timestamp':1626428047111, 'object':{'type':'workflow', 'module_type':'ticket', 'id':410, 'module_id':1}, 'account_id':'1591866802', 'content':{'system_changes':[],
        'changes':{'1_webrequest':{'multilevel_key':'W1 - sv', 'operator':[nil, 'none_of'], 'multilevel_label':'W1.Status code', 'value': { old: ['hello', 'hi'], new: ['hello', 'hi'] }}}, 'properties':{'node_name':'W1.status code is empty  ', 'additional_config':nil, 'wf_node':20001, 'prev_node':{'name':'sv', 'id':55001, 'node_type':'action'}, 'next_node':{}, 'module_type':'ticket', 'workflow_id':410, 'wf_node_id':668, 'wf_event_id':456, 'module_id':1}, 'actor_name':'TESTAgent1', 'type':'workflow_condition'}, 'action':'workflow_condition_update'}
      result = workflow_condition_update(changes)
      compare = { content: 'changed condition <b>W1.status code is empty  </b>', sub_contents: ["Changed \"W1.Status code has none of these words\" from \"hello\", \"hi\" to \"hello\", \"hi\""]}
      expect(result).to eq(compare)
    end

    it 'should transform condition update operation is an array and value is a single value' do
      changes = {'actor':{'id':364, 'name':'TESTAgent1', 'type':0}, 'timestamp':1626428047111, 'object':{'type':'workflow', 'module_type':'ticket', 'id':410, 'module_id':1}, 'account_id':'1591866802', 'content':{'system_changes':[],
        'changes':{'1_webrequest':{'multilevel_key':'W1 - sv', 'operator':['any_of', 'none_of'], 'multilevel_label':'W1.Status code', 'value':[nil, 'hi'] }}, 'properties':{'node_name':'W1.status code is empty  ', 'additional_config':nil, 'wf_node':20001, 'prev_node':{'name':'sv', 'id':55001, 'node_type':'action'}, 'next_node':{}, 'module_type':'ticket', 'workflow_id':410, 'wf_node_id':668, 'wf_event_id':456, 'module_id':1}, 'actor_name':'TESTAgent1', 'type':'workflow_condition'}, 'action':'workflow_condition_update'}
      result = workflow_condition_update(changes)
      compare = { content: 'changed condition <b>W1.status code is empty  </b>', sub_contents: ["Changed \"W1.Status code\" from \"has any of these words\" to \"has none of these words\" : \"\", \"hi\""]}
      expect(result).to eq(compare)
    end

    it 'should transform condition update operation and value is a single value' do
      changes = {'actor':{'id':364, 'name':'TESTAgent1', 'type':0}, 'timestamp':1626428047111, 'object':{'type':'workflow', 'module_type':'ticket', 'id':410, 'module_id':1}, 'account_id':'1591866802', 'content':{'system_changes':[],
        'changes':{'1_webrequest':{'multilevel_key':'W1 - sv', 'operator':[nil, 'none_of'], 'multilevel_label':'W1.Status code', 'value':[nil, 'hi'] }}, 'properties':{'node_name':'W1.status code is empty  ', 'additional_config':nil, 'wf_node':20001, 'prev_node':{'name':'sv', 'id':55001, 'node_type':'action'}, 'next_node':{}, 'module_type':'ticket', 'workflow_id':410, 'wf_node_id':668, 'wf_event_id':456, 'module_id':1}, 'actor_name':'TESTAgent1', 'type':'workflow_condition'}, 'action':'workflow_condition_update'}
      result = workflow_condition_update(changes)
      compare = {  content: 'changed condition <b>W1.status code is empty  </b>', sub_contents: ["Added \"W1.Status code has none of these words\" : \"\", \"hi\""]}
      expect(result).to eq(compare)
    end

    it 'should transform condition update delete case' do
      changes = {'actor':{'id':364, 'name':'TESTAgent1', 'type':0}, 'timestamp':1626428047111, 'object':{'type':'workflow', 'module_type':'ticket', 'id':410, 'module_id':1}, 'account_id':'1591866802', 'content':{'system_changes':[],
        'changes':{'1_webrequest':{'multilevel_key':'W1 - sv', 'operator':['none_of', nil], 'multilevel_label':'W1.Status code', 'value':[nil, 'hi'] }}, 'properties':{'node_name':'W1.status code is empty  ', 'additional_config':nil, 'wf_node':20001, 'prev_node':{'name':'sv', 'id':55001, 'node_type':'action'}, 'next_node':{}, 'module_type':'ticket', 'workflow_id':410, 'wf_node_id':668, 'wf_event_id':456, 'module_id':1}, 'actor_name':'TESTAgent1', 'type':'workflow_condition'}, 'action':'workflow_condition_update'}
      result = workflow_condition_update(changes)
      compare = { content: 'changed condition <b>W1.status code is empty  </b>', sub_contents: ["Deleted condition \"W1.Status code has none of these words\" : \"\"\""]}
      expect(result).to eq(compare)
    end

    %w[change_type status priority impact risk planned_start_date planned_end_date change_window].each do |field_name|
      it "should transform renamed #{field_name} field labels" do
        field_label = Itil::ChangeField.change_fields_custom_labels[field_name.to_sym]
        condition_node_label = get_change_labels(field_name.to_sym)
        expect(field_label).to eql(condition_node_label)
      end
    end
    it 'should transform condition create for ticket_fields' do
      changes = {'actor': {'id': 78275, 'name': 'TESTAgent1', 'type': 0}, 'timestamp':1628699320967, 'object':{'type':'workflow', 'module_type':'ticket', 'id':48143, 'module_id':1}, 'account_id':'603341', 'content':{'system_changes':[], 'changes':{'name':[nil, 'Ticket fields.status is Pending '], 'match':[nil, 'any'], '1_status':{'multilevel_key':'Ticket fields', 'operator':[nil, 'is'], 'value':{'old':nil, 'new':['Pending']}, 'multilevel_label':'Ticket Fields.status'}}, 'properties':{'node_name':'Ticket fields.status is Pending ', 'additional_config':nil, 'wf_node':20001, 'prev_node':{'id':1, 'name':'Set priority is changed from low to medium' , 'node_type':'event'}, 'next_node':{}, 'module_type':'ticket', 'workflow_id':48143, 'wf_node_id':150570, 'wf_event_id':59244, 'module_id':1}, 'actor_name':'TESTAgent1', 'type':'workflow_condition'}, 'action':'workflow_condition_create'}
      result = workflow_condition_create(changes)
      compare = {content: 'added condition <b>Ticket fields.status is Pending </b>', sub_contents: ["The event \"Set priority is changed from low to medium\" links to this condition", "Set Match any of these conditions", "Added \"Ticket fields.Status is\" : \"Pending\"", "Added label \"Ticket fields.status is Pending \""]}
      # rubocop:enable Style/StringLiterals
      expect(result).to eql(compare)
    end

    it 'should transform condition create for requested item sub_condition' do
      changes = {'actor': {'id':1, 'name':'Support', 'type':0}, 'timestamp':1732108972821, 'object':{'type':'workflow', 'module_type':'ticket', 'id':865, 'module_id':1}, 'account_id':'71234560', 'content':{'system_changes':[], 'changes':{'name':[nil, 'Ticket fields.requested items includes any employee onboarding - azure ad'], 'match':[nil, 'any'], '1_requested_catalog_items':{'multilevel_label': 'Ticket Fields.Requested items', 'subconditions':{'Employee Onboarding - Azure AD':{'1_stage':{'multilevel_key': 'Ticket fields', 'operator': [nil, 'includes'], 'value':{'old':nil, 'new':['1', '2']}, 'field_name': 'stage'}}}, 'operator': [nil, 'includes_any'], 'multilevel_key': 'Ticket fields', 'value': {'old':nil, 'new': ['Employee Onboarding - Azure AD']}}}, 'properties':{'node_name': 'Ticket fields.requested items includes any employee onboarding - azure ad', 'additional_config': nil, 'wf_node': 20001, 'prev_node': {'id': 1, 'name': 'Ticket is raised', 'node_type': 'event'}, 'next_node': {}, 'module_type': 'ticket', 'workflow_id':865, 'wf_node_id':682, 'wf_event_id':501, 'module_id':1, 'workspace_id':2}, 'actor_name':'Support', 'type':'workflow_condition'}, 'action':'workflow_condition_create'}
      result = workflow_condition_create(changes)
      expect(result).not_to be_nil
    end

    it 'should transform expression create' do
      changes = CONDITION_PAYLOAD
      changes[:content][:changes] = {'name': [nil, 'Expression transform'], 'match': [nil, 'exp'], 'exp_body': [nil, '2+3'], 'output_type': [nil, 'Date']}
      changes[:action] = 'workflow_expression_create'
      result = workflow_condition_create(changes)
      expect(result[:content]).to eq('added condition <b>test</b>')
    end

    it 'should transform expression update' do
      changes = CONDITION_PAYLOAD
      changes[:content][:changes] = {'name': ['Expression transform', 'Expression transform changed'], 'match': %w(any exp), 'exp_body': [nil, '2+3'], 'output_type': [nil, 'Date']}
      changes[:action] = 'workflow_expression_update'
      result = workflow_condition_update(changes)
      expect(result[:content]).to eq('changed condition <b>test</b>')
    end

    it 'should transform condition update' do
      changes = {
        'actor': {'id': 364, 'name': 'TESTAgent1', 'type': 0},
        'timestamp': 1626428047111,
        'object': {'type': 'workflow', 'module_type': 'ticket', 'id':410, 'module_id':1},
        'account_id': '1591866802',
        'content': {
          'system_changes': [],
          'changes': {
            '1_webrequest': {
              'multilevel_key': 'R1',
              'operator': ['exactly_away', 'exactly_ago'],
              'multilevel_label': 'R1.Date',
              'value': {
                'old': '1',
                'new': '3'
              }
            }
          },
          'properties': {
            'node_name': 'Condition with Reader',
            'additional_config': nil,
            'wf_node': 20001,
            'prev_node': {'name': 'sv', 'id': 55001, 'node_type': 'action'},
            'next_node': {},
            'module_type': 'ticket',
            'workflow_id': 410,
            'wf_node_id': 668,
            'wf_event_id': 456,
            'module_id': 1
          },
          'actor_name': 'TESTAgent1',
          'type': 'workflow_condition'
        },
        'action': 'workflow_condition_update'
      }

      result = workflow_condition_update(changes)

      expect(result[:content]).to eq('changed condition <b>Condition with Reader</b>')
    end
  end

  context 'when aggregate condition is present' do
    before_all do
      @changes = {
        actor: {
          id: 18460,
          name: 'Rajat Gupta',
          type: 0
        },
        timestamp: 1718344536124,
        object: {
          type: 'workflow',
          module_type: 'change',
          id: 19906,
          module_id: 3
        },
        account_id: '4101801',
        content: {
          system_changes: [],
          changes: {
            name: [
              'Work item fields.title contains test for all work items ',
              'Work item fields.title contains dummy for at least one '
            ],
            '1_wk_title': {
              multilevel_key: 'Work Item fields',
              operator: 'contains',
              value: {
                old: 'Test',
                new: 'Dummy'
              },
              multilevel_label: 'Work Item Fields.Title',
              aggregate_condition: %w[1 2]
            }
          },
          properties: {
            node_name: 'Work item fields.title does not contain test for all work items ',
            additional_config: nil,
            wf_node: 20001,
            prev_node: {
              id: 1,
              name: 'Risk is changed from any to any ',
              node_type: 'event'
            },
            next_node: {},
            module_type: 'change',
            workflow_id: 19906,
            wf_node_id: 63445,
            wf_event_id: 23978,
            module_id: 3
          },
          actor_name: 'Rajat Gupta',
          type: 'workflow_condition'
        },
        action: 'workflow_condition_create'
      }
    end

    context 'when both old and new value are present' do
      it 'should append aggregate conditions to both' do
        result = workflow_condition_update(@changes)
        expect(result[:sub_contents]).to eq(["Changed \"Work Item fields.Title contains\" from \"Test for All Work Items\" to \"Dummy for At least one\"", "Changed label from \"Work item fields.title contains test for all work items \" to \"Work item fields.title contains dummy for at least one \""])
      end
    end

    context 'when only old value is present'do
      it 'should append aggregate condition to value' do
        changes = @changes.deep_dup
        changes[:content][:changes] = {
          name: [
            nil,
            'Work item fields.title contains dummy for at least one '
          ],
          '1_wk_title': {
            multilevel_key: 'Work Item fields',
            operator: ['contains', nil],
            value: {
              old: 'Dummy',
              new: nil
            },
            multilevel_label: 'Work Item Fields.Title',
            aggregate_condition: ['2', nil]
          }
        }
        result = workflow_condition_create(changes)
        expect(result[:sub_contents]).to eq(["The event \"Risk is changed from any to any\" links to this condition", "Deleted condition \"Work Item fields.Title contains\" : \"Dummy for At least one\"", "Added label \"Work item fields.title contains dummy for at least one \""])
      end
    end

    context 'when only new value is present' do
      it 'should append aggregate condition to value' do
        changes = @changes.deep_dup
        changes[:content][:changes] = {
          name: [
            nil,
            'Work item fields.title contains dummy for at least one '
          ],
          '1_wk_title': {
            multilevel_key: 'Work Item fields',
            operator: [nil, 'contains'],
            value: {
              old: nil,
              new: 'Dummy'
            },
            multilevel_label: 'Work Item Fields.Title',
            aggregate_condition: [nil, '2']
          }
        }
        result = workflow_condition_create(changes)
        expect(result[:sub_contents]).to eq(["The event \"Risk is changed from any to any\" links to this condition", "Added \"Work Item fields.Title contains\" : \"Dummy for At least one\"", "Added label \"Work item fields.title contains dummy for at least one \""])
      end
    end

    context 'when value is not an array' do
      it 'should append aggregate condition only to new value' do
        changes = @changes.deep_dup
        changes[:content][:changes] = {
          name: [
            'Work item fields.title is dummy for at least one ',
            'Work item fields.title contains dummy for at least one '
          ],
          '1_wk_title': {
            multilevel_key: 'Work Item fields',
            operator: ['is', 'contains'],
            value: 'Dummy',
            multilevel_label: 'Work Item Fields.Title',
            aggregate_condition: ['2', '2']
          }
        }
        result = workflow_condition_update(changes)
        expect(result[:sub_contents]).to eq(["Changed \"Work Item fields.Title\" from \"is\" to \"contains\" : \"Dummy for At least one\"", "Changed label from \"Work item fields.title is dummy for at least one \" to \"Work item fields.title contains dummy for at least one \""])
      end

      it 'should return aggregate condition for both old and new value if aggregate values are different' do
        changes = @changes.deep_dup
        changes[:content][:changes] = {
          name: [
            'Work item fields.title is dummy for at least one ',
            'Work item fields.title contains dummy for at least one '
          ],
          '1_wk_title': {
            multilevel_key: 'Work Item fields',
            operator: %w[is contains],
            value: 'Dummy',
            multilevel_label: 'Work Item Fields.Title',
            aggregate_condition: %w[1 2]
          }
        }
        result = workflow_condition_update(changes)
        expect(result[:sub_contents]).to eq(["Changed \"Work Item fields.Title\" from \"is Dummy for All Work Items\" to \"contains Dummy for At least one\"", "Changed label from \"Work item fields.title is dummy for at least one \" to \"Work item fields.title contains dummy for at least one \""])
      end
    end

    context 'when pull request field is ci_check_status' do
      it 'should transform the value from id to its choice' do
        changes = @changes.deep_dup
        changes[:content][:changes] = {
          name: [
            'Pull Request fields.ci_check_status is Failed for at least one ',
            'Pull Request fields.ci_check_status is Failed for all pull requests '
          ],
          '1_ci_check_status': {
            multilevel_key: 'Pull Request fields',
            operator: 'is',
            value: '2',
            multilevel_label: 'Pull Request Fields.CI Check Status',
            aggregate_condition: %w[2 1]
          }
        }
        changes[:content][:properties][:node_name] = 'Pull Request.ci_check_status is Failed for at least one '
        result = workflow_condition_update(changes)
        expect(result[:sub_contents]).to eq(["Changed \"Pull Request fields.CI Check Status is\" from \"Failed for At least one\" to \"Failed for All Pull Requests\"", "Changed label from \"Pull Request fields.ci_check_status is Failed for at least one \" to \"Pull Request fields.ci_check_status is Failed for all pull requests \""])
      end
    end
  end

  describe '#devops_dropdown_values' do
    let(:condition_nodes_transformer) { Class.new { extend ActivitiesLog::Transformers::Modules::ConditionNodesTransformer } }

    context 'when value is blank' do
      it 'should do nothing' do
        result = condition_nodes_transformer.devops_dropdown_values(:ci_check_status, nil)
        expect(result).to be_nil
      end
    end
  end

  describe '#transform_aggregation_value' do
    let(:condition_nodes_transformer) { Class.new { extend ActivitiesLog::Transformers::Modules::ConditionNodesTransformer } }

    context 'when value is blank' do
      it 'should do nothing' do
        result = condition_nodes_transformer.transform_aggregation_value([[1, 'condition1'], [2, 'condition2']], nil)
        expect(result).to be_nil
      end
    end

    context 'when value is not found in the array' do
      it 'should return nil' do
        result = condition_nodes_transformer.transform_aggregation_value([[1, 'condition1'], [2, 'condition2']], "3")
        expect(result).to be_nil
      end
    end
  end

  # get_label_changes behavior:
  # - Multilevel / ER subflow branch returns multilevel_label when the first condition matches.
  # - Else: translate requested-item field_name (cost, delivery_time, quantity, stage) then early-return
  #   type.concat('.').concat(field_name) when field_name is set.
  # - Else: module_key = MODULE_MAPPING.key(type), value = resolve_condition_audit_label(send("get_#{module_key}_labels", key)),
  #   then type.present? ? type.concat('.').concat(value) : value (multilevel_key is expected to map for workflow audits).
  describe '#get_label_changes' do
    let(:condition_nodes_transformer) { Class.new { include ActivitiesLog::Transformers::Modules::ConditionNodesTransformer }.new }

    context 'when using the module get_*_labels path (no field_name)' do
      it 'prefixes the multilevel type with the label from get_ticket_labels' do
        result = condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', {}, :status)
        expect(result).to eq(
          "Ticket fields.#{condition_nodes_transformer.send(:get_ticket_labels, :status)}"
        )
      end

      it 'prefixes the multilevel type with the label from get_change_labels' do
        result = condition_nodes_transformer.send(:get_label_changes, 'Change fields', {}, :subject)
        expect(result).to eq(
          "Change fields.#{condition_nodes_transformer.send(:get_change_labels, :subject)}"
        )
      end
    end

    context 'when key is in MULTILEVEL_LABEL_KEYS' do
      it 'should return multilevel_label for parser key' do
        changes = { multilevel_label: 'Parser.field_name' }
        result = condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', changes, :parser)
        expect(result).to eq('Parser.field_name')
      end

      it 'should return multilevel_label for orchestration key' do
        changes = { multilevel_label: 'Orchestration.status' }
        result = condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', changes, :orchestration)
        expect(result).to eq('Orchestration.status')
      end

      it 'should return multilevel_label for loop_block key' do
        changes = { multilevel_label: 'Loop Block.item' }
        result = condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', changes, :loop_block)
        expect(result).to eq('Loop Block.item')
      end

      it 'should return multilevel_label for reader key' do
        changes = { multilevel_label: 'R1.Asset tag' }
        result = condition_nodes_transformer.send(:get_label_changes, 'Asset fields', changes, :reader)
        expect(result).to eq('R1.Asset tag')
      end
    end

    context 'when multilevel_label is a reader placeholder (R-prefix)' do
      let(:condition_nodes_transformer) { Class.new { include ActivitiesLog::Transformers::Modules::ConditionNodesTransformer }.new }

      it 'returns multilevel_label for standard field keys when reader audit is enabled', testID: %w[61822661 61822662 61822663 61822731 61822732] do
        allow(Account.current).to receive(:er_wf_reader_audit_log?).and_return(true)
        changes = { multilevel_label: 'R4.Impact' }
        result = condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', changes, :impact)
        expect(result).to eq('R4.Impact')
      end
    end

    describe 'condition label multilevel path helpers (reader / subflow branch)' do
      let(:host) { Class.new { include ActivitiesLog::Transformers::Modules::ConditionNodesTransformer }.new }

      it 'condition_label_reader_multilevel_path? is true for R-prefix when reader audit is on' do
        allow(Account.current).to receive(:er_wf_reader_audit_log?).and_return(true)
        expect(host.send(:condition_label_reader_multilevel_path?, 'R4.Impact')).to be true
      end

      it 'condition_label_reader_multilevel_path? is false when reader audit is off' do
        allow(Account.current).to receive(:er_wf_reader_audit_log?).and_return(false)
        expect(host.send(:condition_label_reader_multilevel_path?, 'R4.Impact')).to be false
      end

      it 'condition_label_subflow_multilevel_path? is true for S-slot pattern when subflow list is on' do
        allow(Account.current).to receive(:er_subflow_list?).and_return(true)
        expect(host.send(:condition_label_subflow_multilevel_path?, 'S1.status')).to be true
      end

      it 'condition_label_use_multilevel_path? is true for :reader key without multilevel_label' do
        expect(host.send(:condition_label_use_multilevel_path?, :reader, nil)).to be true
      end

      it 'condition_label_use_multilevel_path? uses reader path for R-prefix labels' do
        allow(Account.current).to receive_messages(er_wf_reader_audit_log?: true, er_subflow_list?: false)
        expect(host.send(:condition_label_use_multilevel_path?, :priority, 'R1.subject')).to be true
      end
    end

    context 'when changes omit field_name (MODULE_MAPPING label fallback)' do
      it 'prefixes module type with ticket label from TICKET_LABELS via get_ticket_labels' do
        changes = {}
        type_label = +'Ticket fields'
        result = condition_nodes_transformer.send(:get_label_changes, type_label, changes, :priority)
        expect(result).to start_with('Ticket fields.')
        expect(result.length).to be > 'Ticket fields.'.length
      end
    end

    context 'when changes include field_name (early return before MODULE_MAPPING)' do
      it 'concatenates module type and raw field_name' do
        type_label = +'Ticket fields'
        result = condition_nodes_transformer.send(:get_label_changes, type_label, { field_name: 'priority' }, :status)
        expect(result).to eq('Ticket fields.priority')
      end

      it 'returns raw field_name when type is blank (covers blank-type ternary on line 287)' do
        result = condition_nodes_transformer.send(:get_label_changes, '', { field_name: 'priority' }, :status)
        expect(result).to eq('priority')
      end
    end

    context 'when type is blank and changes omit field_name (covers blank-type ternary on line 289)' do
      it 'returns the resolved label without any module-type prefix' do
        host = condition_nodes_transformer
        host.define_singleton_method(:get__labels) { |_key| 'AnyValue' }
        result_blank = host.send(:get_label_changes, '', {}, :priority)
        expect(result_blank).to eq('AnyValue')
      end
    end

    context 'when multilevel_label includes INPUT_DATA' do
      before do
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
        Account.current.enable_er_subflow_list!
      end

      after do
        Account.current.clear_er_subflow_list!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_execution_job_id!
      end

      it 'should return multilevel_label when it contains Input Data string' do
        changes = { multilevel_label: 'Input Data.field_name' }
        result = condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', changes, :custom_field)
        expect(result).to eq('Input Data.field_name')
      end

      it 'should return multilevel_label when Input Data is in the middle' do
        changes = { multilevel_label: 'Workflow Input Data.value' }
        result = condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', changes, :custom_field)
        expect(result).to eq('Workflow Input Data.value')
      end
    end

    context 'when multilevel_label matches SUBFLOW_MULTILEVEL_LABEL_REGEX' do
      before do
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
        Account.current.enable_er_subflow_list!
      end

      after do
        Account.current.clear_er_subflow_list!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_execution_job_id!
      end

      it 'should return multilevel_label for subflow pattern S1.field' do
        changes = { multilevel_label: 'S1.status_code' }
        result = condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', changes, :custom_field)
        expect(result).to eq('S1.status_code')
      end

      it 'should return multilevel_label for subflow pattern S10.field_name' do
        changes = { multilevel_label: 'S10.response_body' }
        result = condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', changes, :custom_field)
        expect(result).to eq('S10.response_body')
      end

      it 'should return multilevel_label for subflow pattern S999.nested.field' do
        changes = { multilevel_label: 'S999.nested.field.value' }
        result = condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', changes, :custom_field)
        expect(result).to eq('S999.nested.field.value')
      end

      it 'should not match invalid subflow patterns without digit' do
        changes = { multilevel_label: 'S.invalid', field_name: 'status' }
        result = condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', changes, :status)
        expect(result).not_to eq('S.invalid')
      end

      it 'should not match patterns that do not start with S' do
        changes = { multilevel_label: 'A1.field', field_name: 'status' }
        result = condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', changes, :status)
        expect(result).not_to eq('A1.field')
      end
    end

    context 'when multilevel_label is nil' do
      it 'should not raise error and process field_name instead' do
        changes = { multilevel_key: 'Ticket fields', field_name: 'stage' }
        expect do
          condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', changes, :stage)
        end.not_to raise_error
      end

      it 'returns type-prefixed label from field_name when multilevel_label is nil' do
        changes = { multilevel_key: 'Ticket fields', field_name: 'stage' }
        result = condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', changes, :stage)
        expect(result).not_to be_nil
        expect(result).to include('.')
      end
    end

    context 'when none of the special conditions match' do
      it 'should process field_name for requested item defaults' do
        changes = { multilevel_label: 'Ticket Fields.Cost', field_name: 'cost' }
        result = condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', changes, :cost)
        expect(result).to include('Cost')
      end
    end

    context 'when changes[:field_name] is present' do
      it 'returns the field_name label and does not use key for module label lookup' do
        changes = { field_name: 'cost' }
        expect(
          condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', changes, :cost)
        ).to eq(
          condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', changes, :priority)
        )
      end
    end

    context 'when multilevel_label uses symbol key' do
      before do
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
        Account.current.enable_er_subflow_list!
      end

      after do
        Account.current.clear_er_subflow_list!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_execution_job_id!
      end

      it 'should handle symbol key for multilevel_label' do
        changes = { multilevel_label: 'S5.custom_field' }
        result = condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', changes, :custom)
        expect(result).to eq('S5.custom_field')
      end
    end

    context 'when multilevel_label uses string key' do
      before do
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
        Account.current.enable_er_subflow_list!
      end

      after do
        Account.current.clear_er_subflow_list!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_execution_job_id!
      end

      it 'should handle string key for multilevel_label' do
        changes = { 'multilevel_label' => 'Input Data.value' }
        result = condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', changes, :value)
        expect(result).to eq('Input Data.value')
      end
    end

    context 'when er_subflow_list flag is enabled' do
      before do
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
        Account.current.enable_er_subflow_list!
      end

      after do
        Account.current.clear_er_subflow_list!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_execution_job_id!
      end

      context 'with multilevel_label containing Input Data' do
        it 'should return multilevel_label when flag is enabled' do
          changes = { multilevel_label: 'Input Data.custom_field' }
          result = condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', changes, :custom_field)
          expect(result).to eq('Input Data.custom_field')
        end

        it 'should return multilevel_label when Input Data is in the middle' do
          changes = { multilevel_label: 'Workflow Input Data.nested.value' }
          result = condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', changes, :custom_field)
          expect(result).to eq('Workflow Input Data.nested.value')
        end
      end

      context 'with multilevel_label matching SUBFLOW_MULTILEVEL_LABEL_REGEX' do
        it 'should return multilevel_label for pattern S1.field when flag is enabled' do
          changes = { multilevel_label: 'S1.response_code' }
          result = condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', changes, :custom_field)
          expect(result).to eq('S1.response_code')
        end

        it 'should return multilevel_label for pattern S99.nested.field when flag is enabled' do
          changes = { multilevel_label: 'S99.data.nested.value' }
          result = condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', changes, :custom_field)
          expect(result).to eq('S99.data.nested.value')
        end

        it 'should return multilevel_label for pattern S123.field_name when flag is enabled' do
          changes = { multilevel_label: 'S123.status_code' }
          result = condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', changes, :custom_field)
          expect(result).to eq('S123.status_code')
        end
      end
    end

    context 'when er_subflow_list flag is disabled' do
      before do
        Account.current.clear_er_subflow_list!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_execution_job_id!
      end

      context 'with multilevel_label containing Input Data' do
        it 'should not return multilevel_label and fall through to else block' do
          changes = { multilevel_label: 'Input Data.custom_field', field_name: 'status' }
          result = condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', changes, :status)
          expect(result).not_to eq('Input Data.custom_field')
          expect(result).to include('.')
        end

        it 'should process field_name instead when Input Data is present but flag is disabled' do
          changes = { multilevel_label: 'Workflow Input Data.value', field_name: 'priority' }
          result = condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', changes, :priority)
          expect(result).not_to eq('Workflow Input Data.value')
        end
      end

      context 'with multilevel_label matching SUBFLOW_MULTILEVEL_LABEL_REGEX' do
        it 'should not return multilevel_label for pattern S1.field when flag is disabled' do
          changes = { multilevel_label: 'S1.response_code', field_name: 'status' }
          result = condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', changes, :status)
          expect(result).not_to eq('S1.response_code')
        end

        it 'should not return multilevel_label for pattern S99.field when flag is disabled' do
          changes = { multilevel_label: 'S99.data.value', field_name: 'priority' }
          result = condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', changes, :priority)
          expect(result).not_to eq('S99.data.value')
        end

        it 'should fall through to else block when subflow pattern present but flag disabled' do
          changes = { multilevel_label: 'S5.custom_field', field_name: 'status' }
          result = condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', changes, :status)
          expect(result).not_to eq('S5.custom_field')
          expect(result).to include('.')
        end
      end
    end

    context 'when field label resolution fails' do
      it 'falls back to Deleted field for unknown ticket fields' do
        result = condition_nodes_transformer.send(:get_label_changes, 'Ticket fields', {}, :unknown_deleted_ticket_field)
        expect(result).to eq('Ticket fields.Deleted field')
      end

      it 'falls back to Deleted field for unknown non-ticket fields' do
        result = condition_nodes_transformer.send(:get_label_changes, 'Problem fields', {}, :unknown_deleted_problem_field)
        expect(result).to eq('Problem fields.Deleted field')
      end
    end
  end

  describe '#get_ticket_labels' do
    let(:condition_nodes_transformer) { Class.new { include ActivitiesLog::Transformers::Modules::ConditionNodesTransformer }.new }

    it 'returns translated wf_department_head label and not raw i18n key' do
      label = condition_nodes_transformer.send(:get_ticket_labels, :wf_department_head)
      expect(label).not_to eq('itil.departments.department_head')
      expect(label).not_to eq('itil.departments.department_head_msp')
    end

    context 'when MSP is enabled' do
      before { allow(Account.current).to receive(:msp_enabled?).and_return(true) }

      it 'returns department_head_msp translation for wf_department_head' do
        label = condition_nodes_transformer.send(:get_ticket_labels, :wf_department_head)
        expect(label).to eq(I18n.t('itil.departments.department_head_msp'))
      end
    end

    context 'when MSP is disabled' do
      before { allow(Account.current).to receive(:msp_enabled?).and_return(false) }

      it 'returns department_head translation for wf_department_head' do
        label = condition_nodes_transformer.send(:get_ticket_labels, :wf_department_head)
        expect(label).to eq(I18n.t('itil.departments.department_head'))
      end
    end
  end

  context 'when reader node is part of workflow' do
    before(:each) do
      @changes = {'actor': {'id':12345, 'name':'TESTAgent1', 'type':0},
                          'timestamp':1626428047111,
                          'object':{'type':'workflow', 'module_type':'ticket', 'id':410, 'module_id':1},
                          'account_id':'1591866802',
                          'content':{'system_changes':[],
                                     'changes':{},
                                     'properties':
                                       {
                                         'node_name':'workflow condition',
                                         'additional_config':nil,
                                         'wf_node':20001,
                                         'prev_node':{},
                                         'next_node':{},
                                         'module_type':'ticket',
                                         'workflow_id':410,
                                         'wf_node_id':668,
                                         'wf_event_id':456,
                                         'module_id':1
                                       },
                                     'actor_name':'TESTAgent1',
                                     'type':'workflow_condition'},
                          'action':'workflow_condition_create'}
    end
    it 'should not return linkage for condition node on create if reader node comes before condition node' do
      changes = @changes.deep_dup
      changes[:content][:changes] = {
        "1_from_email": {
          "multilevel_key": 'Ticket fields',
          "multilevel_label": 'Ticket Fields.From Email',
          "operator": [
            nil,
            'is'
          ],
          "value": {
            "new": 'andrea@freshservice.com',
            "old": nil
          }
        },
        "match": [
          nil,
          'any'
        ],
        "name": [
          nil,
          'Ticket fields.from email andrea@freshservice.com andrea@freshservice.com'
        ]
      }
      changes[:content][:properties][:prev_node] = {
        "id": 60001,
        "name": 'Read from assets',
        "node_type": 'reader'
      }
      result = workflow_condition_create(changes)
      expect(result[:sub_contents]).to eq(['Set Match any of these conditions', 'Added "Ticket fields.From Email is" : "andrea@freshservice.com"', 'Added label "Ticket fields.from email andrea@freshservice.com andrea@freshservice.com"'])
    end

    it 'should return linkage for condition node on destroy if any node other than reader comes before condition node' do
      changes = @changes.deep_dup
      changes[:content][:changes] = {
        "1_from_email": {
          "multilevel_key": 'Ticket fields',
          "multilevel_label": 'Ticket Fields.From Email',
          "operator": [
            nil,
            'is'
          ],
          "value": {
            "new": 'andrea@freshservice.com',
            "old": nil
          }
        },
        "match": [
          nil,
          'any'
        ],
        "name": [
          nil,
          'Ticket fields.from email andrea@freshservice.com andrea@freshservice.com '
        ]
      }
      changes[:content][:properties][:prev_node] = {
        "id": 20004,
        "linked_to": 1,
        "name": 'Ticket fields.from email andrea@freshservice.com andrea@freshservice.com ',
        "node_type": 'condition'
      }
      result = workflow_condition_destroy(changes)
      expect(result[:content]).to eq(['deleted condition "workflow condition" linked to Yes branch of condition "Ticket fields.from email andrea@freshservice.com andrea@freshservice.com"'])
    end

    it 'should not return linkage for condition node on create if reader node comes after condition node in the yes branch' do
      changes = @changes.deep_dup
      changes[:content][:changes] = {
        "1_from_email": {
          "multilevel_key": 'Ticket fields',
          "multilevel_label": 'Ticket Fields.From Email',
          "operator": [
            nil,
            'is'
          ],
          "value": {
            "new": 'andrea@freshservice.com',
            "old": nil
          }
        },
        "match": [
          nil,
          'any'
        ],
        "name": [
          nil,
          'Ticket fields.from email andrea@freshservice.com andrea@freshservice.com '
        ]
      }
      changes[:content][:properties][:next_node] = {
        "id": 60002,
        "name": 'Read from assets',
        "node_type": 'reader'
      }
      result = workflow_condition_create(changes)
      expect(result[:sub_contents]).to eq(['Set Match any of these conditions', 'Added "Ticket fields.From Email is" : "andrea@freshservice.com"', 'Added label "Ticket fields.from email andrea@freshservice.com andrea@freshservice.com "'])
    end

    it 'should return linkage for condition node on create if any other node except reader node comes after condition node in the yes branch' do
      changes = @changes.deep_dup
      changes[:content][:changes] = {
        "1_from_email": {
          "multilevel_key": 'Ticket fields',
          "multilevel_label": 'Ticket Fields.From Email',
          "operator": [
            nil,
            'is'
          ],
          "value": {
            "new": 'andrea@freshservice.com',
            "old": nil
          }
        },
        "match": [
          nil,
          'any'
        ],
        "name": [
          nil,
          'Ticket fields.from email andrea@freshservice.com andrea@freshservice.com '
        ]
      }
      changes[:content][:properties][:next_node] = {
        "id": 20004,
        "linked_to": 1,
        "name": 'Ticket fields.from email andrea@freshservice.com andrea@freshservice.com ',
        "node_type": 'condition'
      }
      result = workflow_condition_create(changes)
      expect(result[:sub_contents]).to eq(['Set Match any of these conditions', 'Added "Ticket fields.From Email is" : "andrea@freshservice.com"', 'Added label "Ticket fields.from email andrea@freshservice.com andrea@freshservice.com "', 'Yes branch of this condition points to condition "Ticket fields.from email andrea@freshservice.com andrea@freshservice.com"'])
    end

    it 'should return linkage for condition node on destroy if any node other than reader node comes after condition node in the yes branch' do
      changes = @changes.deep_dup
      changes[:content][:changes] = {
        "1_from_email": {
          "multilevel_key": 'Ticket fields',
          "multilevel_label": 'Ticket Fields.From Email',
          "operator": [
            nil,
            'is'
          ],
          "value": {
            "new": 'andrea@freshservice.com',
            "old": nil
          }
        },
        "match": [
          nil,
          'any'
        ],
        "name": [
          nil,
          'Ticket fields.from email andrea@freshservice.com andrea@freshservice.com'
        ]
      }
      changes[:content][:properties][:next_node] = {
        "id": 20004,
        "linked_to": 1,
        "name": 'Ticket fields.from email andrea@freshservice.com andrea@freshservice.com ',
        "node_type": 'condition'
      }
      changes[:content][:properties][:prev_node] = {
        "id": 20004,
        "linked_to": 1,
        "name": 'Ticket fields.to email andrea@freshservice.com andrea@freshservice.com ',
        "node_type": 'condition'
      }
      result = workflow_condition_destroy(changes)
      compare = {content: ['deleted condition "workflow condition" linked to Yes branch of condition "Ticket fields.to email andrea@freshservice.com andrea@freshservice.com"'], sub_contents: ['Yes branch of condition "Ticket fields.to email andrea@freshservice.com andrea@freshservice.com" now links to condition "Ticket fields.from email andrea@freshservice.com andrea@freshservice.com"']}
      expect(result).to eq(compare)
    end
  end
end
