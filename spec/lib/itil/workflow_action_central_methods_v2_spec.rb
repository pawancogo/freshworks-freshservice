# frozen_string_literal: false
require 'spec_helper'

# Reader audit: compare_field_values + reader sanitize share one code path across many workflow actions (see TestRail suite).
READER_AUDIT_MANAGEMENT_TC_IDS = %w[
  61822638 61822639 61822640 61822641 61822642 61822643 61822644 61822645 61822646 61822647 61822648 61822649
  61822650 61822651 61822652 61822653 61822654 61822655 61822656 61822657 61822658 61822659 61822660
  61822662 61822663 61822664 61822665 61822666
  61822669 61822670 61822671 61822672
  61822674 61822675 61822676 61822677 61822678 61822679 61822680 61822681 61822682 61822683 61822684 61822685 61822686
  61822687 61822688 61822689 61822690 61822691 61822692 61822693 61822694 61822695 61822696 61822697 61822698 61822699 61822700
  61822701 61822702 61822703 61822704 61822705
  61822707 61822708 61822709 61822710 61822711 61822712 61822713 61822714 61822715 61822716 61822717 61822718
  61822719 61822720 61822721 61822722 61822723 61822724 61822725 61822726 61822727 61822728 61822729 61822730
  61822731 61822732 61822733 61822734 61822735 61822736 61822737 61822738 61822739 61822740
].freeze

describe Itil::WorkflowActionCentralMethods, type: :unit do
  setup :activate_authlogic
  include TicketHelper
  include Itil::WorkflowActionCentralMethods
  include Itil::WorkflowNodeCentralMethods
  include Itil::ItilModuleHelper
  include Itil::ChangeHelper
  include Itil::BoLegoHelper
  include WorkspaceHelper

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  before_all do
    @lf_user_field = create_ticket_lookup_field
    @msf_user_field = create_multi_lookup_field
    @lf_agent_field = create_ticket_lookup_field({data_source: 2})
    @change_lookup_field = create_change_lookup_field
    @change_msf_field = create_change_multi_lookup_field
    @user = add_test_agent
    Account.current.clear_er_wf_approval_group_ui_migration!
  end

  def account
    Account.current
  end

  context 'Action' do
    it 'compares reader-sourced priority actions for audit changes' do
      allow(Account.current).to receive(:er_subflow_list?).and_return(false)
      @module_type = :ticket
      reader_row = { id: 'R1', value: 'R1.priority', name: 'R1 · Priority', parent: 'reader' }
      old_a = { name: 'priority', value: '1', parent_type: 'reader', readers: [reader_row] }
      new_a = { name: 'priority', value: '2', parent_type: 'reader', readers: [reader_row] }
      result = compare_field_values(old_a, new_a, 1)
      expect(result['1_priority'][:id]).to eq(%w[1 2])
    end

    it 'compare_field_values applies the same reader-sourced dropdown audit path across action names', testID: READER_AUDIT_MANAGEMENT_TC_IDS do
      allow(Account.current).to receive(:er_subflow_list?).and_return(false)
      @module_type = :ticket
      reader_row = { id: 'R1', value: 'R1.field', name: 'R1 · Field', parent: 'reader' }
      %i[priority impact urgency ticket_type].each do |action_name|
        old_a = { name: action_name, value: '1', parent_type: 'reader', readers: [reader_row] }
        new_a = { name: action_name, value: '2', parent_type: 'reader', readers: [reader_row] }
        r = compare_field_values(old_a, new_a, 1)
        expect(r).to be_present, "expected changes for #{action_name}"
        expect(r.values.first).to be_present
      end
    end

    it 'resolves reader labels in send_email_to_agent for audit changes', testID: %w[61822637] do
      allow(Account.current).to receive(:er_subflow_list?).and_return(false)
      @module_type = :ticket
      old_a = {
        name: 'send_email_to_agent',
        email_to: 'R1.agent',
        parent_type: 'reader',
        readers: [{ id: 'R1', value: 'R1.agent', name: 'Primary agent', parent: 'reader' }]
      }
      new_a = {
        name: 'send_email_to_agent',
        email_to: 'R2.agent',
        parent_type: 'reader',
        readers: [{ id: 'R2', value: 'R2.agent', name: 'Secondary agent', parent: 'reader' }]
      }
      result = compare_field_values(old_a, new_a, 1)
      expect(result['1_send_email_to_agent'][:name]).to eq([['Primary agent'], ['Secondary agent']])
    end

    it 'resolves reader labels in send_email_to_agent when subflow list is enabled (subflow + email audit path)', testID: %w[61822706] do
      allow(Account.current).to receive(:er_subflow_list?).and_return(true)
      @module_type = :ticket
      old_a = {
        name: 'send_email_to_agent',
        email_to: 'R1.agent',
        parent_type: 'reader',
        readers: [{ id: 'R1', value: 'R1.agent', name: 'Primary agent', parent: 'reader' }]
      }
      new_a = {
        name: 'send_email_to_agent',
        email_to: 'R2.agent',
        parent_type: 'reader',
        readers: [{ id: 'R2', value: 'R2.agent', name: 'Secondary agent', parent: 'reader' }]
      }
      result = compare_field_values(old_a, new_a, 1)
      expect(result['1_send_email_to_agent'][:name]).to eq([['Primary agent'], ['Secondary agent']])
    end

    it 'resolves reader labels in send_email_to_group on a workflow action node (no parent_type reader) for audit changes', testID: %w[61822637] do
      allow(Account.current).to receive(:er_subflow_list?).and_return(false)
      @module_type = :ticket
      reader_row = { id: 'R1', value: 'agent_group', name: 'R1.Agent Group', type: 'group' }
      new_a = {
        name: 'send_email_to_group',
        email_to: 'R1',
        email_subject: '',
        email_body: '',
        readers: [reader_row]
      }
      result = compare_field_values({}, new_a, 1)
      expect(result['1_send_email_to_group'][:id]).to eq([nil, 'R1.Agent Group'])
      expect(result['1_send_email_to_group'][:name]).to eq([[], ['R1.Agent Group']])
    end
  end

  context 'Subflow and Input Data Handling' do
    let(:mock_workflow) { double('workflow') }
    let(:mock_nodes) { double('nodes') }
    let(:mock_subflows) { double('subflows') }
    let(:mock_subflow_node) { double('subflow_node') }
    let(:mock_node_mapping) { double('node_mapping') }
    let(:mock_subflow_workflow) { double('subflow_workflow') }
    let(:mock_subflow_defs) { double('subflow_defs') }
    let(:mock_subflow_def) { double('subflow_def') }

    before do
      @module_type = :ticket
      allow(self).to receive(:workflow).and_return(mock_workflow)
    end

    describe '#get_sanitized_action_value' do
      context 'when action is not set_nested_fields' do
        it 'returns multilevel_label' do
          action = { name: 'some_action', multilevel_label: 'Test Label' }
          result = get_sanitized_action_value(action)
          expect(result).to eq('Test Label')
        end
      end

      context 'when action is set_nested_fields with subflow parent_type' do
        it 'returns formatted label from subflow output_data' do
          action = {
            name: 'set_nested_fields',
            parent_type: 'subflow',
            parent_value: 'S1',
            value: 'field_key.nested',
            multilevel_key: 'Subflow Fields'
          }

          output_data = [{ key: 'field_key', label: 'Field Label' }]

          allow(mock_workflow).to receive(:nodes).and_return(mock_nodes)
          allow(mock_nodes).to receive(:subflows).and_return(mock_subflows)
          allow(mock_subflows).to receive(:find_by).with(wf_node: 'S1').and_return(mock_subflow_node)
          allow(mock_subflow_node).to receive(:node_mapping).and_return(mock_node_mapping)
          allow(mock_node_mapping).to receive(:workflow).and_return(mock_subflow_workflow)
          allow(mock_subflow_workflow).to receive(:subflow_defs).and_return(mock_subflow_defs)
          allow(mock_subflow_defs).to receive(:first).and_return(mock_subflow_def)
          allow(mock_subflow_def).to receive(:output_data).and_return(output_data)

          result = get_sanitized_action_value(action)
          expect(result).to eq('Subflow Fields.Field Label')
        end
      end

      context 'when action is set_nested_fields with input parent_type' do
        it 'returns formatted label from workflow input_data' do
          action = {
            name: 'set_nested_fields',
            parent_type: 'input',
            value: 'input_field.nested',
            multilevel_key: 'Input Fields'
          }

          input_data = [{ key: 'input_field', label: 'Input Field Label' }]

          allow(mock_workflow).to receive(:subflow_defs).and_return(mock_subflow_defs)
          allow(mock_subflow_defs).to receive(:first).and_return(mock_subflow_def)
          allow(mock_subflow_def).to receive(:input_data).and_return(input_data)

          result = get_sanitized_action_value(action)
          expect(result).to eq('Input Fields.Input Field Label')
        end
      end
    end

    describe '#sanitize_params_for_email_based_actions' do
      context 'when action is send_email_to' do
        it 'processes readers with INPUT_DATA and updates user list' do
          action = {
            name: 'send_email_to',
            email_to: { user: ['Input Data', '123'] },
            readers: [
              { id: 'Input Data', fieldName: 'email_to', name: 'Requester Email' }
            ]
          }

          sanitize_params_for_email_based_actions(action)

          expect(action[:email_to][:user]).to include('Requester Email')
          expect(action[:email_to][:user]).not_to include('Input Data')
        end

        it 'processes readers with SUBFLOW_LABEL_REGEX pattern' do
          action = {
            name: 'send_email_to',
            email_to: { user: %w[S1 456] },
            readers: [
              { id: 'S1', fieldName: 'email_to', name: 'Subflow Output Email' }
            ]
          }

          sanitize_params_for_email_based_actions(action)

          expect(action[:email_to][:user]).to include('Subflow Output Email')
          expect(action[:email_to][:user]).not_to include('S1')
        end

        it 'handles multiple readers for same field' do
          action = {
            name: 'send_email_to',
            email_to: { user: ['Input Data', 'S2'] },
            readers: [
              { id: 'Input Data', fieldName: 'email_to', name: 'Requester' },
              { id: 'S2', fieldName: 'email_to', name: 'Approver' }
            ]
          }

          sanitize_params_for_email_based_actions(action)

          expect(action[:email_to][:user]).to include('Requester')
          expect(action[:email_to][:user]).to include('Approver')
        end

        it 'skips readers that do not match INPUT_DATA or SUBFLOW_LABEL_REGEX' do
          action = {
            name: 'send_email_to',
            email_to: { user: %w[123 456] },
            readers: [
              { id: '123', fieldName: 'email_to', name: 'Regular User' }
            ]
          }

          original_users = action[:email_to][:user].dup
          sanitize_params_for_email_based_actions(action)

          expect(action[:email_to][:user]).to eq(original_users)
        end

        it 'does not duplicate labels when reader tokens are merged into To/CC/BCC user lists' do
          ag = 'R1.Agent Group'
          action = {
            name: 'send_email_to',
            email_to: { user: ['-6', ag] },
            email_cc: { user: ['-3', ag] },
            email_bcc: { user: ['-9', ag] },
            readers: [
              { id: 'R1', value: ag, name: 'Agent Group (reader)', fieldName: 'email_to', parent: 'reader' },
              { id: 'R1', value: ag, name: 'Agent Group (reader)', fieldName: 'email_cc', parent: 'reader' },
              { id: 'R1', value: ag, name: 'Agent Group (reader)', fieldName: 'email_bcc', parent: 'reader' }
            ]
          }

          sanitize_params_for_email_based_actions(action)

          expect(action[:email_to][:user].tally['Agent Group (reader)']).to eq(1)
          expect(action[:email_cc][:user].tally['Agent Group (reader)']).to eq(1)
          expect(action[:email_bcc][:user].tally['Agent Group (reader)']).to eq(1)
          expect(action[:email_to][:user]).not_to include(ag)
        end

        it 'preserves liquid external_emails tokens during sanitize (no false reader match)' do
          liquid = '{{R1.bo_created_by_email}}'
          action = {
            name: 'send_email_to',
            email_cc: { user: %w[0], external_emails: liquid, rg_list: [], sr_lookup_fields: {}, ag_list: [], lookup_data: [] },
            email_to: { user: [], rg_list: [], sr_lookup_fields: {}, external_emails: [], ag_list: [], lookup_data: [] },
            email_bcc: { user: [], rg_list: [], sr_lookup_fields: {}, external_emails: [], ag_list: [], lookup_data: [] },
            readers: [
              { id: 'R1', value: 'approver', name: 'R1.Approver', fieldName: 'email_cc' }
            ]
          }
          sanitize_params_for_email_based_actions(action)
          expect(action[:email_cc][:external_emails]).to eq(liquid)
        end
      end

      context 'when action is send_email_to_agent' do
        it 'replaces INPUT_DATA with reader name' do
          action = {
            name: 'send_email_to_agent',
            email_to: 'Input Data',
            readers: [{ name: 'Agent from Input' }]
          }

          sanitize_params_for_email_based_actions(action)

          expect(action[:email_to]).to eq('Agent from Input')
        end

        it 'replaces SUBFLOW_LABEL_REGEX with reader name' do
          action = {
            name: 'send_email_to_agent',
            email_to: 'S5',
            readers: [{ name: 'Agent from Subflow' }]
          }

          sanitize_params_for_email_based_actions(action)

          expect(action[:email_to]).to eq('Agent from Subflow')
        end

        it 'does not modify email_to when not INPUT_DATA or subflow' do
          action = {
            name: 'send_email_to_agent',
            email_to: 'agent@example.com',
            readers: []
          }

          sanitize_params_for_email_based_actions(action)

          expect(action[:email_to]).to eq('agent@example.com')
        end
      end

      context 'when action is send_email_to_group' do
        it 'replaces INPUT_DATA with reader name' do
          action = {
            name: 'send_email_to_group',
            email_to: 'Input Data',
            readers: [{ name: 'IT Support Group' }]
          }

          sanitize_params_for_email_based_actions(action)

          expect(action[:email_to]).to eq('IT Support Group')
        end

        it 'replaces SUBFLOW_LABEL_REGEX with reader name' do
          action = {
            name: 'send_email_to_group',
            email_to: 'S3',
            readers: [{ name: 'Escalation Group' }]
          }

          sanitize_params_for_email_based_actions(action)

          expect(action[:email_to]).to eq('Escalation Group')
        end
      end
    end

    describe '#sanitize_params_for_add_watcher' do
      context 'when value is an array' do
        it 'replaces INPUT_DATA reader values with names' do
          action = {
            name: 'add_watcher',
            value: ['Input Data', '123'],
            readers: [
              { id: 'Input Data', value: 'Input Data', name: 'Manager from Input' }
            ]
          }

          sanitize_params_for_add_watcher(action)

          expect(action[:value]).to include('Manager from Input')
          expect(action[:value]).not_to include('Input Data')
          expect(action[:value]).to include('123')
        end

        it 'replaces subflow reader values with names' do
          action = {
            name: 'add_watcher',
            value: %w[watcher_s1 456],
            readers: [
              { id: 'watcher_s1', parent: 'subflow', value: 'watcher_s1', name: 'Watcher from Subflow' }
            ]
          }

          sanitize_params_for_add_watcher(action)

          expect(action[:value]).to include('Watcher from Subflow')
          expect(action[:value]).not_to include('watcher_s1')
        end

        it 'handles multiple readers' do
          action = {
            name: 'add_watcher',
            value: ['Input Data', 'subflow_1', '789'],
            readers: [
              { id: 'Input Data', value: 'Input Data', name: 'Input Watcher' },
              { id: 'subflow_1', parent: 'subflow', value: 'subflow_1', name: 'Subflow Watcher' }
            ]
          }

          sanitize_params_for_add_watcher(action)

          expect(action[:value]).to include('Input Watcher')
          expect(action[:value]).to include('Subflow Watcher')
          expect(action[:value]).to include('789')
        end
      end

      context 'when value is not an array' do
        it 'replaces single INPUT_DATA value with name' do
          action = {
            name: 'add_watcher',
            value: 'Input Data',
            readers: [
              { id: 'Input Data', value: 'Input Data', name: 'Single Watcher' }
            ]
          }

          sanitize_params_for_add_watcher(action)

          expect(action[:value]).to eq('Single Watcher')
        end

        it 'replaces single subflow value with name' do
          action = {
            name: 'add_watcher',
            value: 'subflow_val',
            readers: [
              { id: 'subflow_val', parent: 'subflow', value: 'subflow_val', name: 'Subflow Single' }
            ]
          }

          sanitize_params_for_add_watcher(action)

          expect(action[:value]).to eq('Subflow Single')
        end
      end

      context 'line 56: reader[:id].eql?(INPUT_DATA) || reader[:parent].eql?("subflow")' do
        it 'processes reader when id equals INPUT_DATA (first condition true)' do
          action = {
            name: 'add_watcher',
            value: ['input_ref'],
            readers: [
              { id: 'Input Data', value: 'input_ref', name: 'From Input Data', parent: nil }
            ]
          }

          sanitize_params_for_add_watcher(action)

          expect(action[:value]).to include('From Input Data')
          expect(action[:value]).not_to include('input_ref')
        end

        it 'processes reader when parent equals "subflow" (second condition true)' do
          action = {
            name: 'add_watcher',
            value: ['s1_ref'],
            readers: [
              { id: 'other_id', value: 's1_ref', name: 'From Subflow', parent: 'subflow' }
            ]
          }

          sanitize_params_for_add_watcher(action)

          expect(action[:value]).to include('From Subflow')
          expect(action[:value]).not_to include('s1_ref')
        end

        it 'processes reader when both conditions are true' do
          action = {
            name: 'add_watcher',
            value: ['both_ref'],
            readers: [
              { id: 'Input Data', value: 'both_ref', name: 'Both Conditions', parent: 'subflow' }
            ]
          }

          sanitize_params_for_add_watcher(action)

          expect(action[:value]).to include('Both Conditions')
          expect(action[:value]).not_to include('both_ref')
        end

        it 'skips reader when neither condition is true' do
          action = {
            name: 'add_watcher',
            value: %w[normal_id 123],
            readers: [
              { id: 'normal_id', value: 'normal_id', name: 'Regular Reader', parent: 'input' }
            ]
          }

          sanitize_params_for_add_watcher(action)

          expect(action[:value]).to include('normal_id')
          expect(action[:value]).not_to include('Regular Reader')
        end

        it 'skips reader when id is not INPUT_DATA and parent is nil' do
          action = {
            name: 'add_watcher',
            value: %w[456 789],
            readers: [
              { id: '456', value: '456', name: 'Should Not Replace', parent: nil }
            ]
          }

          sanitize_params_for_add_watcher(action)

          expect(action[:value]).to include('456')
          expect(action[:value]).not_to include('Should Not Replace')
        end

        it 'skips reader when parent is "input" instead of "subflow"' do
          action = {
            name: 'add_watcher',
            value: ['ref1'],
            readers: [
              { id: 'ref1', value: 'ref1', name: 'Input Parent', parent: 'input' }
            ]
          }

          sanitize_params_for_add_watcher(action)

          expect(action[:value]).to include('ref1')
          expect(action[:value]).not_to include('Input Parent')
        end

        it 'processes multiple readers with mixed conditions' do
          action = {
            name: 'add_watcher',
            value: %w[input_ref subflow_ref normal_ref],
            readers: [
              { id: 'Input Data', value: 'input_ref', name: 'Input', parent: nil },
              { id: 'other', value: 'subflow_ref', name: 'Subflow', parent: 'subflow' },
              { id: 'normal', value: 'normal_ref', name: 'Normal', parent: 'input' }
            ]
          }

          sanitize_params_for_add_watcher(action)

          expect(action[:value]).to include('Input')
          expect(action[:value]).to include('Subflow')
          expect(action[:value]).to include('normal_ref')
          expect(action[:value]).not_to include('input_ref')
          expect(action[:value]).not_to include('subflow_ref')
          expect(action[:value]).not_to include('Normal')
        end
      end
    end

    describe '#sanitize_params' do
      it 'returns action unchanged when action is empty' do
        action = {}
        result = sanitize_params(action, nil)
        expect(result).to eq({})
      end

      it 'calls sanitize_params_for_email_based_actions for send_email_to' do
        action = {
          name: 'send_email_to',
          email_to: { user: ['Input Data'] },
          readers: [{ id: 'Input Data', fieldName: 'email_to', name: 'Test' }]
        }

        expect(self).to receive(:sanitize_params_for_email_based_actions).with(action)
        sanitize_params(action, nil)
      end

      it 'calls sanitize_params_for_email_based_actions for send_email_to_agent' do
        action = {
          name: 'send_email_to_agent',
          email_to: 'Input Data',
          readers: [{ name: 'Agent' }]
        }

        expect(self).to receive(:sanitize_params_for_email_based_actions).with(action)
        sanitize_params(action, nil)
      end

      it 'calls sanitize_params_for_email_based_actions for send_email_to_group' do
        action = {
          name: 'send_email_to_group',
          email_to: 'S1',
          readers: [{ name: 'Group' }]
        }

        expect(self).to receive(:sanitize_params_for_email_based_actions).with(action)
        sanitize_params(action, nil)
      end

      it 'calls sanitize_params_for_add_watcher for add_watcher' do
        action = {
          name: 'add_watcher',
          value: ['Input Data'],
          readers: [{ id: 'Input Data', value: 'Input Data', name: 'Watcher' }]
        }

        expect(self).to receive(:sanitize_params_for_add_watcher).with(action)
        sanitize_params(action, nil)
      end

      it 'does not call sanitize_params_for_add_watcher when readers key is absent for add_watcher' do
        action = {
          name: 'add_watcher',
          value: %w[123 456]
        }

        expect(self).not_to receive(:sanitize_params_for_add_watcher)
        result = sanitize_params(action, nil)
        expect(result).to eq(action)
      end

      it 'calls get_sanitized_action_value for input parent_type_value' do
        action = {
          name: 'set_nested_fields',
          multilevel_label: 'Test',
          value: 'original_value'
        }

        allow(self).to receive(:get_sanitized_action_value).with(action).and_return('Sanitized Value')
        result = sanitize_params(action, 'input')

        expect(result[:value]).to eq('Sanitized Value')
      end

      it 'calls get_sanitized_action_value for subflow parent_type_value' do
        action = {
          name: 'some_action',
          multilevel_label: 'Label',
          value: 'value'
        }

        allow(self).to receive(:get_sanitized_action_value).with(action).and_return('Subflow Value')
        result = sanitize_params(action, 'subflow')

        expect(result[:value]).to eq('Subflow Value')
      end

      it 'does not call sanitization methods when readers key is absent' do
        action = { name: 'send_email_to', email_to: { user: [] } }

        expect(self).not_to receive(:sanitize_params_for_email_based_actions)
        sanitize_params(action, nil)
      end

      it 'does not modify action when no conditions match' do
        action = { name: 'some_other_action', value: 'test' }
        result = sanitize_params(action, nil)

        expect(result).to eq(action)
      end

      it 'calls sanitize_params_for_reader for reader parent_type' do
        action = { parent_type: 'reader', readers: [{ id: 'R1', name: 'L', value: 'v' }], value: 'x' }
        expect(self).to receive(:sanitize_params_for_reader).with(action)
        sanitize_params(action, 'reader')
      end

      it 'calls sanitize_params_for_add_a_cc when action name is add_a_cc and readers are present' do
        action = { name: 'add_a_cc', value: 't', readers: [{ id: 'R1', parent: 'reader', value: 't', name: 'L' }] }
        expect(self).to receive(:sanitize_params_for_add_a_cc).with(action)
        sanitize_params(action, nil)
      end
    end

    describe '#reader_audit_field_compare_value and #reader_audit_field_display_value' do
      it 'prefers multilevel_label for reader parent_type' do
        a = { parent_type: 'reader', multilevel_label: 'R1.Priority', value: '1' }
        expect(reader_audit_field_compare_value(a)).to eq('R1.Priority')
        expect(reader_audit_field_display_value(a)).to eq('R1.Priority')
      end

      it 'falls back to :value and nil for blank action' do
        expect(reader_audit_field_compare_value({ name: 'x', value: 9 })).to eq(9)
        expect(reader_audit_field_compare_value(nil)).to be_nil
      end
    end

    describe '#sanitize_params_for_add_a_cc' do
      it 'replaces a scalar value token with reader :name' do
        action = {
          name: 'add_a_cc',
          value: 'R1.bo_x',
          readers: [{ id: 'R1', parent: 'reader', value: 'R1.bo_x', name: 'Reader Label' }]
        }
        sanitize_params_for_add_a_cc(action)
        expect(action[:value]).to eq('Reader Label')
      end

      it 'replaces a token in an array :value' do
        action = {
          name: 'add_a_cc',
          value: %w[keep R1.bo_x],
          readers: [{ id: 'R1', parent: 'reader', value: 'R1.bo_x', name: 'Reader L' }]
        }
        sanitize_params_for_add_a_cc(action)
        expect(action[:value]).to eq(['keep', 'Reader L'])
      end
    end

    describe '#resolve_send_email_external_emails!' do
      it 'maps array external_emails through resolve_reader_placeholder_value and dedupes' do
        allow(self).to receive(:resolve_reader_placeholder_value).and_return('r1@x.com')
        action = {
          readers: [{ id: 'R1', parent: 'reader', value: 'v', name: 'N' }],
          email_to: { user: [], external_emails: %w[t1 t1] }
        }
        resolve_send_email_external_emails!(action)
        expect(action[:email_to][:external_emails]).to eq(%w[r1@x.com])
      end

      it 'resolves scalar external_emails and mirrors string-keyed bucket hashes' do
        allow(self).to receive(:resolve_reader_placeholder_value).with('cc', anything).and_return('r2@x.com')
        action = {
          readers: [{ id: 'R1', parent: 'reader', value: 'v', name: 'N' }],
          'email_cc' => { 'user' => [], 'external_emails' => 'cc' }
        }
        resolve_send_email_external_emails!(action)
        expect(action['email_cc'][:external_emails]).to eq('r2@x.com')
        expect(action['email_cc']['external_emails']).to eq('r2@x.com')
      end

      it 'resolves non-array external_emails when only symbol keys exist on the bucket hash (lines 97-101)' do
        allow(self).to receive(:resolve_reader_placeholder_value).with('blob', anything).and_return('fixed@example.com')
        action = {
          readers: [{ id: 'R1', parent: 'reader', value: 'v', name: 'N' }],
          email_to: { user: [], external_emails: 'blob' }
        }
        resolve_send_email_external_emails!(action)
        expect(action[:email_to][:external_emails]).to eq('fixed@example.com')
        expect(action[:email_to].key?('external_emails')).to be false
      end
    end

    describe '#resolve_send_email_reader_user_tokens' do
      it 'rewrites :user and string user keys when both are present' do
        allow(self).to receive(:resolve_reader_placeholder_value).with('R1', anything).and_return('u@y.com')
        action = {
          'readers' => [{ 'id' => 'R1', 'parent' => 'reader', 'value' => 'v', 'name' => 'N' }],
          'email_to' => { 'user' => ['R1'], external_emails: [] }
        }
        resolve_send_email_reader_user_tokens(action)
        expect(action['email_to'][:user]).to eq(['u@y.com'])
        expect(action['email_to']['user']).to eq(['u@y.com'])
      end

      it 'assigns resolved users when only symbol :user is present on the bucket (lines 121-123)' do
        allow(self).to receive(:resolve_reader_placeholder_value).with('R1', anything).and_return('u@scoped.com')
        action = {
          readers: [{ id: 'R1', parent: 'reader', value: 'v', name: 'N' }],
          email_to: { user: ['R1'], external_emails: [] }
        }
        resolve_send_email_reader_user_tokens(action)
        expect(action[:email_to][:user]).to eq(['u@scoped.com'])
        expect(action[:email_to]).not_to have_key('user')
      end
    end

    describe '#sanitize_params_for_reader' do
      it 'copies multilevel_label onto value even when readers metadata is absent' do
        action = { parent_type: 'reader', multilevel_label: 'R1.Category', value: '99' }
        sanitize_params_for_reader(action)
        expect(action[:value]).to eq('R1.Category')
      end

      it 'resolves R1.value style placeholders on :value using reader rows' do
        action = {
          value: 'R1.agent_group',
          readers: [{ id: 'R1', parent: 'reader', value: 'agent_group', name: 'Reader Agent Group' }]
        }
        sanitize_params_for_reader(action)
        expect(action[:value]).to eq('Reader Agent Group')
      end
    end

    describe 'reader send-email deduplication helpers' do
      it '#reader_send_email_field_bucket returns symbol fieldName when present' do
        expect(reader_send_email_field_bucket({ fieldName: 'email_to' })).to eq(:email_to)
        expect(reader_send_email_field_bucket({})).to be_nil
      end

      it '#dedupe_preserve_order keeps first occurrence of each string' do
        expect(dedupe_preserve_order(%w[a b a c b])).to eq(%w[a b c])
      end

      it '#dedupe_preserve_order uses object_id for non-String elements' do
        o1 = Object.new
        o2 = Object.new
        expect(dedupe_preserve_order([o1, o2, o1])).to eq([o1, o2])
      end

      it '#strip_matching_reader_tokens_from_send_email_users! removes raw value and id for matching bucket' do
        users = %w[agent_group R1 keep-me]
        action = {
          readers: [
            { id: 'R1', parent: 'reader', value: 'agent_group', name: 'Reader Label', fieldName: 'email_to' }
          ]
        }
        strip_matching_reader_tokens_from_send_email_users!(users, action, :email_to)
        expect(users).to eq(['keep-me'])
      end

      it '#strip_matching_reader_tokens_from_send_email_users! also rejects users matching reader id' do
        users = %w[keep R1]
        action = {
          readers: [
            { id: 'R1', parent: 'reader', value: 'other_slot', name: 'N', fieldName: 'email_to' }
          ]
        }
        strip_matching_reader_tokens_from_send_email_users!(users, action, :email_to)
        expect(users).to eq(['keep'])
      end

      it '#send_email_bucket_hash returns indifferent empty hash for non-hash action' do
        expect(send_email_bucket_hash(nil, :email_to)).to eq({}.with_indifferent_access)
      end

      it '#build_send_email_reader_names_by_bucket groups reader names per email bucket' do
        readers = [
          { id: 'R1', parent: 'reader', value: 'v', name: 'L1', fieldName: 'email_to' },
          { id: 'R2', parent: 'reader', value: 'v2', name: 'L2', fieldName: 'email_cc' }
        ]
        h = build_send_email_reader_names_by_bucket(readers)
        expect(h[:email_to].to_a).to eq(['L1'])
        expect(h[:email_cc].to_a).to eq(['L2'])
      end

      it '#merge_reader_names_into_send_email_bucket! concats resolved reader labels into :user' do
        action = {
          email_to: { user: %w[x], rg_list: [] }
        }
        merge_reader_names_into_send_email_bucket!(action, :email_to, Set.new(['Reader L']))
        expect(action[:email_to][:user]).to eq(['x', 'Reader L'])
      end

      it '#compare_send_email_to_agent_group_when_reader_parent wraps email_to for reader parent actions' do
        old_a = { parent_type: 'reader', email_to: 'a@x.com' }
        new_a = { parent_type: 'reader', email_to: 'b@x.com' }
        res = compare_send_email_to_agent_group_when_reader_parent(old_a, new_a)
        expect(res[:id]).to eq(%w[a@x.com b@x.com])
        expect(res[:name]).to eq([%w[a@x.com], %w[b@x.com]])
      end

      it '#get_add_a_cc_changes returns a raw [old,new] pair when er_wf_cc_to? is disabled' do
        allow(Account.current).to receive(:er_wf_cc_to?).and_return(false)
        old_a = { value: 'a' }
        new_a = { value: 'b' }
        expect(get_add_a_cc_changes(old_a, new_a)).to eq(%w[a b])
      end

      it '#send_email_to_action_audit_display_name maps numeric email_to through fetch_field_name_for_ids' do
        allow(self).to receive(:get_table_name_for_field).with(:send_email_to).and_return('users')
        allow(self).to receive(:get_hash_based_on_field).with(:send_email_to).and_return({})
        allow(self).to receive(:fetch_field_name_for_ids).with('9', '9', 'users', {}).and_return(['Resolved Agent'])
        action = { email_to: '9', readers: [] }
        expect(send_email_to_action_audit_display_name(action, :send_email_to)).to eq('Resolved Agent')
      end

      it '#sanitize_params_for_add_watcher rewrites array values that match reader tokens' do
        action = {
          value: %w[keep slot],
          readers: [{ id: 'R1', parent: 'reader', value: 'slot', name: 'Reader Slot' }]
        }
        sanitize_params_for_add_watcher(action)
        expect(action[:value]).to eq(['keep', 'Reader Slot'])
      end

      it '#reader_placeholder_row_for_audit? mirrors reader rows eligible for placeholder resolution' do
        expect(reader_placeholder_row_for_audit?({ id: 'R1', parent: 'reader', value: 'x' })).to be true
        expect(reader_placeholder_row_for_audit?({ id: '999', value: 'x' })).to be false
      end
    end

    describe '#get_send_email_to_changes' do
      it 'detects external_emails field differences per bucket' do
        @module_type = :ticket
        old_action = {
          name: 'send_email_to',
          email_to: { user: [], rg_list: [], external_emails: [], ag_list: [], lookup_data: [] },
          email_cc: { user: [], rg_list: [], external_emails: '{{old}}', ag_list: [], lookup_data: [] },
          email_bcc: { user: [], rg_list: [], external_emails: [], ag_list: [], lookup_data: [] }
        }
        new_action = old_action.deep_dup
        new_action[:email_cc][:external_emails] = '{{new}}'
        result = get_send_email_to_changes(old_action, new_action, :send_email_to)
        expect(result).to be_present
        expect(result[:email_cc]).to be_a(Array)
      end
    end

    describe '#build_send_email_to_emails' do
      it 'includes liquid external_emails verbatim in the normalized list' do
        @module_type = :ticket
        liquid = '{{R1.bo_created_by_email}}'
        bucket = { user: ['0'], external_emails: liquid, rg_list: [], lookup_data: [] }
        full = {
          readers: [{ id: 'R1', value: 'approver', name: 'R1.Approver', fieldName: 'email_cc' }],
          email_cc: bucket
        }
        out = build_send_email_to_emails(bucket, :send_email_to, full, :email_cc)
        expect(out.join(' ')).to include(liquid)
      end
    end

    describe '#compare_field_values (reader / send_email audit paths)' do
      it 'sanitizes send_email_to when readers are present without parent_type' do
        allow(Account.current).to receive(:er_subflow_list?).and_return(false)
        @module_type = :ticket
        readers = [
          { id: 'R1', value: 'agent_group', name: 'R1.Agent Group', fieldName: 'email_to' }
        ]
        old_action = {
          name: 'send_email_to',
          email_to: { user: ['-6'], rg_list: [], sr_lookup_fields: {}, external_emails: [], ag_list: [], lookup_data: [] },
          email_cc: { user: [], rg_list: [], sr_lookup_fields: {}, external_emails: [], ag_list: [], lookup_data: [] },
          email_bcc: { user: [], rg_list: [], sr_lookup_fields: {}, external_emails: [], ag_list: [], lookup_data: [] },
          readers: readers
        }
        new_action = old_action.deep_dup
        new_action[:email_to][:user] = ['R1']
        result = compare_field_values(old_action, new_action, 1)
        expect(result.keys.first).to match(/send_email_to/)
        expect(result.values.first).to be_present
      end
    end

    describe '#get_custom_field_changes (reader multilevel_label)' do
      it 'compares and emits multilevel_label when parent_type is reader' do
        field_api = 'custom_text_demo'
        allow(self).to receive(:custom_field_type_and_label_for_module).with(field_api.to_sym).and_return(%w[custom_text Demo])
        allow(self).to receive(:get_custom_field_type_for_module).and_return('custom_text')
        old_a = { name: field_api, value: '1', parent_type: 'reader', multilevel_label: 'R1.Category A', field_type: 'custom_text' }
        new_a = { name: field_api, value: '2', parent_type: 'reader', multilevel_label: 'R1.Category B', field_type: 'custom_text' }
        changes, = get_custom_field_changes(old_a, new_a, field_api.to_sym)
        expect(changes).to be_present
        expect(changes[:value]).to eq(['R1.Category A', 'R1.Category B'])
      end
    end

    describe '#get_user_emails with subflow-based users' do
      before do
        @module_type = :ticket
        # Enable the flags required for subflow list functionality
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
        Account.current.enable_er_subflow_list!
      end

      after do
        Account.current.clear_er_subflow_list!
        Account.current.clear_er_subflows!
        Account.current.clear_er_wf_execution_job_id!
      end

      it 'filters string subflow_based_users containing INPUT_DATA' do
        users_list = ['123', '456', 'Input Data.field', '789']
        action_name = :send_email_to

        allow(self).to receive(:get_hash_based_on_field).and_return({})
        allow(self).to receive(:get_users_list).with(%w[123 456 789], action_name).and_return(['User 123', 'User 456', 'User 789'])
        allow(self).to receive(:lookup_data_present?).and_return(false)
        allow(self).to receive(:get_lookup_values).and_return([])
        allow(self).to receive(:fetch_lookup_values).and_return([])
        allow(self).to receive(:fetch_approval_lookup_values).and_return([])

        result = get_user_emails(users_list, action_name, nil)

        expect(result).to include('User 123')
        expect(result).to include('User 456')
        expect(result).to include('User 789')
        expect(result).to include('Input Data.field')
      end

      it 'filters string subflow_based_users containing dot notation' do
        users_list = %w[111 S1.output 222 S2.value]
        action_name = :send_approval_mail

        allow(self).to receive(:get_hash_based_on_field).and_return({})
        allow(self).to receive(:get_users_list).with(%w[111 222], action_name).and_return(['User 111', 'User 222'])
        allow(self).to receive(:lookup_data_present?).and_return(false)
        allow(self).to receive(:get_lookup_values).and_return([])
        allow(self).to receive(:fetch_lookup_values).and_return([])
        allow(self).to receive(:fetch_approval_lookup_values).and_return([])

        result = get_user_emails(users_list, action_name, nil)

        expect(result).to include('User 111')
        expect(result).to include('User 222')
        expect(result).to include('S1.output')
        expect(result).to include('S2.value')
      end

      it 'separates regular string user_ids from subflow_based_users' do
        users_list = ['100', '200', 'Input Data.email', 'S5.field']
        action_name = :send_email_to

        allow(self).to receive(:get_hash_based_on_field).and_return({})
        allow(self).to receive(:get_users_list).with(%w[100 200], action_name).and_return(['User 100', 'User 200'])
        allow(self).to receive(:lookup_data_present?).and_return(false)
        allow(self).to receive(:get_lookup_values).and_return([])
        allow(self).to receive(:fetch_lookup_values).and_return([])
        allow(self).to receive(:fetch_approval_lookup_values).and_return([])

        result = get_user_emails(users_list, action_name, nil)

        expect(result).to include('User 100')
        expect(result).to include('User 200')
        expect(result).to include('Input Data.email')
        expect(result).to include('S5.field')
      end

      it 'handles integer user_ids without errors' do
        users_list = [123, 456, 'Input Data.field', 789]
        action_name = :send_email_to

        allow(self).to receive(:get_hash_based_on_field).and_return({})
        allow(self).to receive(:get_users_list).with([123, 456, 789], action_name).and_return(['User 123', 'User 456', 'User 789'])
        allow(self).to receive(:lookup_data_present?).and_return(false)
        allow(self).to receive(:get_lookup_values).and_return([])
        allow(self).to receive(:fetch_lookup_values).and_return([])
        allow(self).to receive(:fetch_approval_lookup_values).and_return([])

        result = get_user_emails(users_list, action_name, nil)

        expect(result).to include('User 123')
        expect(result).to include('User 456')
        expect(result).to include('User 789')
        expect(result).to include('Input Data.field')
      end

      it 'handles mixed integer and string user_ids with subflow references' do
        users_list = [100, 200, 'S1.output', 'Input Data.email']
        action_name = :send_approval_mail

        allow(self).to receive(:get_hash_based_on_field).and_return({})
        allow(self).to receive(:get_users_list).with([100, 200], action_name).and_return(['User 100', 'User 200'])
        allow(self).to receive(:lookup_data_present?).and_return(false)
        allow(self).to receive(:get_lookup_values).and_return([])
        allow(self).to receive(:fetch_lookup_values).and_return([])
        allow(self).to receive(:fetch_approval_lookup_values).and_return([])

        result = get_user_emails(users_list, action_name, nil)

        expect(result).to include('User 100')
        expect(result).to include('User 200')
        expect(result).to include('S1.output')
        expect(result).to include('Input Data.email')
      end

      it 'handles only integer user_ids without subflow references' do
        users_list = [10, 20, 30]
        action_name = :send_email_to

        allow(self).to receive(:get_hash_based_on_field).and_return({})
        allow(self).to receive(:get_users_list).with([10, 20, 30], action_name).and_return(['User 10', 'User 20', 'User 30'])
        allow(self).to receive(:lookup_data_present?).and_return(false)
        allow(self).to receive(:get_lookup_values).and_return([])
        allow(self).to receive(:fetch_lookup_values).and_return([])
        allow(self).to receive(:fetch_approval_lookup_values).and_return([])

        result = get_user_emails(users_list, action_name, nil)

        expect(result).to eq(['User 10', 'User 20', 'User 30'])
      end
    end

    context 'SimpleCov: remaining workflow_action_central_methods branches' do
      it 'multiselect_action_name maps append___ and remove___ names and passthrough others' do
        expect(multiselect_action_name({ name: 'append___my_field' }, {})).to eq(:my_field)
        expect(multiselect_action_name({ name: 'remove___other' }, {})).to eq(:other)
        expect(multiselect_action_name({ name: 'plain_action' }, {})).to eq(:plain_action)
      end

      it 'target_type_value maps each target family and returns nil for unknown types' do
        {
          ticket: :ticket,
          parent_ticket: :ticket,
          associated_child_tickets: :ticket,
          associated_tickets: :ticket,
          associated_successor_tickets: :ticket,
          problem: :problem,
          parent_problem: :problem,
          associated_problems: :problem,
          change: :change,
          associated_changes: :change,
          parent_change: :change,
          release: :release,
          parent_release: :release
        }.each do |sym, expected|
          @target_type = sym
          expect(target_type_value).to eq(expected)
        end
        @target_type = :unknown_target
        expect(target_type_value).to be_nil
      end

      it 'get_status_changes and get_source_changes enrich ids with labels when dropdown diff exists' do
        @module_type = :ticket
        @target_type = :ticket
        allow(self).to receive(:build_dropdown_changes).and_return({ id: [1, 2] })
        allow(self).to receive(:get_status_for_module).with(1, :ticket).and_return('Open')
        allow(self).to receive(:get_status_for_module).with(2, :ticket).and_return('Pending')
        expect(get_status_changes({}, {})[:name]).to eq(%w[Open Pending])

        allow(self).to receive(:ticket_source).with(1).and_return('Email')
        allow(self).to receive(:ticket_source).with(2).and_return('Portal')
        expect(get_source_changes({}, {})[:name]).to eq(%w[Email Portal])
      end

      it 'get_custom_field_value_change uses asset branch for configitem special placeholder fields' do
        @module_type = :configitem
        allow(self).to receive(:get_asset_field_changes).with('a', 'b', 'default_product').and_return({ k: 1 })
        ch = get_custom_field_value_change('a', 'b', 'default_product')
        expect(ch[:id]).to eq(%w[a b])
        expect(ch[:value]).to eq({ k: 1 })
      end

      it 'send_email_to_action_audit_display_name resolves numeric email_to via field lookup when no reader expansion' do
        action = { email_to: '42' }
        allow(self).to receive(:get_table_name_for_field).with(:responder_id).and_return('agents')
        allow(self).to receive(:get_hash_based_on_field).with(:responder_id).and_return({})
        allow(self).to receive(:fetch_field_name_for_ids).with('42', '42', 'agents', {}).and_return(['Resolved Agent'])
        expect(send_email_to_action_audit_display_name(action, :responder_id)).to eq('Resolved Agent')
      end

      it 'get_add_note_changes emits operation and note_type when name or privacy differs' do
        old_a = { name: 'add_note_old', private_add_note: true }
        new_a = { name: 'add_note_new', private_add_note: false }
        ch = get_add_note_changes(old_a, new_a)
        expect(ch[:operation]).to eq('deleted')
        expect(ch[:note_type]).to eq(%w[private public])
      end

      it 'get_trigger_webhook_changes and get_add_task_changes return url/title pairs when they differ' do
        expect(get_trigger_webhook_changes({ url: 'a' }, { url: 'b' })).to eq({ url: %w[a b] })
        expect(get_add_task_changes({ title: 't1' }, { title: 't2' })).to eq({ title: %w[t1 t2] })
      end

      it 'get_add_tag_changes, get_add_responder_group_changes, get_remove_tag_changes detect value changes' do
        expect(get_add_tag_changes({ value: 'a' }, { value: 'b' })).to eq(%w[a b])
        expect(get_add_responder_group_changes({ value: 1 }, { value: 2 })).to eq([1, 2])
        expect(get_remove_tag_changes({ value: [1] }, { value: [2] })).to eq([[1], [2]])
      end

      it 'get_ticket_send_approval_changes uses approver_list when user ids match but approval type differs' do
        allow(Account.current).to receive(:parallel_approvals?).and_return(false)
        allow(Account.current).to receive(:er_wf_approval_group_ui_migration?).and_return(false)
        allow(self).to receive(:preprocess_user_ids).and_return([%w[1], %w[1]])
        old_a = { approval_type: '1', value: '1' }
        new_a = { approval_type: '2', value: '1' }
        allow(self).to receive(:get_user_emails).with(%w[1], :send_approval_mail).and_return(%w[U])
        ch = get_ticket_send_approval_changes(old_a, new_a, :send_approval_mail)
        expect(ch[:approver_list]).to eq(%w[U])
      end

      it 'get_cab_user_ids_from_hash handles WF approval keys, simple key/value hash, and scalar' do
        cab, users = get_cab_user_ids_from_hash({ user_data: %w[9 8] })
        expect(cab).to be_nil
        expect(users).to eq(%w[8 9])

        cab2, users2 = get_cab_user_ids_from_hash({ '700' => '1558' })
        expect(cab2).to eq('700')
        expect(users2).to eq(['1558'])

        expect(get_cab_user_ids_from_hash('single')).to eq([nil, ['single']])
      end

      it 'get_cab_user_ids_from_hash compacts and sorts when cab_data is a non-empty array (lines 557–558)' do
        cab, users = get_cab_user_ids_from_hash({
          cab_data: [3, nil, 1],
          user_data: ['10']
        })
        expect(cab).to eq([3, 1])
        expect(users).to eq(['10'])
      end

      it 'compare_field_values_branch dispatches share_ticket_with, due_by, generate_document, and send_email_to_requester' do
        allow(self).to receive(:get_add_watcher_changes).and_return({ id: [1, 2] })
        r = compare_field_values_branch(:share_ticket_with, { value: 1 }, { value: 2 })
        expect(r).to eq([{ id: [1, 2] }, :share_ticket_with])

        r2 = compare_field_values_branch(:due_by, { value: 'd1' }, { value: 'd2' })
        expect(r2.first).to eq(%w[d1 d2])

        r3 = compare_field_values_branch(:generate_document, { value: 'a' }, { value: 'b' })
        expect(r3).to eq([%w[a b], :generate_document])

        allow(self).to receive(:get_operation_type).and_return({ op: 1 })
        r4 = compare_field_values_branch(:send_email_to_requester, {}, {})
        expect(r4).to eq([{ op: 1 }, :send_email_to_requester])
      end

      it 'compare_field_values_branch runs approval_chain_rule branch when values differ' do
        r = compare_field_values_branch(:approval_chain_rule, { value: 'a' }, { value: 'b' })
        expect(r).to eq([%w[a b], :approval_chain_rule])
      end

      it 'compare_send_email_to_agent_group_branch falls back to get_field_changes without readers' do
        allow(self).to receive(:get_field_changes).with('a@x.com', 'b@x.com', :send_email_to_agent).and_return({ id: [1, 2] })
        r = compare_send_email_to_agent_group_branch(:send_email_to_agent,
                                                     { email_to: 'a@x.com' },
                                                     { email_to: 'b@x.com' })
        expect(r).to eq({ id: [1, 2] })
      end

      it 'compare_responder_like_action_branch uses reader lookup_data when multilevel_label is absent' do
        old_a = { parent_type: 'reader', lookup_data: 'X' }
        new_a = { parent_type: 'reader', lookup_data: 'Y' }
        r = compare_responder_like_action_branch(:group_id, old_a, new_a)
        expect(r).to eq({ id: %w[X Y], name: %w[X Y] })
      end

      it 'append_send_email_external_placeholders! maps array external_emails (private)' do
        email_list = []
        action = { external_emails: %w[t1 t2] }
        allow(self).to receive(:resolve_reader_placeholder_value).and_return('e@x.com')
        send(:append_send_email_external_placeholders!, email_list, action, [], :email_to)
        expect(email_list.first).to eq(%w[e@x.com e@x.com])
      end

      it 'fetch_requester_group_names and fetch_agent_group_names query account collections' do
        rg = double('RequesterGroups')
        allow(rg).to receive(:where).with(id: [10]).and_return(double(pluck: ['ReqG']))
        allow(account).to receive(:requester_groups).and_return(rg)
        expect(fetch_requester_group_names({ rg_list: [10] })).to eq(['ReqG'])

        ag = double('Groups')
        allow(ag).to receive(:where).with(id: [20]).and_return(double(pluck: ['AgentG']))
        allow(account).to receive(:groups).and_return(ag)
        expect(fetch_agent_group_names({ ag_list: [20] })).to eq(['AgentG'])
      end
    end

    describe '#compare_email_action_changes - line 203 coverage' do
      before do
        @module_type = :ticket
      end

      context 'line 203: early return when value contains INPUT_DATA' do
        before do
          # Enable the flags required for subflow list functionality
          Account.current.enable_er_wf_execution_job_id!
          Account.current.enable_er_subflows!
          Account.current.enable_er_subflow_list!
        end

        after do
          Account.current.clear_er_subflow_list!
          Account.current.clear_er_subflows!
          Account.current.clear_er_wf_execution_job_id!
        end

        it 'returns early when old_action[:value] is string containing INPUT_DATA' do
          old_action = { value: 'Input Data', name: 'responder_id' }
          new_action = { value: '123', name: 'responder_id' }

          result = compare_email_action_changes(:responder_id, old_action, new_action)

          expect(result).to eq({ id: ['Input Data', '123'], name: ['Input Data', '123'] })
        end

        it 'returns early when new_action[:value] is string containing INPUT_DATA' do
          old_action = { value: '456', name: 'user_id' }
          new_action = { value: 'Input Data', name: 'user_id' }

          result = compare_email_action_changes(:user_id, old_action, new_action)

          expect(result).to eq({ id: ['456', 'Input Data'], name: ['456', 'Input Data'] })
        end

        it 'returns early when both actions contain INPUT_DATA' do
          old_action = { value: 'Input Data.field1', name: 'owner_id' }
          new_action = { value: 'Input Data.field2', name: 'owner_id' }

          result = compare_email_action_changes(:owner_id, old_action, new_action)

          expect(result).to eq({ id: ['Input Data.field1', 'Input Data.field2'], name: ['Input Data.field1', 'Input Data.field2'] })
        end

        it 'returns early when old_action[:value] is array containing INPUT_DATA' do
          old_action = { value: ['Input Data', '123'], name: 'agent_id' }
          new_action = { value: ['456'], name: 'agent_id' }

          result = compare_email_action_changes(:agent_id, old_action, new_action)

          expect(result).to eq({ id: [['Input Data', '123'], ['456']], name: [['Input Data', '123'], ['456']] })
        end

        it 'returns early when new_action[:value] is array containing INPUT_DATA' do
          old_action = { value: ['789'], name: 'group_id' }
          new_action = { value: ['111', 'Input Data'], name: 'group_id' }

          result = compare_email_action_changes(:group_id, old_action, new_action)

          expect(result).to eq({ id: [['789'], ['111', 'Input Data']], name: [['789'], ['111', 'Input Data']] })
        end

        it 'does not return early when value is integer (does not respond_to include?)' do
          old_action = { value: 123, name: 'department_id' }
          new_action = { value: 456, name: 'department_id' }

          allow(self).to receive(:get_field_changes).with(123, 456, :department_id).and_return({ id: [123, 456] })

          result = compare_email_action_changes(:department_id, old_action, new_action)

          expect(result).to eq({ id: [123, 456] })
        end

        it 'does not return early when value does not contain INPUT_DATA' do
          old_action = { value: 'S1.output', name: 'location_id' }
          new_action = { value: 'S2.output', name: 'location_id' }

          allow(self).to receive(:get_field_changes).with('S1.output', 'S2.output', :location_id).and_return({ id: ['S1.output', 'S2.output'] })

          result = compare_email_action_changes(:location_id, old_action, new_action)

          expect(result).to eq({ id: %w[S1.output S2.output] })
        end

        it 'handles responder_id specifically with lookup_data fallback' do
          old_action = { value: nil, lookup_data: 'lf_field_1', name: 'responder_id' }
          new_action = { value: nil, lookup_data: 'lf_field_2', name: 'responder_id' }

          allow(self).to receive(:get_field_changes).and_return({ id: [nil, nil] })
          allow(self).to receive(:get_user_emails).with(['lf_field_1'], :responder_id, old_action).and_return(['Agent 1'])
          allow(self).to receive(:get_user_emails).with(['lf_field_2'], :responder_id, new_action).and_return(['Agent 2'])

          result = compare_email_action_changes(:responder_id, old_action, new_action)

          expect(result).to eq({ id: %w[lf_field_1 lf_field_2], name: [['Agent 1'], ['Agent 2']] })
        end

        it 'handles owner_id specifically with lookup_data fallback' do
          old_action = { value: 100, lookup_data: nil, name: 'owner_id' }
          new_action = { value: 200, lookup_data: nil, name: 'owner_id' }

          allow(self).to receive(:get_field_changes).and_return({ id: [100, 200] })
          allow(self).to receive(:get_user_emails).with([100], :owner_id, old_action).and_return(['Owner 1'])
          allow(self).to receive(:get_user_emails).with([200], :owner_id, new_action).and_return(['Owner 2'])

          result = compare_email_action_changes(:owner_id, old_action, new_action)

          expect(result).to eq({ id: [100, 200], name: [['Owner 1'], ['Owner 2']] })
        end

        it 'handles workspace_id normally without special processing' do
          old_action = { value: 10, name: 'workspace_id' }
          new_action = { value: 20, name: 'workspace_id' }

          allow(self).to receive(:get_field_changes).with(10, 20, :workspace_id).and_return({ id: [10, 20], name: ['Workspace 1', 'Workspace 2'] })

          result = compare_email_action_changes(:workspace_id, old_action, new_action)

          expect(result).to eq({ id: [10, 20], name: ['Workspace 1', 'Workspace 2'] })
        end
      end

      context 'respond_to?(:include?) check in line 203' do
        it 'safely handles nil values' do
          old_action = { value: nil, name: 'responder_id' }
          new_action = { value: '123', name: 'responder_id' }

          allow(self).to receive(:get_field_changes).with(nil, '123', :responder_id).and_return({ id: [nil, '123'] })
          allow(self).to receive(:get_user_emails).with([], :responder_id, old_action).and_return([])
          allow(self).to receive(:get_user_emails).with(['123'], :responder_id, new_action).and_return(['Agent 123'])

          result = compare_email_action_changes(:responder_id, old_action, new_action)

          expect(result).to eq({ id: [nil, '123'], name: [[], ['Agent 123']] })
        end

        it 'safely handles hash values without include? method' do
          old_action = { value: { id: 1 }, name: 'user_id' }
          new_action = { value: { id: 2 }, name: 'user_id' }

          allow(self).to receive(:get_field_changes).with({ id: 1 }, { id: 2 }, :user_id).and_return({ id: [{ id: 1 }, { id: 2 }] })

          result = compare_email_action_changes(:user_id, old_action, new_action)

          expect(result).to eq({ id: [{ id: 1 }, { id: 2 }] })
        end

        it 'processes string values that do not contain INPUT_DATA' do
          old_action = { value: 'custom_field', name: 'agent_id' }
          new_action = { value: 'another_field', name: 'agent_id' }

          allow(self).to receive(:get_field_changes).with('custom_field', 'another_field', :agent_id).and_return({ id: %w[custom_field another_field] })

          result = compare_email_action_changes(:agent_id, old_action, new_action)

          expect(result).to eq({ id: %w[custom_field another_field] })
        end
      end
    end
  end

  context 'targeted line coverage for reader/email helpers' do
    let(:reader_row) { { id: 'R1', value: 'R1.user', name: 'R1 · User', parent: 'reader' } }

    # Line 61: strip_matching_reader_tokens_from_send_email_users! returns early when users is blank.
    it '#strip_matching_reader_tokens_from_send_email_users! is a no-op when users is blank' do
      action = { readers: [reader_row] }
      expect { strip_matching_reader_tokens_from_send_email_users!(nil, action, :email_to) }.not_to raise_error
      expect { strip_matching_reader_tokens_from_send_email_users!([], action, :email_to) }.not_to raise_error
    end

    # Lines 64, 65: non-hash reader entries are skipped via the false branch / next-if-blank guard.
    it '#strip_matching_reader_tokens_from_send_email_users! skips non-hash and blank reader entries' do
      users = ['plain@x.com']
      action = { readers: ['not-a-hash', nil, {}] }
      expect { strip_matching_reader_tokens_from_send_email_users!(users, action, :email_to) }.not_to raise_error
      expect(users).to eq(['plain@x.com'])
    end

    # Line 73: strip_matching_reader_tokens_from_send_email_users! removes user entries matching the reader id.
    it '#strip_matching_reader_tokens_from_send_email_users! removes ids that match the reader id' do
      reader = { id: 'R1', value: 'R1.user', name: 'R1 · User', parent: 'reader', fieldName: 'email_to' }
      users = %w[R1 other]
      action = { readers: [reader] }
      allow(self).to receive(:reader_placeholder_row_for_audit?).and_return(true)
      allow(self).to receive(:reader_send_email_field_bucket).and_return(:email_to)
      strip_matching_reader_tokens_from_send_email_users!(users, action, :email_to)
      expect(users).to eq(['other'])
    end

    # Line 96: resolve_send_email_external_emails! also writes the string-keyed external_emails when present.
    it '#resolve_send_email_external_emails! mirrors resolved emails to string-keyed external_emails' do
      reader = { id: 'R1', value: 'R1.email', name: 'resolved@x.com', parent: 'reader', fieldName: 'email_to' }
      action = {
        readers: [reader],
        email_to: { 'external_emails' => ['R1.email'] }
      }
      resolve_send_email_external_emails!(action)
      bucket = action[:email_to]
      expect(bucket['external_emails']).to eq(['resolved@x.com'])
    end

    # Line 108: resolve_send_email_reader_user_tokens returns early when entries are blank.
    it '#resolve_send_email_reader_user_tokens is a no-op when reader entries are blank' do
      action = { readers: [], email_to: { user: ['R1'] } }
      expect { resolve_send_email_reader_user_tokens(action) }.not_to raise_error
      expect(action[:email_to][:user]).to eq(['R1'])
    end

    # Line 121: resolve_send_email_reader_user_tokens writes string-keyed :user back when present.
    it '#resolve_send_email_reader_user_tokens writes string :user when bucket uses string keys' do
      reader = { id: 'R1', value: 'R1.user', name: 'Resolved User', parent: 'reader' }
      action = { readers: [reader], email_to: { 'user' => ['R1.user'] } }
      resolve_send_email_reader_user_tokens(action)
      expect(action[:email_to]['user']).to include('Resolved User')
    end

    # Line 132: sanitize_params_for_email_based_actions reassigns action[:readers] when blank but raw is present.
    # Lines 195, 203, 208: sanitize_params_for_reader handles string keys + multilevel_label override.
    it '#sanitize_params_for_reader writes resolved value back to string keys and handles multilevel_label' do
      reader = { id: 'R1', value: 'R1.user', name: 'Reader Label', parent: 'reader' }
      action = {
        'readers' => [reader],
        'multilevel_label' => 'R1.User',
        'value' => 'R1.user'
      }
      out = sanitize_params_for_reader(action)
      expect(out['value']).to eq('R1.User')
    end

    it '#sanitize_params_for_reader returns the action untouched when readers and multilevel_label are blank (line 195)' do
      action = { value: 'plain' }
      expect(sanitize_params_for_reader(action)).to equal(action)
    end

    # Lines 147, 149, 160: sanitize_params_for_add_watcher early returns + non-hash skip + scalar value branch.
    it '#sanitize_params_for_add_watcher early-returns when readers are blank (line 147)' do
      action = { value: ['1'] }
      expect { sanitize_params_for_add_watcher(action) }.not_to raise_error
    end

    it '#sanitize_params_for_add_watcher skips non-hash reader entries and resolves scalar value (lines 149, 160)' do
      reader = { id: 'R1', value: 'reader_val', name: 'R Name', parent: 'reader' }
      action = { readers: ['not-a-hash', reader], value: 'reader_val' }
      sanitize_params_for_add_watcher(action)
      expect(action[:value]).to eq('R Name')
    end

    # Lines 170, 172, 174, 176, 185: sanitize_params_for_add_a_cc covers blank/return, non-hash skip, blank rv skip,
    # ineligible row skip, and the elsif scalar-value branch.
    it '#sanitize_params_for_add_a_cc early-returns when readers are blank (line 170)' do
      action = { value: ['x'] }
      expect { sanitize_params_for_add_a_cc(action) }.not_to raise_error
    end

    it '#sanitize_params_for_add_a_cc skips non-hash, blank-value, and ineligible reader rows' do
      ineligible = { id: 'foo', value: 'foo' } # not reader_placeholder_row_for_audit?
      blank_val = { id: 'R1', value: nil, name: 'R Name', parent: 'reader' }
      action_skip = { readers: ['raw_string', blank_val, ineligible], value: 'foo' }
      sanitize_params_for_add_a_cc(action_skip)
      expect(action_skip[:value]).to eq('foo')
    end

    it '#sanitize_params_for_add_a_cc replaces scalar value with reader name (line 185)' do
      reader = { id: 'R1', value: 'cc_val', name: 'CC Reader', parent: 'reader' }
      action = { readers: [reader], value: 'cc_val' }
      allow(self).to receive(:reader_placeholder_row_for_audit?).and_return(true)
      sanitize_params_for_add_a_cc(action)
      expect(action[:value]).to eq('CC Reader')
    end

    # Line 222: sanitize_params dispatches add_a_cc when readers are present.
    it '#sanitize_params routes add_a_cc through sanitize_params_for_add_a_cc' do
      reader = { id: 'R1', value: 'cc_val', name: 'CC Reader', parent: 'reader' }
      action = { name: 'add_a_cc', readers: [reader], value: 'cc_val' }
      allow(self).to receive(:reader_placeholder_row_for_audit?).and_return(true)
      sanitize_params(action, 'workflow')
      expect(action[:value]).to eq('CC Reader')
    end

    # Line 295: get_custom_field_changes returns early when reader-aware compare values match.
    it '#get_custom_field_changes returns nil when reader-aware compare values match' do
      old_action = { parent_type: 'reader', multilevel_label: 'R1.Field', value: 'old' }
      new_action = { parent_type: 'reader', multilevel_label: 'R1.Field', value: 'new' }
      expect(get_custom_field_changes(old_action, new_action, :custom_field)).to be_nil
    end

    # Lines 328, 337, 341, 344: send_email_to_action_audit_display_name guards + reader / numeric resolution.
    it '#send_email_to_action_audit_display_name returns nil for nil / non-hash inputs (line 328)' do
      expect(send_email_to_action_audit_display_name(nil, :send_email_to)).to be_nil
      expect(send_email_to_action_audit_display_name('plain', :send_email_to)).to be_nil
    end

    it '#send_email_to_action_audit_display_name returns the resolved reader label when token changes (line 337)' do
      reader = { id: 'R1', value: 'R1.user', name: 'Reader Name', parent: 'reader' }
      action = { email_to: 'R1.user', readers: [reader] }
      expect(send_email_to_action_audit_display_name(action, :send_email_to)).to eq('Reader Name')
    end

    it '#send_email_to_action_audit_display_name returns the raw email string when no table mapping is found (line 341)' do
      action = { email_to: '101' }
      allow(self).to receive(:get_table_name_for_field).with(:non_mapped_action).and_return(nil)
      expect(send_email_to_action_audit_display_name(action, :non_mapped_action)).to eq('101')
    end

    it '#send_email_to_action_audit_display_name resolves numeric ids via fetch_field_name_for_ids (line 344)' do
      action = { email_to: '42' }
      allow(self).to receive(:get_table_name_for_field).and_return('users')
      allow(self).to receive(:get_hash_based_on_field).and_return({})
      allow(self).to receive(:fetch_field_name_for_ids).with('42', '42', 'users', {}).and_return(%w[Alice Alice])
      expect(send_email_to_action_audit_display_name(action, :user_id)).to eq('Alice')
    end

    # Lines 426, 431: get_add_a_cc_changes else branch when er_wf_cc_to? is off.
    it '#get_add_a_cc_changes returns scalar diff when er_wf_cc_to? is disabled (line 426)' do
      allow(Account.current).to receive(:er_wf_cc_to?).and_return(false)
      out = get_add_a_cc_changes({ value: 'a' }, { value: 'b' })
      expect(out).to eq(%w[a b])
    end

    # Line 431: build_cc_emails wraps the hash action with indifferent access so both key flavours work.
    it '#build_cc_emails wraps hash action with indifferent access (line 431)' do
      action = { rg_list: [], ag_list: [], external_emails: [], 'sr_lookup_fields' => {}, 'lookup_data' => [] }
      allow(self).to receive(:fetch_user_emails).and_return([])
      allow(self).to receive(:fetch_requester_group_names).and_return([])
      allow(self).to receive(:fetch_agent_group_names).and_return([])
      allow(self).to receive(:fetch_lookup_field_names).and_return([])
      allow(self).to receive(:fetch_external_emails).and_return([])
      out = build_cc_emails([], action, :add_a_cc)
      expect(out).to be_an(Array)
    end

    # Lines 650, 652, 658: build_send_email_to_emails non-hash action / non-hash full_action / sr_lookup_fields branch.
    it '#build_send_email_to_emails returns [] when action is blank' do
      expect(build_send_email_to_emails(nil, :send_email_to)).to eq([])
    end

    it '#build_send_email_to_emails handles non-hash full_action (line 652)' do
      action = { user: [], sr_lookup_fields: { '274' => [{ name: 'CC' }] } }
      allow(self).to receive(:get_user_emails).and_return([])
      allow(self).to receive(:get_lookup_values).and_return(['CC'])
      allow(self).to receive(:append_send_email_external_placeholders!)
      out = build_send_email_to_emails(action, :send_email_to, 'not-a-hash', :email_to)
      expect(out).to be_an(Array)
    end

    # Line 687: preprocess_reader_tokens_for_user_emails coerces non-string user entries via to_s.
    it '#preprocess_reader_tokens_for_user_emails coerces non-string user ids before resolving' do
      reader = { id: 'R1', value: '42', name: 'User 42', parent: 'reader' }
      action = { readers: [reader] }
      out = preprocess_reader_tokens_for_user_emails([42], action)
      expect(out).to include('User 42')
    end

    # Lines 817, 818, 821: build_send_email_reader_names_by_bucket non-hash, blank, no-bucket skips.
    it '#build_send_email_reader_names_by_bucket skips non-hash, blank reader, and no-bucket rows (lines 817, 818, 821)' do
      no_bucket_reader = { id: 'R1', value: 'v', name: 'N', parent: 'reader' } # no fieldName
      raw = ['raw_string', {}, no_bucket_reader]
      out = send(:build_send_email_reader_names_by_bucket, raw)
      expect(out).to eq({})
    end

    # Lines 829, 830, 836: merge_reader_names_into_send_email_bucket! non-hash, blank-value, string-key bucket guards.
    it '#merge_reader_names_into_send_email_bucket! is a no-op when bucket is not a hash (line 829)' do
      action = { email_to: 'plain' }
      expect { send(:merge_reader_names_into_send_email_bucket!, action, :email_to, Set.new(['R Name'])) }.not_to raise_error
    end

    it '#merge_reader_names_into_send_email_bucket! is a no-op when value is blank (line 830)' do
      action = { email_to: { user: ['R1'] } }
      expect { send(:merge_reader_names_into_send_email_bucket!, action, :email_to, Set.new) }.not_to raise_error
      expect(action[:email_to][:user]).to eq(['R1'])
    end

    it '#merge_reader_names_into_send_email_bucket! mirrors users to string-keyed :user (line 836)' do
      action = { email_to: { 'user' => ['R1'] } }
      send(:merge_reader_names_into_send_email_bucket!, action, :email_to, Set.new(['R Name']))
      expect(action[:email_to]['user']).to include('R Name')
    end

    # Lines 843, 848, 852, 854, 858: apply_send_email_agent_group_reader_resolution! flow.
    it '#apply_send_email_agent_group_reader_resolution! is a no-op for non-agent/group actions (line 843)' do
      action = { email_to: 'orig' }
      send(:apply_send_email_agent_group_reader_resolution!, action, 'send_email_to', [])
      expect(action[:email_to]).to eq('orig')
    end

    it '#apply_send_email_agent_group_reader_resolution! falls back to first reader name for INPUT_DATA tokens (lines 848, 852, 854)' do
      reader = { id: 'R1', value: Itil::WorkflowNodeCentralMethods::INPUT_DATA, name: 'Reader Name', parent: 'reader' }
      action = { email_to: Itil::WorkflowNodeCentralMethods::INPUT_DATA, readers: [reader] }
      send(:apply_send_email_agent_group_reader_resolution!, action, 'send_email_to_agent', [reader, 'not-a-hash'])
      expect(action[:email_to]).to eq('Reader Name')
    end

    it '#apply_send_email_agent_group_reader_resolution! mirrors resolved value to string :email_to (line 858)' do
      reader = { id: 'R1', value: 'R1.agent', name: 'Resolved Agent', parent: 'reader' }
      action = { 'readers' => [reader], 'email_to' => 'R1.agent' }
      send(:apply_send_email_agent_group_reader_resolution!, action, 'send_email_to_agent', [reader])
      expect(action['email_to']).to eq('Resolved Agent')
    end

    # Lines 908-912: compare_send_email_to_agent_group_reader_ref_diff guards and equality short-circuit.
    it '#compare_send_email_to_agent_group_reader_ref_diff handles non-hash inputs and equal pairs (lines 908-912)' do
      result = send(:compare_send_email_to_agent_group_reader_ref_diff, :send_email_to_agent, 'plain', nil)
      expect(result).to be_nil
    end

    it '#compare_send_email_to_agent_group_reader_ref_diff emits id/name when audit display name differs' do
      old_action = { email_to: 'R1.agent', readers: [{ id: 'R1', value: 'R1.agent', name: 'Old Agent', parent: 'reader' }] }
      new_action = { email_to: 'R1.agent', readers: [{ id: 'R1', value: 'R1.agent', name: 'New Agent', parent: 'reader' }] }
      result = send(:compare_send_email_to_agent_group_reader_ref_diff, :send_email_to_agent, old_action, new_action)
      expect(result).not_to be_nil
      expect(result[:id]).to eq(['R1.agent', 'R1.agent'])
    end

    # Lines 939, 940, 942, 943: apply_custom_field_type_mutations! lookup branches for empty/nil actions.
    it '#apply_custom_field_type_mutations! processes lookup field values for both old and new actions (lines 939, 940, 942, 943)' do
      old_action = { name: 'append___custom_multi_lookup', value: ['a'] }
      new_action = { name: 'append___custom_multi_lookup', value: ['b'] }
      changes = {}
      allow(self).to receive(:lookup_field_values)
      send(:apply_custom_field_type_mutations!, old_action, new_action, 'custom_multi_lookup', 'custom_multi_lookup', changes)
      expect(self).to have_received(:lookup_field_values).twice
    end

    # Lines 941-943: plain custom_lookup skips multilevel name rewriting but still normalizes lookups.
    it '#apply_custom_field_type_mutations! calls lookup_field_values for custom_lookup without mutating append___ names (lines 941-943)' do
      old_action = { name: 'my_lookup_col', value: '1' }
      new_action = { name: 'my_lookup_col', value: '2' }
      changes = {}
      allow(self).to receive(:lookup_field_values)
      send(:apply_custom_field_type_mutations!, old_action, new_action, 'custom_lookup', 'custom_lookup', changes)
      expect(old_action[:name]).to eq('my_lookup_col')
      expect(new_action[:name]).to eq('my_lookup_col')
      expect(self).to have_received(:lookup_field_values).twice
    end

    it '#send_email_to_action_audit_display_name returns raw numeric string when field has no DB table mapping (lines 341-342)' do
      action = { email_to: '12345' }
      allow(self).to receive(:get_table_name_for_field).with(:orphan_bucket).and_return(nil)
      expect(send_email_to_action_audit_display_name(action, :orphan_bucket)).to eq('12345')
    end

    it '#sanitize_params_for_email_based_actions copies symbol readers from string-keyed payloads (lines 131-133)' do
      readers = [{ id: 'R1', parent: 'reader', value: 'v', name: 'N', fieldName: 'email_to' }]
      action = {
        name: 'send_email_to',
        email_to: { user: [], external_emails: [] },
        email_cc: { user: [], external_emails: [] },
        email_bcc: { user: [], external_emails: [] },
        'readers' => readers
      }
      expect(action[:readers]).to be_blank
      allow(self).to receive(:strip_matching_reader_tokens_from_all_send_email_buckets!)
      allow(self).to receive(:merge_eligible_reader_names_into_send_email_user_buckets!)
      allow(self).to receive(:resolve_send_email_reader_user_tokens)
      allow(self).to receive(:resolve_send_email_external_emails!)
      sanitize_params_for_email_based_actions(action)
      expect(action[:readers]).to eq(readers)
    end

    it '#get_add_a_cc_changes compares scalar values when er_wf_cc_to? is disabled (lines 424-427)' do
      allow(Account.current).to receive(:er_wf_cc_to?).and_return(false)
      expect(get_add_a_cc_changes({ value: 'same' }, { value: 'same' }, :add_a_cc)).to be_nil
      expect(get_add_a_cc_changes({ value: 'a' }, { value: 'b' }, :add_a_cc)).to eq(%w[a b])
    end

    it '#build_cc_emails stringifies inbound action hashes to indifferent access (line 431)' do
      action = ActiveSupport::HashWithIndifferentAccess.new(value: %w[1], rg_list: [], ag_list: [], sr_lookup_fields: {}, lookup_data: {})
      allow(self).to receive(:fetch_user_emails).and_return([])
      allow(self).to receive(:fetch_requester_group_names).and_return([])
      allow(self).to receive(:fetch_agent_group_names).and_return([])
      allow(self).to receive(:fetch_lookup_field_names).and_return([])
      allow(self).to receive(:fetch_external_emails).and_return([])
      allow(self).to receive(:normalize_email_list).and_return(%w[list@example.com])
      expect(build_cc_emails([], action, :add_a_cc)).to eq(%w[list@example.com])
    end
  end

  # Targeted line + branch coverage for workflow_action_central_methods.rb
  # Each example explicitly hits the listed line and exercises the relevant true/false branch.
  context 'targeted coverage gaps in workflow_action_central_methods.rb' do
    before(:each) do
      @module_type = :ticket
      @target_type = :ticket
    end

    # Line 73: users.reject! { |u| u == rid || u.to_s == rid.to_s } when reader id is present.
    it 'strip_matching_reader_tokens_from_send_email_users! rejects users by reader id (line 73)' do
      reader = { id: 'R1', value: 'r_value', name: 'R Name', parent: 'reader', fieldName: 'email_to' }
      users  = %w[R1 r_value keep]
      action = { readers: [reader] }
      strip_matching_reader_tokens_from_send_email_users!(users, action, :email_to)
      expect(users).to eq(['keep'])
    end

    # Line 73 (false branch): when reader id is blank, the rid-rejection block is skipped.
    it 'strip_matching_reader_tokens_from_send_email_users! skips id-rejection when reader has no id (line 73 false branch)' do
      reader = { id: nil, value: 'r_value', name: 'R Name', parent: 'reader', fieldName: 'email_to' }
      users  = %w[r_value keep]
      allow(self).to receive(:reader_placeholder_row_for_audit?).and_return(true)
      action = { readers: [reader] }
      strip_matching_reader_tokens_from_send_email_users!(users, action, :email_to)
      expect(users).to eq(['keep'])
    end

    # Lines 121-123: resolve_send_email_reader_user_tokens writes resolved users to symbol :user.
    it 'resolve_send_email_reader_user_tokens assigns symbol :user when bucket has only :user (line 121-122)' do
      reader = { id: 'R1', value: 'R1.user', name: 'Resolved User', parent: 'reader' }
      action = { readers: [reader], email_to: { user: ['R1.user'], external_emails: [] } }
      resolve_send_email_reader_user_tokens(action)
      expect(action[:email_to][:user]).to include('Resolved User')
      expect(action[:email_to]).not_to have_key('user')
    end

    # Line 123: mirrors resolved users to string-keyed 'user' when bucket already had string key.
    it "resolve_send_email_reader_user_tokens mirrors resolved users to 'user' string key (line 123)" do
      reader = { id: 'R1', value: 'R1.user', name: 'Resolved User', parent: 'reader' }
      action = { readers: [reader], email_to: { 'user' => ['R1.user'] } }
      resolve_send_email_reader_user_tokens(action)
      expect(action[:email_to]['user']).to include('Resolved User')
    end

    # Line 121 (false branch): bucket whose users came from a Hash#default (so users.blank? is false but
    # neither :user nor 'user' is actually a stored key). The if-condition must short-circuit to else.
    it 'resolve_send_email_reader_user_tokens skips assignment when neither :user nor "user" key is set (line 121 else branch)' do
      bucket = Hash.new(['default_value'])
      bucket[:other_key] = 'present'
      reader = { id: 'R1', value: 'R1.user', name: 'Resolved User', parent: 'reader' }
      action = { readers: [reader], email_to: bucket }
      resolve_send_email_reader_user_tokens(action)
      expect(bucket.key?(:user)).to be false
      expect(bucket.key?('user')).to be false
    end

    # Line 132: sanitize_params_for_email_based_actions copies string-keyed readers to :readers
    # when the symbol key is blank but raw payload provided.
    it 'sanitize_params_for_email_based_actions copies "readers" to :readers when symbol key is blank (line 132)' do
      readers = [{ id: 'R1', parent: 'reader', value: 'v', name: 'N', fieldName: 'email_to' }]
      action  = {
        name: 'send_email_to',
        email_to: { user: [], external_emails: [] },
        email_cc: { user: [], external_emails: [] },
        email_bcc: { user: [], external_emails: [] },
        'readers' => readers
      }
      expect(action[:readers]).to be_blank
      allow(self).to receive(:strip_reader_tokens_from_all_send_email_buckets!)
      allow(self).to receive(:merge_eligible_reader_names_into_send_email_user_buckets!)
      allow(self).to receive(:resolve_send_email_reader_user_tokens)
      allow(self).to receive(:resolve_send_email_external_emails!)
      sanitize_params_for_email_based_actions(action)
      expect(action[:readers]).to eq(readers)
    end

    # Line 160: sanitize_params_for_add_watcher rewrites scalar value to reader name.
    it 'sanitize_params_for_add_watcher rewrites scalar value matching reader value to reader name (line 160-162)' do
      reader = { id: 'R1', value: 'reader_val', name: 'Watcher Reader', parent: 'reader' }
      action = { readers: [reader], value: 'reader_val' }
      sanitize_params_for_add_watcher(action)
      expect(action[:value]).to eq('Watcher Reader')
    end

    # Line 160 (false branch): blank scalar value is left as-is.
    it 'sanitize_params_for_add_watcher leaves blank scalar value untouched (line 160 false branch)' do
      reader = { id: 'R1', value: 'reader_val', name: 'Watcher Reader', parent: 'reader' }
      action = { readers: [reader], value: nil }
      sanitize_params_for_add_watcher(action)
      expect(action[:value]).to be_nil
    end

    # Line 185: sanitize_params_for_add_a_cc rewrites scalar value matching reader value to reader name.
    it 'sanitize_params_for_add_a_cc rewrites scalar value matching reader value to reader name (line 185-187)' do
      reader = { id: 'R1', value: 'cc_val', name: 'CC Reader', parent: 'reader' }
      allow(self).to receive(:reader_placeholder_row_for_audit?).and_return(true)
      action = { readers: [reader], value: 'cc_val' }
      sanitize_params_for_add_a_cc(action)
      expect(action[:value]).to eq('CC Reader')
    end

    # Line 185 (false branch): blank scalar value short-circuits the elsif (no rewrite).
    it 'sanitize_params_for_add_a_cc leaves blank scalar value untouched (line 185 false branch)' do
      reader = { id: 'R1', value: 'cc_val', name: 'CC Reader', parent: 'reader' }
      allow(self).to receive(:reader_placeholder_row_for_audit?).and_return(true)
      action = { readers: [reader], value: nil }
      sanitize_params_for_add_a_cc(action)
      expect(action[:value]).to be_nil
    end

    # Line 222: sanitize_params dispatches to sanitize_params_for_add_a_cc when name == 'add_a_cc'.
    it 'sanitize_params routes add_a_cc through sanitize_params_for_add_a_cc (line 222 then branch)' do
      reader = { id: 'R1', value: 'cc_val', name: 'CC Reader', parent: 'reader' }
      allow(self).to receive(:reader_placeholder_row_for_audit?).and_return(true)
      action = { name: 'add_a_cc', readers: [reader], value: 'cc_val' }
      sanitize_params(action, 'workflow')
      expect(action[:value]).to eq('CC Reader')
    end

    # Line 222 (else branch): name == 'add_a_cc' but readers_raw is blank → skip dispatch entirely.
    it 'sanitize_params skips sanitize_params_for_add_a_cc when readers are blank (line 222 else branch)' do
      action = { name: 'add_a_cc', value: 'cc_val' }
      expect(self).not_to receive(:sanitize_params_for_add_a_cc)
      sanitize_params(action, 'workflow')
      expect(action[:value]).to eq('cc_val')
    end

    # Line 344: pair&.first returns the resolved name from fetch_field_name_for_ids.
    it 'send_email_to_action_audit_display_name returns the first element of fetch_field_name_for_ids result (line 344)' do
      action = { email_to: '42' }
      allow(self).to receive(:get_table_name_for_field).with(:user_id).and_return('users')
      allow(self).to receive(:get_hash_based_on_field).with(:user_id).and_return({})
      allow(self).to receive(:fetch_field_name_for_ids).with('42', '42', 'users', {}).and_return(%w[Alice Alice])
      expect(send_email_to_action_audit_display_name(action, :user_id)).to eq('Alice')
    end

    # Line 344 (nil branch): pair is nil → pair&.first returns nil.
    it 'send_email_to_action_audit_display_name returns nil when fetch_field_name_for_ids returns nil (line 344 nil branch)' do
      action = { email_to: '99' }
      allow(self).to receive(:get_table_name_for_field).with(:user_id).and_return('users')
      allow(self).to receive(:get_hash_based_on_field).with(:user_id).and_return({})
      allow(self).to receive(:fetch_field_name_for_ids).and_return(nil)
      expect(send_email_to_action_audit_display_name(action, :user_id)).to be_nil
    end

    # Line 426: get_add_a_cc_changes returns nil when scalar values match (er_wf_cc_to? off).
    it 'get_add_a_cc_changes returns nil when scalar values match (line 426 nil branch)' do
      allow(Account.current).to receive(:er_wf_cc_to?).and_return(false)
      expect(get_add_a_cc_changes({ value: 'same' }, { value: 'same' })).to be_nil
    end

    # Line 426 (diff branch): er_wf_cc_to? off and scalar values differ → returns [old, new].
    it 'get_add_a_cc_changes returns scalar diff [old, new] when values differ (line 426)' do
      allow(Account.current).to receive(:er_wf_cc_to?).and_return(false)
      expect(get_add_a_cc_changes({ value: 'a' }, { value: 'b' })).to eq(%w[a b])
    end

    # Line 431: build_cc_emails wraps Hash inputs with indifferent access so symbol/string keys work.
    it 'build_cc_emails wraps Hash action with indifferent access (line 431 then branch)' do
      action = { rg_list: [], ag_list: [], external_emails: [], 'sr_lookup_fields' => {}, 'lookup_data' => [] }
      allow(self).to receive_messages(
        fetch_user_emails: [],
        fetch_requester_group_names: [],
        fetch_agent_group_names: [],
        fetch_lookup_field_names: [],
        fetch_external_emails: []
      )
      expect(build_cc_emails([], action, :add_a_cc)).to be_an(Array)
    end

    # Line 431 (else branch): non-Hash input is left as-is and downstream fetchers handle gracefully.
    it 'build_cc_emails skips indifferent-access wrap for non-Hash inputs (line 431 else branch)' do
      allow(self).to receive_messages(
        fetch_user_emails: [],
        fetch_requester_group_names: [],
        fetch_agent_group_names: [],
        fetch_lookup_field_names: [],
        fetch_external_emails: []
      )
      expect(build_cc_emails([], nil, :add_a_cc)).to eq([])
    end

    # Lines 848 + 854: apply_send_email_agent_group_reader_resolution! INPUT_DATA fallback.
    it 'apply_send_email_agent_group_reader_resolution! falls back to first reader name on INPUT_DATA token (lines 848, 852, 854)' do
      reader = {
        id: 'R1',
        value: Itil::WorkflowNodeCentralMethods::INPUT_DATA,
        name: 'Reader Name',
        parent: 'reader'
      }
      action = { email_to: Itil::WorkflowNodeCentralMethods::INPUT_DATA, readers: [reader] }
      send(:apply_send_email_agent_group_reader_resolution!, action, 'send_email_to_agent', [reader, 'not-a-hash'])
      expect(action[:email_to]).to eq('Reader Name')
    end

    # Line 848 (else branch): non-string resolved value skips the fallback block.
    it 'apply_send_email_agent_group_reader_resolution! skips fallback when resolved value is not a String (line 848 else branch)' do
      action = { email_to: nil, readers: [] }
      allow(self).to receive(:resolve_reader_placeholder_value).and_return(nil)
      send(:apply_send_email_agent_group_reader_resolution!, action, 'send_email_to_agent', [])
      expect(action[:email_to]).to be_nil
    end

    # Line 852: filter_map ternary — both then (Hash) and else (non-Hash) branches.
    # We need the resolve to leave email_to as INPUT_DATA so the inner if (line 850) is entered.
    # Using readers_raw entries that are NOT eligible for placeholder resolution makes
    # resolve_reader_placeholder_value return INPUT_DATA unchanged; the fallback filter_map
    # then iterates the raw list — including the non-Hash entry — exercising both ternary arms.
    it 'apply_send_email_agent_group_reader_resolution! filter_map hits both ternary arms (line 852 then + else branches)' do
      ineligible_hash_reader = { id: '999', value: 'foo', name: 'Some Name' }
      raw_readers = [ineligible_hash_reader, 'string-not-hash']
      action = {
        email_to: Itil::WorkflowNodeCentralMethods::INPUT_DATA,
        readers: raw_readers
      }
      send(:apply_send_email_agent_group_reader_resolution!, action, 'send_email_to_agent', raw_readers)
      expect(action[:email_to]).to eq('Some Name')
    end

    # Line 854 (else branch): when fallback is blank (no readers with names), keep the resolved string as-is.
    it 'apply_send_email_agent_group_reader_resolution! retains resolved string when fallback is blank (line 854 else branch)' do
      action = { email_to: Itil::WorkflowNodeCentralMethods::INPUT_DATA, readers: [{ id: 'R1', value: 'v' }] }
      send(:apply_send_email_agent_group_reader_resolution!, action, 'send_email_to_agent', [{ id: 'R1', value: 'v' }])
      expect(action[:email_to]).to eq(Itil::WorkflowNodeCentralMethods::INPUT_DATA)
    end

    # Lines 940 + 943: apply_custom_field_type_mutations! rewrites multiselect names and runs lookup_field_values
    # for both old and new actions when field_type is custom_multi_lookup.
    it 'apply_custom_field_type_mutations! rewrites multiselect name on new_action and calls lookup_field_values (lines 940, 943)' do
      old_action = { name: 'append___multi_lookup', value: ['1'] }
      new_action = { name: 'append___multi_lookup', value: ['2'] }
      changes = {}
      allow(self).to receive(:lookup_field_values)
      send(:apply_custom_field_type_mutations!, old_action, new_action, 'custom_multi_lookup', 'custom_multi_lookup', changes)
      expect(old_action[:name]).to eq('multi_lookup')
      expect(new_action[:name]).to eq('multi_lookup')
      expect(self).to have_received(:lookup_field_values).with(old_action)
      expect(self).to have_received(:lookup_field_values).with(new_action)
    end

    # Line 940 (false branch): blank new_action[:name] skips the multiselect rename for new side.
    it 'apply_custom_field_type_mutations! skips multiselect rename on blank new_action name (line 940 false branch)' do
      old_action = { name: 'append___multi_lookup', value: ['1'] }
      new_action = { name: nil, value: nil }
      changes = {}
      allow(self).to receive(:lookup_field_values)
      send(:apply_custom_field_type_mutations!, old_action, new_action, 'custom_multi_lookup', 'custom_multi_lookup', changes)
      expect(old_action[:name]).to eq('multi_lookup')
      expect(new_action[:name]).to be_nil
    end

    # Line 943 (false branch): blank new_action skips lookup_field_values on new side.
    it 'apply_custom_field_type_mutations! skips lookup_field_values when new_action is blank (line 943 false branch)' do
      old_action = { name: 'my_lookup', value: ['1'] }
      new_action = {}
      changes = {}
      allow(self).to receive(:lookup_field_values)
      send(:apply_custom_field_type_mutations!, old_action, new_action, 'custom_lookup', 'custom_lookup', changes)
      expect(self).to have_received(:lookup_field_values).with(old_action)
      expect(self).not_to have_received(:lookup_field_values).with(new_action)
    end
  end
end
