# frozen_string_literal: true
require 'spec_helper'

describe ActivitiesLog::Transformers::Modules::ActionNodesTransformer do
  setup :activate_authlogic
  include ActivitiesLog::Transformers::Modules::ActionNodesTransformer
  include ActivitiesLog::Transformers::Modules::WorkflowNodesTransformer

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  context 'action' do
    it 'should transform action create for change fields' do
      changes = {'actor':{'id':78275, 'name':'TestAgent', 'type':0}, 'timestamp':1628779643703, 'object':{'type':'workflow', 'module_type':'change', 'id':48145, 'module_id':3}, 'account_id':'603341', 'content':{'system_changes':[], 'changes':{'name':[nil, 'Set priority as Low '], 'target_type':'change', 'target':[nil, 'change'], '1_priority':{'id':[nil, '1'], 'name':[nil, 'Low']}}, 'properties':{'node_name':'Set priority as Low ', 'wf_node':1, 'module_type':'change', 'workflow_id':48145, 'wf_node_id':59246, 'module_id':3}, 'actor_name':'TestAgent', 'type':'workflow_action'}, 'action':'workflow_action_create'}
      result = workflow_action_create(changes)
      # rubocop:disable Style/StringLiterals
      compare = {content: 'added action <b>Set priority as Low</b>', sub_contents:["Set \"Perform these actions on\" : \"Change\"", "Added \"Set Priority as\" : \"Low\"", "Added label \"Set priority as Low\""]}
      expect(result).to eq(compare)
    end
  end

  context 'condition' do
    it 'should transform action create' do
      changes = {'actor':{'id':78275, 'name':'TESTAgent1', 'type':0}, 'timestamp':1628699335060.0, 'object':{'type':'workflow', 'module_type':'ticket', 'id':48143, 'module_id':1}, 'account_id':'603341', 'content':{'system_changes':[], 'changes':{'name':[nil, 'Set source as Phone '], 'target_type':'ticket', 'target':[nil, 'ticket'], '1_source':{'id':[nil, '3'], 'name':[nil, 'Phone']}}, 'properties':{'node_name':'Set source as Phone ', 'additional_config':nil, 'wf_node':40001, 'prev_node':{'id':20001, 'name':'Ticket fields.status is Pending ', 'node_type':'condition', 'linked_to':1}, 'next_node':{}, 'module_type':'ticket', 'workflow_id':48143, 'wf_node_id':150571, 'wf_event_id':59244, 'module_id':1}, 'actor_name':'TESTAgent1', 'type':'workflow_action'}, 'action':'workflow_action_create'}
      result = workflow_action_create(changes)
      # rubocop:disable Style/StringLiterals
      compare = {content:"added action <b>Set source as Phone</b>", sub_contents:["Yes branch of the condition \"Ticket fields.status is Pending\" links to this action", "Set \"Perform these actions on\" : \"Ticket\"", "Added \"Set Source as\" : \"Phone\"", "Added label \"Set source as Phone\""]}
      # rubocop:enable Style/StringLiterals
      expect(result).to eq(compare)
    end
  end
  # rubocop:disable Style/WordArray
  # rubocop:disable Style/StringLiterals
  context 'workflow actions' do
    it 'should transform action create' do
      changes = {
            'name': [ nil, 'Set priority as low ' ],
               'target': [ nil, 'ticket' ],
               '1_priority': {
                  'id': [ nil, '1' ],
                  'name': [ nil, 'Low' ]
               },
               '2_impact': {
                  'id': [ nil, '2' ],
                  'name': [ nil, 'Medium' ]
               }
          }
      changes_payload = workflow_action_payload('create', changes)
      result = workflow_action_create(changes_payload)
      compare = { content:'added action <b>Ticket is updated</b>', sub_contents: ["The  \"Set action fields\" links to this action", "Set \"Perform these actions on\" : \"Ticket\"", "Added \"Set Priority as\" : \"Low\"", "Added \"Set Impact as\" : \"Medium\"", "Added label \"Set priority as low\""]}
      expect(result).to eq(compare)
    end

    it 'should transform description action update' do
      changes = {
        'name': [nil, 'Set description '],
        'target': [nil, 'ticket'],
        '1_set_description': { operation: 'created' }
      }
      changes_payload = workflow_action_payload('update', changes)
      result = workflow_action_create(changes_payload)
      compare = { "content": "added action <b>Ticket is updated</b>", "sub_contents": ["The  \"Set action fields\" links to this action", "Set \"Perform these actions on\" : \"Ticket\"", "Added \"Set Description\"", "Added label \"Set description\""] }
      expect(result).to eq(compare)

      changes['1_set_description'.to_sym] = { operation: 'deleted' }
      changes_payload = workflow_action_payload('update', changes)
      result = workflow_action_create(changes_payload)
      compare = { "content": "added action <b>Ticket is updated</b>", "sub_contents": ["The  \"Set action fields\" links to this action", "Deleted \"Set Description\""] }
      expect(result).to eq(compare)
    end

    it 'should transform action update' do
      changes = {
            'name': [ 'Set priority as low', 'Set impact as low ' ],
            '2_impact': {
              'id': [ '2', '1' ],
              'name': [ 'Medium', 'Low' ]
            },
            '7_category': {
              'value': ['Printer', 'Phone']
            },
            '27_custom_drop_down': {
              'field_name': 'custom_drop_down',
              'value': [ 'first choice', 'Second Choice' ]
            }
          }
      changes_payload = workflow_action_payload('update', changes)
      result = workflow_action_update(changes_payload)
      compare = { content: "changed action <b>Ticket is updated</b>", sub_contents: ["Modified \"Set Impact as\" from \"Medium\" to \"Low\"", "Modified \"Set  as\" from \"Printer\" to \"Phone\"", "Modified \"Set custom_drop_down as\" from \"first choice\" to \"Second Choice\"", "Changed label from \"Set priority as low\" to \"Set impact as low\""]}
      expect(result).to eq(compare)
    end

    it 'should transform due_by data when action node is create' do
      changes = {
        'name': [ nil, 'Set priority as low ' ],
           'target': [ nil, 'ticket' ],
           '1_due_by': [ nil, '17 Mar, 2022' ]
      }
      changes_payload = workflow_action_payload('update', changes)
      result = workflow_action_create(changes_payload)
      compare = {
        content: "added action <b>Ticket is updated</b>",
        sub_contents: ["The  \"Set action fields\" links to this action", "Set \"Perform these actions on\" : \"Ticket\"", "Added \"Set Due Date as\" : \"17 Mar, 2022\"", "Added label \"Set priority as low\""]
      }
      expect(result).to eq(compare)
    end
  end

  context 'send email_to v3 changes' do

    it 'should transform send_email_to update action' do
      changes = {
        'name':[nil, 'Send email to users'],
        'target_type':'ticket', 'target':[nil, 'ticket'],
        '1_send_email_to':{ 'email_to': [nil, 'testagent@mail.com'], 'email_cc': [nil, 'testagent@mail.com']}
      }
      changes_payload = workflow_action_payload('create', changes)
      compare = {
        content: "added action <b>Ticket is updated</b>",
        sub_contents: ["The  \"Set action fields\" links to this action", "Set \"Perform these actions on\" : \"Ticket\"", "Added \"Send Email to\" : \"testagent@mail.com\"", "Added \"Send Email cc\" : \"testagent@mail.com\"", "Added \"Send Email bcc\" : \"\"", "Added label \"Send email to users\""]
      }
      result = workflow_action_create(changes_payload)
      expect(result).to eq(compare)
    end
  end

  context 'add_a_cc changes' do

    it 'should transform add_a_cc action' do
      changes = {
        'name':[nil, 'CC to users'],
        'target_type':'ticket', 'target':[nil, 'ticket'],
        '1_add_a_cc':{ 'value': [nil, 'testagent@mail.com']}
      }
      changes_payload = workflow_action_payload('create', changes)
      result = workflow_action_create(changes_payload)
      compare = {
        content: "added action <b>Ticket is updated</b>",
        sub_contents: ["The  \"Set action fields\" links to this action", "Set \"Perform these actions on\" : \"Ticket\"", "Added \"CC to\" : \"\"", "Added label \"CC to users\""]
      }
      expect(result).to eq(compare)
    end

    it 'should transform add_a_cc action when flag is enabled' do
      allow_any_instance_of(Account).to receive(:er_wf_cc_to?).and_return(true)
      changes = {
        'name':[nil, 'CC to users'],
        'target_type':'ticket', 'target':[nil, 'ticket'],
        '1_add_a_cc':{ 'external_emails': [nil, 'testagent@mail.com']}
      }
      changes_payload = workflow_action_payload('create', changes)
      result = workflow_action_create(changes_payload)
      compare = {
        content: "added action <b>Ticket is updated</b>",
        sub_contents: ["The  \"Set action fields\" links to this action", "Set \"Perform these actions on\" : \"Ticket\"", "Added \"CC to\" : \"\"", "Added label \"CC to users\""]
      }
      expect(result).to eq(compare)
    end

  end

  def workflow_action_payload(action, changes)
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
        'type': 'workflow_action',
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
      'action': 'workflow_action_#{action}',
      'account_id': '1591866594',
    }
  end

  context 'request_for_approval' do
    it 'ticket - request for approval added for first time' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      changes = {actor: {id: 6279, name: 'MK', type: 0}, timestamp: 1744201577861, object: {type: 'workflow', module_type: 'ticket', id: 8610, module_id: 1}, account_id: '1620000186', content: {system_changes: [], changes: {name: [nil, 'Request for approval '], target_type: 'ticket', target: [nil, 'ticket'], '1_send_approval_mail': {approval_group_name: [nil, 'Design group'], approval_type: [nil, '3'], mail_list: [[], ['Department Head', 'Reporting Manager']], approval_group_template: [nil, 0]}, proceed_when: [nil, 5]}, properties: {node_name: 'Request for approval ', additional_config: {type: 1}, wf_node: 40001, prev_node: {id: 1, name: 'Service request is raised ', node_type: 'event'}, next_node: {}, module_type: 'ticket', workflow_id: 8610, wf_node_id: 22320, wf_event_id: 1000164, module_id: 1, workspace_id: 497}, actor_name: 'MK', type: 'workflow_action'}, action: 'workflow_action_create'}
      result = workflow_action_create(changes)
      expect(result[:sub_contents]).to eq(["The event \"Service request is raised\" links to this action", "Set \"Perform these actions on\" : \"Ticket\"", "Set \"Execute this workflow when\" : \"Ticket approval status is Approved\"", "Added \"Send Approval mail to\" : \"Department Head, Reporting Manager\". Added \"To be approved by\" : \"Majority\". Added \"Name of approval group\" : \"Design group\". Set \"Email template\" : \"default\"", "Added label \"Request for approval\""])
    end

    it 'ticket - request for approval added for first time with Anyone as proceed_when' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      changes = {actor: {id: 6279, name: 'MK', type: 0}, timestamp: 1744201577861, object: {type: 'workflow', module_type: 'ticket', id: 8610, module_id: 1}, account_id: '1620000186', content: {system_changes: [], changes: {name: [nil, 'Request for approval '], target_type: 'ticket', target: [nil, 'ticket'], '1_send_approval_mail': {approval_group_name: [nil, 'Design group'], approval_type: [nil, '3'], mail_list: [[], ['Department Head', 'Reporting Manager']]}, proceed_when: [nil, 2]}, properties: {node_name: 'Request for approval ', additional_config: {type: 1}, wf_node: 40001, prev_node: {id: 1, name: 'Service request is raised ', node_type: 'event'}, next_node: {}, module_type: 'ticket', workflow_id: 8610, wf_node_id: 22320, wf_event_id: 1000164, module_id: 1, workspace_id: 497}, actor_name: 'MK', type: 'workflow_action'}, action: 'workflow_action_create'}
      result = workflow_action_create(changes)
      expect(result[:sub_contents]).to eq(["The event \"Service request is raised\" links to this action", "Set \"Perform these actions on\" : \"Ticket\"", "Set \"Execute this workflow when\" : \"Any of the above groups approve\"", "Added \"Send Approval mail to\" : \"Department Head, Reporting Manager\". Added \"To be approved by\" : \"Majority\". Added \"Name of approval group\" : \"Design group\"", "Added label \"Request for approval\""])
    end

    it 'ticket - request for approval updated - mail_list, group_name and group_type updated' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      changes = {actor: {name: 'MK', id: '6279', type: '0'}, timestamp: 1744201015648, object: {type: 'workflow', name: 'audit-logging-5', id: '8608', module_id: 1}, content: {type: 'workflow', properties: {actor: {name: 'MK'}, node_name: 'Request for approval', name: 'audit-logging-5', additional_config: {type: 1}, node_type: 'action', node_id: 22318, wf_node: 40001, id: 8608, ip_address: '182.73.13.166', module_type: 'ticket', wf_event_id: 1000162, module_id: 1, workspace_id: 497}, changes: {target_type: 'ticket', '1_send_approval_mail': { approval_group_name: ['Financial group', 'FFF Group'], approval_type:  %w[1 4], mail_list: [['devemp6 td4 <devemp6td4@yopmail.com>', 'Department Head'], ['devemp7 td4 <devemp7td4@yopmail.com>', 'Department Head']]}}}, action: 'update'}
      result = workflow_action_update(changes)
      expect(result[:sub_contents]).to eq(["Modified \"Send Approval mail to\" from \"devemp6 td4 <devemp6td4@yopmail.com>, Department Head\" to \"devemp7 td4 <devemp7td4@yopmail.com>, Department Head\". Modified \"To be approved by\" from \"Everyone\" to \"First Responder\". Modified \"Name of approval group\" from \"Financial group\" to \"FFF Group\""])
    end

    it 'ticket - request for approval updated - only group name and group type updated' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      changes = {actor: {name: 'MK', id: '6279', type: '0'}, timestamp: 1744201015648, object: {type: 'workflow', name: 'audit-logging-5', id: '8608', module_id: 1}, content: {type: 'workflow', properties: {actor: {name: 'MK'}, node_name: 'Request for approval', name: 'audit-logging-5', additional_config: {type: 1}, node_type: 'action', node_id: 22318, wf_node: 40001, id: 8608, ip_address: '182.73.13.166', module_type: 'ticket', wf_event_id: 1000162, module_id: 1, workspace_id: 497}, changes: {target_type: 'ticket', '1_send_approval_mail': { approval_group_name: ['Financial group', 'FFF Group'], approval_type:  %w[1 4]}}}, action: 'update'}
      result = workflow_action_update(changes)
      expect(result[:sub_contents]).to eq(["Modified \"To be approved by\" from \"Everyone\" to \"First Responder\". Modified \"Name of approval group\" from \"Financial group\" to \"FFF Group\""])
    end

    it 'ticket - request for approval updated - only mail_list and group type updated' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      changes = {actor: {name: 'MK', id: '6279', type: '0'}, timestamp: 1744201015648, object: {type: 'workflow', name: 'audit-logging-5', id: '8608', module_id: 1}, content: {type: 'workflow', properties: {actor: {name: 'MK'}, node_name: 'Request for approval', name: 'audit-logging-5', additional_config: {type: 1}, node_type: 'action', node_id: 22318, wf_node: 40001, id: 8608, ip_address: '182.73.13.166', module_type: 'ticket', wf_event_id: 1000162, module_id: 1, workspace_id: 497}, changes: {target_type: 'ticket', '1_send_approval_mail': {approval_type:  %w[1 4], mail_list: [['devemp6 td4 <devemp6td4@yopmail.com>', 'Department Head'], ['devemp7 td4 <devemp7td4@yopmail.com>', 'Department Head']]}}}, action: 'update'}
      result = workflow_action_update(changes)
      actual_result = ["Modified \"Send Approval mail to\" from \"devemp6 td4 <devemp6td4@yopmail.com>, Department Head\" to \"devemp7 td4 <devemp7td4@yopmail.com>, Department Head\". Modified \"To be approved by\" from \"Everyone\" to \"First Responder\""]
      expect(result[:sub_contents]).to eq(actual_result)
    end

    it 'ticket - request for approval updated - template type and group name updated' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      changes = {actor: {name: 'MK', id: '6279', type: '0'}, timestamp: 1744201015648, object: {type: 'workflow', name: 'audit-logging-5', id: '8608', module_id: 1}, content: {type: 'workflow', properties: {actor: {name: 'MK'}, node_name: 'Request for approval', name: 'audit-logging-5', additional_config: {type: 1}, node_type: 'action', node_id: 22318, wf_node: 40001, id: 8608, ip_address: '182.73.13.166', module_type: 'ticket', wf_event_id: 1000162, module_id: 1, workspace_id: 497}, changes: {target_type: 'ticket', '1_send_approval_mail': { approval_group_name: ['Financial group', 'FFF Group'], approval_group_template: [0, 1]}}}, action: 'update'}
      result = workflow_action_update(changes)
      actual_result = ["Modified \"Name of approval group\" from \"Financial group\" to \"FFF Group\". Modified \"Email template\" from \"default\" to \"custom\""]
      expect(result[:sub_contents]).to eq(actual_result)
    end

    it 'ticket - request for approval updated - mail_list and group name updated' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      changes = {actor: {name: 'MK', id: '6279', type: '0'}, timestamp: 1744201015648, object: {type: 'workflow', name: 'audit-logging-5', id: '8608', module_id: 1}, content: {type: 'workflow', properties: {actor: {name: 'MK'}, node_name: 'Request for approval', name: 'audit-logging-5', additional_config: {type: 1}, node_type: 'action', node_id: 22318, wf_node: 40001, id: 8608, ip_address: '182.73.13.166', module_type: 'ticket', wf_event_id: 1000162, module_id: 1, workspace_id: 497}, changes: {target_type: 'ticket', '1_send_approval_mail': { approval_group_name: ['Financial group', 'FFF Group'], mail_list: [['devemp6 td4 <devemp6td4@yopmail.com>', 'Department Head'], ['devemp7 td4 <devemp7td4@yopmail.com>', 'Department Head']]}}}, action: 'update'}
      result = workflow_action_update(changes)
      actual_result = ["Modified \"Send Approval mail to\" from \"devemp6 td4 <devemp6td4@yopmail.com>, Department Head\" to \"devemp7 td4 <devemp7td4@yopmail.com>, Department Head\". Modified \"Name of approval group\" from \"Financial group\" to \"FFF Group\""]
      expect(result[:sub_contents]).to eq(actual_result)
    end

    it 'ticket - request for approval updated. removed approval type' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      changes = {actor: {name: 'MK', id: '6279', type: '0'}, timestamp: 1744201015648, object: {type: 'workflow', name: 'audit-logging-5', id: '8608', module_id: 1}, content: {type: 'workflow', properties: {actor: {name: 'MK'}, node_name: 'Request for approval', name: 'audit-logging-5', additional_config: {type: 1}, node_type: 'action', node_id: 22318, wf_node: 40001, id: 8608, ip_address: '182.73.13.166', module_type: 'ticket', wf_event_id: 1000162, module_id: 1, workspace_id: 497}, changes: {target_type: 'ticket', '1_send_approval_mail': { approval_group_name: ['Financial group', 'FFF Group'], approval_type:  ['1', nil], mail_list: [['devemp6 td4 <devemp6td4@yopmail.com>', 'Department Head'], ['devemp7 td4 <devemp7td4@yopmail.com>', 'Department Head']]}}}, action: 'update'}
      result = workflow_action_update(changes)
      actual_result = ["Modified \"Send Approval mail to\" from \"devemp6 td4 <devemp6td4@yopmail.com>, Department Head\" to \"devemp7 td4 <devemp7td4@yopmail.com>, Department Head\". Deleted \"To be approved by\" : \"Everyone\". Modified \"Name of approval group\" from \"Financial group\" to \"FFF Group\""]
      expect(result[:sub_contents]).to eq(actual_result)
    end

    it 'change - request for approval added for first time' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      changes = {actor: {id: 6279, name: 'MK', type: 0}, timestamp: 1744201747234, object: {type: 'workflow', module_type: 'change', id: 8611, module_id: 3}, account_id: '1620000186', content: {system_changes: [], changes: {name: [nil, 'Request for approval '], target_type: 'change', target: [nil, 'change'], '1_send_approval_mail': {approval_group_name: [nil, 'Change Req Group'], approval_type: [nil, '3'], mail_list: [nil, {cab_id: [], user_ids: [0, -3], user_list: []}], approval_group_template: [nil, 0]}, proceed_when: [nil, 5]}, properties: {node_name: 'Request for approval ', additional_config: {type: 1}, wf_node: 40001, prev_node: {id: 1, name: 'Change is created ', node_type: 'event'}, next_node: {}, module_type: 'change', workflow_id: 8611, wf_node_id: 22321, wf_event_id: 1000165, module_id: 3, workspace_id: 497}, actor_name: 'MK', type: 'workflow_action'}, action: 'workflow_action_create'}
      result = workflow_action_create(changes)
      expect(result[:sub_contents]).to eq(["The event \"Change is created\" links to this action", "Set \"Perform these actions on\" : \"Change\"", "Set \"Execute this workflow when\" : \"Change approval status is Approved\"", "Added \"Send Approval mail to\" : \"\". Added \"To be approved by\" : \"Majority\". Added \"Name of approval group\" : \"Change Req Group\". Set \"Email template\" : \"default\"", "Added label \"Request for approval\""])
    end

    it 'removed a send_approval_email config' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      changes = {actor: {name: 'MK', id: '6279', type: '0'}, timestamp: 1744178935244, object: {type: 'workflow', name: 'audit-logging-5', id: '8608', module_id: 1}, content: {type: 'workflow', properties: {actor: {name: 'MK'}, node_name: 'Request for approval ', name: 'audit-logging-5', additional_config: {type: 1}, node_type: 'action', node_id: 22318, wf_node: 40001, id: 8608, ip_address: '14.98.113.242', module_type: 'ticket', wf_event_id: 1000162, module_id: 1, workspace_id: 497}, changes: {target_type: 'ticket', '1_send_approval_mail': {approval_group_name: ['DELETION GROUP', nil], approval_type: ['1', nil], mail_list: [['Department Head', 'Reporting Manager'], []]}}}, action: 'update'}
      result = workflow_action_update(changes)
      expect(result[:sub_contents]).to eq(["Deleted \"Send Approval mail to\" : \"Department Head, Reporting Manager\""])
    end

    it 'ticket - add approval chain rule' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      changes = {actor: {name: 'MK', id: '6279', type: '0'}, timestamp: 1744207681270.0, object: {type: 'workflow', name: 'audit-logging-5', id: '8608', module_id: 1}, content: {type: 'workflow', properties: {actor: {name: 'MK'}, node_name: 'Request for approval ', name: 'audit-logging-5', additional_config: {type: 1}, node_type: 'action', node_id: 22318, wf_node: 40001, id: 8608, ip_address: '182.73.13.166', module_type: 'ticket', wf_event_id: 1000162, module_id: 1, workspace_id: 497}, changes: {target_type: 'ticket', '1_approval_chain_rule': [nil, '1']}}, action: 'update'}
      result = workflow_action_update(changes)
      expect(result[:sub_contents]).to eq(["Added \"Set approval chain rule as\" : \"All groups approve\""])
    end
  end

  context 'send_approval_mail' do
    it 'ticket send_approval_mail action' do
      changes = {actor: {name: 'MK', id: '6304', type: '0'}, timestamp: 1744472684050.0, object: {type: 'workflow', name: 'WF1', id: '8569', module_id: 1}, content: {type: 'workflow', properties: {actor: {name: 'MK'}, node_name: 'Send approval mail to mk', name: 'WF1', additional_config: {type: 1}, node_type: 'action', node_id: 22192, wf_node: 40001, id: 8569, ip_address: '13.233.52.98', module_type: 'ticket', wf_event_id: 1000076, module_id: 1, workspace_id: 503}, changes: {target_type: 'ticket', '1_send_approval_mail': {approver_list: ['Department Head', 'Reporting Manager'], approval_type:  %w[1 2] }}}, action: 'update'}
      result = workflow_action_update(changes)
      actual_result = ["Changed \"To be approved by\" from \"Everyone\" to \"Any one\" for \"Send Approval mail to\" : \"Department Head, Reporting Manager\""]
      expect(result[:sub_contents]).to eq(actual_result)
    end

    it 'ticket send_approval_mail action' do
      changes = {actor: {name: 'MK', id: '6304', type: '0'}, timestamp: 1744520910208, object: {type: 'workflow', name: 'change-created', id: '8613', module_id: 3}, content: {type: 'workflow', properties: {actor: {name: 'MK'}, node_name: 'Send approval mail to reporting manager ', name: 'change-created', additional_config: {type: 1}, node_type: 'action', node_id: 22323, wf_node: 40001, id: 8613, ip_address: '13.233.52.98', module_type: 'change', wf_event_id: 1000167, module_id: 3, workspace_id: 503}, changes: {target_type: 'change', '1_send_approval_mail': {mail_list: [nil, {cab_id: [], user_ids: ['0'], user_list: ['Department Head']}]}}}, action: 'update'}
      result = workflow_action_update(changes)
      actual_result = ["Added \"Send Approval mail to\" : \"Department Head\""]
      expect(result[:sub_contents]).to eq(actual_result)
    end
  end

  describe '#get_custom_field_changes' do
    let(:test_instance) { Object.new.extend(ActivitiesLog::Transformers::Modules::ActionNodesTransformer) }
    let(:key) { :custom_dropdown }

    before do
      test_instance.instance_variable_set('@humanized_changes', { sub_contents: [] })
    end

    context 'when field_deleted is present' do
      let(:action_change) { { field_name: 'Priority Field', field_deleted: true, value: ['old', 'new'] } }

      it 'returns early with field deleted message and does not process other logic' do
        allow(test_instance).to receive(:action_trans).with('node.destroy.custom_field', { label: 'Priority Field' }).and_return('Removed "Priority Field"')
        expect(test_instance).not_to receive(:get_custom_label)
        expect(test_instance).not_to receive(:get_humanized_changes)

        result = test_instance.get_custom_field_changes(action_change, key)

        expect(test_instance.instance_variable_get('@humanized_changes')[:sub_contents]).to eq(['Removed "Priority Field"'])
        expect(result).to eq(['Removed "Priority Field"'])
      end

      it 'handles field_deleted with different field names' do
        action_change[:field_name] = 'Status Field'
        allow(test_instance).to receive(:action_trans).with('node.destroy.custom_field', { label: 'Status Field' }).and_return('Removed "Status Field"')

        test_instance.get_custom_field_changes(action_change, key)

        expect(test_instance.instance_variable_get('@humanized_changes')[:sub_contents]).to eq(['Removed "Status Field"'])
      end

      it 'handles field_deleted with nil field_name' do
        action_change[:field_name] = nil
        allow(test_instance).to receive(:action_trans).with('node.destroy.custom_field', { label: nil }).and_return('Removed custom field')

        test_instance.get_custom_field_changes(action_change, key)

        expect(test_instance.instance_variable_get('@humanized_changes')[:sub_contents]).to eq(['Removed custom field'])
      end

      it 'works with different field_deleted truthy values' do
        action_change[:field_deleted] = 'yes'  # String instead of boolean
        allow(test_instance).to receive(:action_trans).with('node.destroy.custom_field', { label: 'Priority Field' }).and_return('Removed "Priority Field"')

        test_instance.get_custom_field_changes(action_change, key)

        expect(test_instance.instance_variable_get('@humanized_changes')[:sub_contents]).to eq(['Removed "Priority Field"'])
      end

      it 'appends to existing sub_contents' do
        test_instance.instance_variable_set('@humanized_changes', { sub_contents: ['Previous action'] })
        allow(test_instance).to receive(:action_trans).with('node.destroy.custom_field', { label: 'Priority Field' }).and_return('Removed "Priority Field"')

        test_instance.get_custom_field_changes(action_change, key)

        expect(test_instance.instance_variable_get('@humanized_changes')[:sub_contents]).to eq(['Previous action', 'Removed "Priority Field"'])
      end

      it 'handles different custom field types in field_name' do
        test_cases = [
          { field_name: 'Custom Dropdown Field', expected: 'Removed "Custom Dropdown Field"' },
          { field_name: 'Custom Text Field', expected: 'Removed "Custom Text Field"' },
          { field_name: 'Custom Date Field', expected: 'Removed "Custom Date Field"' }
        ]

        test_cases.each do |test_case|
          test_instance.instance_variable_set('@humanized_changes', { sub_contents: [] })
          action_change[:field_name] = test_case[:field_name]
          allow(test_instance).to receive(:action_trans).with('node.destroy.custom_field', { label: test_case[:field_name] }).and_return(test_case[:expected])

          test_instance.get_custom_field_changes(action_change, key)

          expect(test_instance.instance_variable_get('@humanized_changes')[:sub_contents]).to eq([test_case[:expected]])
        end
      end
    end

    context 'when field_deleted is not present' do
      let(:action_change) { { field_name: 'Priority Field', value: ['Low', 'High'] } }

      it 'does not return early and processes normal field change logic' do
        allow(test_instance).to receive(:get_custom_label).and_return('Priority')
        allow(test_instance).to receive(:get_humanized_changes)
        expect(test_instance).not_to receive(:action_trans).with('node.destroy.custom_field', anything)

        test_instance.get_custom_field_changes(action_change, key)

        expect(test_instance).to have_received(:get_custom_label)
        expect(test_instance).to have_received(:get_humanized_changes)
      end

      it 'does not return early when field_deleted is false' do
        action_change[:field_deleted] = false
        allow(test_instance).to receive(:get_custom_label).and_return('Priority')
        allow(test_instance).to receive(:get_humanized_changes)
        expect(test_instance).not_to receive(:action_trans).with('node.destroy.custom_field', anything)

        test_instance.get_custom_field_changes(action_change, key)

        expect(test_instance).to have_received(:get_custom_label)
      end

      it 'does not return early when field_deleted is nil' do
        action_change[:field_deleted] = nil
        allow(test_instance).to receive(:get_custom_label).and_return('Priority')
        allow(test_instance).to receive(:get_humanized_changes)
        expect(test_instance).not_to receive(:action_trans).with('node.destroy.custom_field', anything)

        test_instance.get_custom_field_changes(action_change, key)

        expect(test_instance).to have_received(:get_custom_label)
      end
    end

    context 'integration with action_trans method' do
      let(:action_change) { { field_name: 'Category Field', field_deleted: true } }

      it 'calls action_trans with correct translation key and parameters' do
        expect(test_instance).to receive(:action_trans).with('node.destroy.custom_field', { label: 'Category Field' }).and_call_original
        allow(I18n).to receive(:t).with('audit_log.workflow.action.node.destroy.custom_field', label: 'Category Field').and_return('Removed "Category Field"')

        test_instance.get_custom_field_changes(action_change, key)

        expect(test_instance.instance_variable_get('@humanized_changes')[:sub_contents]).to eq(['Removed "Category Field"'])
      end
    end

    context 'with different key types' do
      let(:action_change) { { field_name: 'Checkbox Field', field_deleted: true } }

      it 'works regardless of the key parameter when field is deleted' do
        keys_to_test = [:custom_checkbox, :custom_text, :custom_dropdown, :custom_lookup]

        keys_to_test.each do |test_key|
          test_instance.instance_variable_set('@humanized_changes', { sub_contents: [] })
          allow(test_instance).to receive(:action_trans).with('node.destroy.custom_field', { label: 'Checkbox Field' }).and_return('Removed "Checkbox Field"')

          test_instance.get_custom_field_changes(action_change, test_key)

          expect(test_instance.instance_variable_get('@humanized_changes')[:sub_contents]).to eq(['Removed "Checkbox Field"'])
        end
      end
    end
  end
end
