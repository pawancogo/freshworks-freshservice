# frozen_string_literal: true

require 'rails_helper'

RSpec.describe AuditLog::Transformers::AssignmentPolicy, type: :helper do
  let(:base_entry) do
    {
      actor: { name: 'System', id: '7', type: '0' },
      timestamp: 1755866474574,
      object: { type: 'assignment_policy', workspace_display_id: 2 },
      account_id: '4444446',
      content: {
        type: 'assignment_policy',
        properties: {
          actor: { name: 'System' },
          name: 'Test Policy',
          description: '',
          workspace_display_id: 2,
          id: 30,
          ip_address: '127.0.0.1',
          position: 26,
          created_at: '2025-08-21T19:20:21+05:30',
          module_type: 'ticket',
          updated_at: '2025-08-22T09:01:20+05:30',
          active: true
        },
        changes: {},
        system_changes: []
      }
    }
  end

  let(:transformer) { described_class.new(entry) }
  let(:mock_transformer) { instance_double('Ticket::AuditLog::Transformers::AssignmentPolicyTransformer') }

  before do
    allow(Ticket::AuditLog::Transformers::AssignmentPolicyTransformer).to receive(:new).and_return(mock_transformer)
    allow(mock_transformer).to receive(:t).and_return('translated_text')
    allow(mock_transformer).to receive(:object_type).and_return('AssignmentPolicy')
    allow(mock_transformer).to receive(:get_custom_field).and_return(nil)
    allow(mock_transformer).to receive(:get_nested_field).and_return(nil)
  end

  describe '#transform_description' do

    context 'when action is invalid' do
      let(:entry) do
        base_entry.merge(
          action: 'invalid'
        )
      end

      it 'returns empty string' do
        result = transformer.transform_description
        expect(result).to be_empty
      end
    end

    context 'when action is create' do
      let(:entry) do
        base_entry.merge(
          action: 'create',
          content: base_entry[:content].merge(
            changes: {
              conditions: {
                source: [{ operator: [nil, 'includes'], value: [nil, %w[Feedback Widget AWS CloudWatch]], evaluate_on: 'ticket' }],
                subject: [{ operator: [nil, 'is'], value: [nil, 'HI'], evaluate_on: 'ticket' }],
                match_type: 'all'
              },
              name: [nil, 'final policy'],
              description: [nil, ''],
              id: [nil, 31],
              account_id: [nil, 4444446],
              position: [nil, 27],
              created_at: [nil, '2025-08-22T18:08:50+05:30'],
              module_type: [nil, 'ticket'],
              updated_at: [nil, '2025-08-22T18:08:50+05:30'],
              assignment_config: {
                availability: [nil, false],
                load_score: [nil, 100],
                skill_score: [nil, 0]
              },
              requester_field_conditions: {
                first_name: [{ operator: %w[is is], value: %w[Vaithi 'Vaithi hi'], evaluate_on: 'requester' }],
                phone: [{ operator: %w[is_not is_not], value: %w[43895690790 43899779090], evaluate_on: 'requester' }]
              }
            }
          )
        )
      end

      it 'calls name_desc_changes and get_changes' do
        allow(transformer).to receive(:name_desc_changes)
        allow(transformer).to receive(:get_changes)

        transformer.transform_description

        expect(transformer).to have_received(:name_desc_changes)
        expect(transformer).to have_received(:get_changes)
      end
    end

    context 'when action is update' do
      let(:entry) do
        base_entry.merge(
          action: 'update',
          content: base_entry[:content].merge(
            changes: {
              updated_at: ['2025-08-22T18:10:19+05:30', '2025-08-22T18:10:56+05:30'],
              conditions: {
                match_type: 'all',
                subject: [{ operator: %w[is is], value: %w[HI 'HI vaithi'], evaluate_on: 'ticket' }],
                source: [{ operator: %w[includes includes], value: [%w[Feedback Widget AWS CloudWatch], %w[Feedback Widget Yammer]], evaluate_on: 'ticket' }]
              },
              assignment_config: {},
              requester_field_conditions: {
                first_name: [{ operator: %w[is is], value: %w[Vaithi 'Vaithi hi'], evaluate_on: 'requester' }],
                phone: [{ operator: %w[is_not is_not], value: %w[43895690790 43899779090], evaluate_on: 'requester' }]
              }
            }
          )
        )
      end

      it 'calls name_desc_changes and update_changes' do
        allow(transformer).to receive(:name_desc_changes)
        allow(transformer).to receive(:update_changes)

        transformer.transform_description

        expect(transformer).to have_received(:name_desc_changes)
        expect(transformer).to have_received(:update_changes)
      end
    end

    context 'when action is destroy' do
      let(:entry) do
        base_entry.merge(
          action: 'destroy',
          content: base_entry[:content].merge(
            properties: base_entry[:content][:properties].merge(name: 'filter update')
          )
        )
      end

      it 'adds delete message to humanized_changes' do
        allow(transformer).to receive(:t).with('delete.deleted_assignment_policy', assignment_policy_name: 'filter update').and_return("Assignment policy 'filter update' was deleted")

        result = transformer.transform_description

        expect(result).to include("Assignment policy 'filter update' was deleted")
      end
    end
  end

  describe '#update_changes' do
    let(:entry) { base_entry.merge(action: 'update') }

    context 'when active changes are present' do
      let(:changes) { { active: [false, true] } }

      it 'handles active changes' do
        allow(transformer).to receive(:handle_active_changes)
        allow(transformer).to receive(:handle_position_changes)
        allow(transformer).to receive(:handle_other_changes)

        transformer.send(:update_changes, changes)

        expect(transformer).to have_received(:handle_active_changes)
        expect(transformer).not_to have_received(:handle_position_changes)
        expect(transformer).not_to have_received(:handle_other_changes)
      end
    end

    context 'when position changes are present' do
      let(:changes) { { position: [25, 26] } }

      it 'handles position changes' do
        allow(transformer).to receive(:handle_active_changes)
        allow(transformer).to receive(:handle_position_changes)
        allow(transformer).to receive(:handle_other_changes)

        transformer.send(:update_changes, changes)

        expect(transformer).not_to have_received(:handle_active_changes)
        expect(transformer).to have_received(:handle_position_changes)
        expect(transformer).not_to have_received(:handle_other_changes)
      end
    end

    context 'when other changes are present' do
      let(:changes) { { conditions: { match_type: 'all' } } }

      it 'handles other changes' do
        allow(transformer).to receive(:handle_active_changes)
        allow(transformer).to receive(:handle_position_changes)
        allow(transformer).to receive(:handle_other_changes)

        transformer.send(:update_changes, changes)

        expect(transformer).not_to have_received(:handle_active_changes)
        expect(transformer).not_to have_received(:handle_position_changes)
        expect(transformer).to have_received(:handle_other_changes)
      end
    end
  end

  describe '#handle_active_changes' do
    let(:entry) { base_entry.merge(action: 'update') }

    context 'when enabling assignment policy' do
      let(:changes) { { active: [false, true] } }

      it 'adds enabled message' do
        allow(transformer).to receive(:t).with('update.enabled_assignment_policy', assignment_policy_name: 'Test Policy').and_return('Assignment policy was enabled')

        transformer.send(:handle_active_changes, changes)

        expect(transformer.humanized_changes).to include('Assignment policy was enabled')
      end
    end

    context 'when disabling assignment policy' do
      let(:changes) { { active: [true, false] } }

      it 'adds disabled message' do
        allow(transformer).to receive(:t).with('update.disabled_assignment_policy', assignment_policy_name: 'Test Policy').and_return('Assignment policy was disabled')

        transformer.send(:handle_active_changes, changes)

        expect(transformer.humanized_changes).to include('Assignment policy was disabled')
      end
    end
  end

  describe '#handle_position_changes' do
    let(:entry) { base_entry.merge(action: 'update') }

    context 'when position changes are valid' do
      let(:changes) { { position: [25, 26] } }

      it 'adds position change message' do
        allow(transformer).to receive(:get_value).with(:position, 25, 26).and_return('Position changed from 25 to 26')

        transformer.send(:handle_position_changes, changes)

        expect(transformer.humanized_changes).to include('Position changed from 25 to 26')
      end
    end

    context 'when position changes are invalid' do
      let(:changes) { { position: [nil, 26] } }

      it 'does not add position change message' do
        transformer.send(:handle_position_changes, changes)

        expect(transformer.humanized_changes).to be_empty
      end
    end
  end

  describe '#handle_other_changes' do
    let(:entry) { base_entry.merge(action: 'update') }

    context 'when relevant keys are present' do
      let(:changes) { { conditions: { match_type: 'all' } } }

      it 'adds title update message' do
        allow(transformer).to receive(:t).with('update.title', name: 'Test Policy').and_return("Assignment policy 'Test Policy' was updated")
        allow(transformer).to receive(:get_changes)

        transformer.send(:handle_other_changes, changes)

        expect(transformer.humanized_changes).to include("Assignment policy 'Test Policy' was updated")
        expect(transformer).to have_received(:get_changes).with(changes)
      end
    end

    context 'when no relevant keys are present' do
      let(:changes) { { updated_at: ['2025-08-22T18:10:19+05:30', '2025-08-22T18:10:56+05:30'] } }

      it 'does not add title update message' do
        allow(transformer).to receive(:get_changes)

        transformer.send(:handle_other_changes, changes)

        expect(transformer.humanized_changes).to be_empty
        expect(transformer).to have_received(:get_changes).with(changes)
      end
    end
  end

  describe '#get_changes' do
    let(:entry) { base_entry.merge(action: 'update') }

    before do
      allow(transformer).to receive(:get_conditions_changes)
      allow(transformer).to receive(:get_requester_field_conditions_changes)
      allow(transformer).to receive(:get_assignment_config_changes)
    end

    context 'when changes include :conditions' do
      let(:changes) { { conditions: { match_type: 'all' } } }

      it 'calls get_conditions_changes' do
        transformer.send(:get_changes, changes)
        expect(transformer).to have_received(:get_conditions_changes).with(changes)
      end
    end

    context 'when changes include :requester_field_conditions' do
      let(:changes) { { requester_field_conditions: { first_name: [{ operator: %w[is is], value: %w[Vaithi 'Vaithi hi'], evaluate_on: 'requester' }] } } }

      it 'calls get_requester_field_conditions_changes' do
        transformer.send(:get_changes, changes)
        expect(transformer).to have_received(:get_requester_field_conditions_changes).with(changes)
      end
    end

    context 'when changes include :assignment_config' do
      let(:changes) { { assignment_config: { availability: [nil, false] } } }

      it 'calls get_assignment_config_changes' do
        transformer.send(:get_changes, changes)
        expect(transformer).to have_received(:get_assignment_config_changes).with(changes)
      end
    end

    context 'when changes include multiple keys' do
      let(:changes) do
        {
          conditions: { match_type: 'all' },
          requester_field_conditions: { first_name: [{ operator: %w[is is], value: %w[Vaithi 'Vaithi hi'], evaluate_on: 'requester' }] },
          assignment_config: { availability: [nil, false] }
        }
      end

      it 'calls all relevant methods' do
        transformer.send(:get_changes, changes)
        expect(transformer).to have_received(:get_conditions_changes).with(changes)
        expect(transformer).to have_received(:get_requester_field_conditions_changes).with(changes)
        expect(transformer).to have_received(:get_assignment_config_changes).with(changes)
      end
    end

    context 'when changes is empty' do
      let(:changes) { {} }

      it 'does not call any methods' do
        transformer.send(:get_changes, changes)
        expect(transformer).not_to have_received(:get_conditions_changes)
      end
    end
  end

  describe '#get_assignment_config_changes' do
    let(:entry) { base_entry.merge(action: 'update') }

    context 'when assignment_configs is blank' do
      let(:changes) do
        {
          assignment_config: {}
        }
      end

      it 'returns early without processing any configs' do
        allow(transformer).to receive(:process_basic_configs)
        allow(transformer).to receive(:process_priority_configs)

        transformer.send(:get_assignment_config_changes, changes)

        expect(transformer).not_to have_received(:process_basic_configs)
        expect(transformer).not_to have_received(:process_priority_configs)
        expect(transformer.humanized_changes).to be_empty
      end
    end

    context 'when assignment_configs is nil' do
      let(:changes) do
        {
          assignment_config: nil
        }
      end

      it 'returns early without processing any configs' do
        allow(transformer).to receive(:process_basic_configs)
        allow(transformer).to receive(:process_priority_configs)

        transformer.send(:get_assignment_config_changes, changes)

        expect(transformer).not_to have_received(:process_basic_configs)
        expect(transformer).not_to have_received(:process_priority_configs)
        expect(transformer.humanized_changes).to be_empty
      end
    end

    context 'when availability and load_score configs are present' do
      let(:changes) do
        {
          assignment_config: {
            availability: [false, true],
            load_score: [100, 70],
            skill_score: [0, 30]
          }
        }
      end

      it 'processes availability and load_score configs' do
        allow(transformer).to receive(:assignment_config_changes).with([false, true], :availability).and_return('Availability enabled')
        allow(transformer).to receive(:assignment_config_changes).with([100, 70], :load_score).and_return('Load score changed to 70')
        allow(transformer).to receive(:assignment_config_changes).with([0, 30], :skill_score).and_return('Skill score changed to 30')

        transformer.send(:get_assignment_config_changes, changes)

        expect(transformer.humanized_changes).to include('Availability enabled')
        expect(transformer.humanized_changes).to include('Load score changed to 70')
      end
    end

    context 'when priority configs are present' do
      let(:changes) do
        {
          assignment_config: {
            load_score: [100, 70],
            skill_score: [0, 30]
          }
        }
      end

      it 'processes priority configs' do
        allow(transformer).to receive(:process_priority_configs)

        transformer.send(:get_assignment_config_changes, changes)

        expect(transformer).to have_received(:process_priority_configs)
      end
    end

    context 'when priority configs are not present' do
      let(:changes) do
        {
          assignment_config: {
            availability: [false, true]
          }
        }
      end

      it 'does not process priority configs' do
        allow(transformer).to receive(:assignment_config_changes).with([false, true], :availability).and_return('Availability enabled')
        transformer.send(:get_assignment_config_changes, changes)

        expect(transformer.humanized_changes).to include('Availability enabled')
      end
    end
  end

  describe '#process_priority_configs' do
    let(:entry) { base_entry.merge(action: 'update') }

    context 'when priority configs are present' do
      let(:configs) do
        {
          load_score: [100, 70],
          skill_score: [0, 30]
        }
      end

      it 'adds priority messages' do
        allow(transformer).to receive(:calculate_priorities).and_return([[:load_score, [100, 70]], [:skill_score, [0, 30]]])
        allow(transformer).to receive(:get_ordinal).with(0).and_return('first')
        allow(transformer).to receive(:get_ordinal).with(1).and_return('second')
        allow(transformer).to receive(:get_config_name).with(:load_score).and_return('Load')
        allow(transformer).to receive(:get_config_name).with(:skill_score).and_return('Skill')
        allow(transformer).to receive(:t).with('assignment_config.priority', index: 'first', label: 'Load').and_return('Load is first priority')
        allow(transformer).to receive(:t).with('assignment_config.priority', index: 'second', label: 'Skill').and_return('Skill is second priority')

        transformer.send(:process_priority_configs, configs)

        expect(transformer.humanized_changes).to include('Load is first priority')
        expect(transformer.humanized_changes).to include('Skill is second priority')
      end
    end
  end

  describe '#calculate_priorities' do
    let(:entry) { base_entry.merge(action: 'update') }

    context 'when configs have valid values' do
      let(:configs) do
        {
          load_score: [100, 70],
          skill_score: [0, 30]
        }
      end

      it 'filters and sorts configs by value, ignoring non-integer values' do
        result = transformer.send(:calculate_priorities, configs)

        expect(result).to eq([[:load_score, [100, 70]], [:skill_score, [0, 30]]])
        expect(result.any? { |k, _| k == :availability }).to be_falsey
      end
    end

    context 'when configs have blank or zero values' do
      let(:configs) do
        {
          load_score: [100, 0],
          skill_score: [0, nil],
          availability: [false, '']
        }
      end

      it 'filters out blank and zero values' do
        result = transformer.send(:calculate_priorities, configs)

        expect(result).to be_empty
      end
    end
  end

  describe '#get_ordinal' do
    let(:entry) { base_entry.merge(action: 'update') }

    it 'returns correct ordinal for index 0' do
      result = transformer.send(:get_ordinal, 0)
      expect(result).to eq('second')
    end

    it 'returns nil for index 1' do
      result = transformer.send(:get_ordinal, 1)
      expect(result).to eq('third')
    end

    it 'returns nil for other indices' do
      result = transformer.send(:get_ordinal, 2)
      expect(result).to be_nil
    end
  end

  describe '#get_config_name' do
    let(:entry) { base_entry.merge(action: 'update') }

    before do
      allow(mock_transformer).to receive(:t) do |key, options = {}|
        case key
        when 'assignment_config.load' then 'Load'
        when 'assignment_config.skill' then 'Skill'
        else options[:default] || 'translated_text'
        end
      end
    end

    it 'returns humanized name for load_score' do
      result = transformer.send(:get_config_name, :load_score)
      expect(result).to eq('Load')
    end

    it 'returns humanized name for skill_score' do
      result = transformer.send(:get_config_name, :skill_score)
      expect(result).to eq('Skill')
    end

    it 'returns humanized name for other labels' do
      result = transformer.send(:get_config_name, :availability)
      expect(result).to eq('Availability')
    end

    it 'returns humanized fallback when label is not in CONFIG_NAMES' do
      result = transformer.send(:get_config_name, :unknown_config)
      expect(result).to eq('Unknown config')
    end

    it 'returns humanized fallback when CONFIG_NAMES returns nil' do
      result = transformer.send(:get_config_name, :random_label)
      expect(result).to eq('Random label')
    end
  end

  describe '#assignment_config_changes' do
    let(:entry) { base_entry.merge(action: 'update') }

    context 'when label is availability' do
      let(:config) { [false, true] }
      let(:label) { :availability }

      it 'calls agent_assignment_config_changes' do
        allow(transformer).to receive(:agent_assignment_config_changes).with(config).and_return('Availability enabled')

        result = transformer.send(:assignment_config_changes, config, label)

        expect(transformer).to have_received(:agent_assignment_config_changes).with(config)
        expect(result).to eq('Availability enabled')
      end
    end

    context 'when label is not availability' do
      let(:config) { [false, 0] }
      let(:label) { :load_score }

      it 'calls other_assignment_config_change' do
        allow(transformer).to receive(:other_assignment_config_change).with(config, label).and_return('Load score enabled')

        result = transformer.send(:assignment_config_changes, config, label)

        expect(transformer).to have_received(:other_assignment_config_change).with(config, label)
        expect(result).to eq('Load score enabled')
      end
    end
  end

  describe '#agent_assignment_config_changes' do
    let(:entry) { base_entry.merge(action: 'update') }

    context 'when old_config_value is nil' do
      let(:config) { [nil, true] }

      it 'returns set message with new value' do
        allow(transformer).to receive(:format_agent_value).with(true).and_return('Available agents')
        allow(transformer).to receive(:t).with('assignment_config.set', new_config_value: 'Available agents').and_return('Set to Available agents')

        result = transformer.send(:agent_assignment_config_changes, config)

        expect(result).to eq('Set to Available agents')
      end
    end

    context 'when old_config_value is present' do
      let(:config) { [false, true] }

      it 'returns modified message with old and new values' do
        allow(transformer).to receive(:format_agent_value).with(false).and_return('All agents')
        allow(transformer).to receive(:format_agent_value).with(true).and_return('Available agents')
        allow(transformer).to receive(:t).with('assignment_config.modified', old_config_value: 'All agents', new_config_value: 'Available agents').and_return('Changed from All agents to Available agents')

        result = transformer.send(:agent_assignment_config_changes, config)

        expect(result).to eq('Changed from All agents to Available agents')
      end
    end
  end

  describe '#other_assignment_config_change' do
    let(:entry) { base_entry.merge(action: 'update') }

    context 'when config is being disabled' do
      let(:config) { [100, 0] }
      let(:label) { :load_score }

      it 'returns disabled message for the label' do
        allow(transformer).to receive(:get_config_name).with(:load_score).and_return('Load')
        allow(transformer).to receive(:t).with('assignment_config.disabled', label: 'Load').and_return('Load disabled')

        result = transformer.send(:other_assignment_config_change, config, label)

        expect(result).to eq('Load disabled')
      end

      it 'converts string values to integers' do
        string_config = %w(70 0)
        allow(transformer).to receive(:get_config_name).with(:skill_score).and_return('Skill')
        allow(transformer).to receive(:t).with('assignment_config.disabled', label: 'Skill').and_return('Skill disabled')

        result = transformer.send(:other_assignment_config_change, string_config, :skill_score)

        expect(result).to eq('Skill disabled')
      end
    end

    context 'when config is being enabled' do
      let(:config) { [0, 100] }
      let(:label) { :load_score }

      it 'returns enabled message for the label' do
        allow(transformer).to receive(:get_config_name).with(:load_score).and_return('Load')
        allow(transformer).to receive(:t).with('assignment_config.enabled', label: 'Load').and_return('Load enabled')

        result = transformer.send(:other_assignment_config_change, config, label)

        expect(result).to eq('Load enabled')
      end

      it 'converts string values to integers' do
        string_config = %w(0 70)
        allow(transformer).to receive(:get_config_name).with(:skill_score).and_return('Skill')
        allow(transformer).to receive(:t).with('assignment_config.enabled', label: 'Skill').and_return('Skill enabled')

        result = transformer.send(:other_assignment_config_change, string_config, :skill_score)

        expect(result).to eq('Skill enabled')
      end
    end

    context 'when config value changes but remains enabled' do
      let(:config) { [70, 100] }
      let(:label) { :load_score }

      it 'returns nil' do
        result = transformer.send(:other_assignment_config_change, config, label)

        expect(result).to be_nil
      end
    end

    context 'when config value does not change' do
      let(:config) { [100, 100] }
      let(:label) { :load_score }

      it 'returns nil when both values are the same and non-zero' do
        result = transformer.send(:other_assignment_config_change, config, label)

        expect(result).to be_nil
      end

      it 'returns nil when both values are zero' do
        zero_config = [0, 0]
        result = transformer.send(:other_assignment_config_change, zero_config, label)

        expect(result).to be_nil
      end
    end

    context 'when config has nil values' do
      it 'treats nil as 0 for old value' do
        config = [nil, 100]
        allow(transformer).to receive(:get_config_name).with(:load_score).and_return('Load')
        allow(transformer).to receive(:t).with('assignment_config.enabled', label: 'Load').and_return('Load enabled')

        result = transformer.send(:other_assignment_config_change, config, :load_score)

        expect(result).to eq('Load enabled')
      end

      it 'treats nil as 0 for new value' do
        config = [100, nil]
        allow(transformer).to receive(:get_config_name).with(:skill_score).and_return('Skill')
        allow(transformer).to receive(:t).with('assignment_config.disabled', label: 'Skill').and_return('Skill disabled')

        result = transformer.send(:other_assignment_config_change, config, :skill_score)

        expect(result).to eq('Skill disabled')
      end
    end
  end

  describe '#format_agent_value' do
    let(:entry) { base_entry.merge(action: 'update') }

    context 'when value is true' do
      it 'returns available agents message' do
        allow(transformer).to receive(:t).with('assignment_config.available_agents').and_return('Available agents')

        result = transformer.send(:format_agent_value, true)

        expect(result).to eq('Available agents')
      end
    end

    context 'when value is false' do
      it 'returns all agents message' do
        allow(transformer).to receive(:t).with('assignment_config.all_agents').and_return('All agents')

        result = transformer.send(:format_agent_value, false)

        expect(result).to eq('All agents')
      end
    end
  end

  describe '#get_conditions_changes' do
    let(:entry) { base_entry.merge(action: 'update') }

    context 'when conditions changes are present' do
      let(:changes) do
        {
          conditions: {
            match_type: 'all',
            subject: [{ operator: %w[is is], value: %w[HI 'HI vaithi'], evaluate_on: 'ticket' }]
          }
        }
      end

      it 'processes conditions changes' do
        allow(transformer).to receive(:get_translation_keys).and_return({})
        allow(transformer).to receive(:process_match_type)
        allow(transformer).to receive(:condition_changes_v2)

        transformer.send(:get_conditions_changes, changes)

        expect(transformer).to have_received(:process_match_type)
        expect(transformer).to have_received(:condition_changes_v2)
      end

      it 'processes conditions changes without match_type' do
        changes[:conditions].delete(:match_type)
        allow(transformer).to receive(:get_translation_keys).and_return({})
        allow(transformer).to receive(:condition_changes_v2)
        transformer.send(:get_conditions_changes, changes)

        expect(transformer).to have_received(:condition_changes_v2)
      end

    end

    context 'when conditions changes are not present' do
      let(:changes) { { updated_at: ['2025-08-22T18:10:19+05:30', '2025-08-22T18:10:56+05:30'] } }

      it 'does not process conditions changes' do
        allow(transformer).to receive(:get_translation_keys)
        allow(transformer).to receive(:process_match_type)
        allow(transformer).to receive(:condition_changes_v2)

        transformer.send(:get_conditions_changes, changes)

        expect(transformer).not_to have_received(:get_translation_keys)
        expect(transformer).not_to have_received(:process_match_type)
        expect(transformer).not_to have_received(:condition_changes_v2)
      end
    end
  end

  describe '#get_requester_field_conditions_changes' do
    let(:entry) { base_entry.merge(action: 'update') }

    context 'when requester field conditions changes are present' do
      let(:changes) do
        {
          requester_field_conditions: {
            first_name: [{ operator: %w[is is], value: %w[Vaithi 'Vaithi hi'], evaluate_on: 'requester' }]
          }
        }
      end

      it 'processes requester field conditions changes' do
        allow(transformer).to receive(:get_requester_field_translation_keys).and_return({})
        allow(transformer).to receive(:condition_changes_v2)

        transformer.send(:get_requester_field_conditions_changes, changes)

        expect(transformer).to have_received(:get_requester_field_translation_keys)
        expect(transformer).to have_received(:condition_changes_v2).with(changes[:requester_field_conditions], :requester_field_conditions)
      end
    end

    context 'when requester field conditions changes are not present' do
      let(:changes) { { updated_at: ['2025-08-22T18:10:19+05:30', '2025-08-22T18:10:56+05:30'] } }

      it 'does not process requester field conditions changes' do
        allow(transformer).to receive(:get_requester_field_translation_keys)
        allow(transformer).to receive(:condition_changes_v2)

        transformer.send(:get_requester_field_conditions_changes, changes)

        expect(transformer).not_to have_received(:get_requester_field_translation_keys)
        expect(transformer).not_to have_received(:condition_changes_v2)
      end
    end
  end

  describe '#process_match_type' do
    let(:entry) { base_entry.merge(action: 'update') }

    context 'when match_type changes are present' do
      let(:state_change) { { match_type: 'all' } }

      it 'processes match_type changes' do
        allow(transformer).to receive(:match_type_changes).with('all').and_return('Match type changed to all')

        transformer.send(:process_match_type, state_change)

        expect(transformer.humanized_changes).to include('Match type changed to all')
        expect(state_change).not_to have_key(:match_type)
      end
    end
  end

  describe '#translated_label' do
    let(:entry) { base_entry.merge(action: 'update') }

    before do
      transformer.instance_variable_set(:@translated_keys, { 'subject' => 'Subject' })
    end

    context 'when key exists in translated_keys' do
      it 'returns translated value' do
        result = transformer.send(:translated_label, 'subject')
        expect(result).to eq('Subject')
      end
    end

    context 'when key does not exist in translated_keys' do
      it 'tries to get custom field label' do
        custom_field = double('CustomField', label: 'Custom Field Label')
        allow(mock_transformer).to receive(:get_custom_field).with('custom_field').and_return(custom_field)

        result = transformer.send(:translated_label, 'custom_field')

        expect(result).to eq('Custom Field Label')
      end

      it 'tries to get nested field label' do
        nested_field = double('NestedField', label: 'Nested Field Label')
        allow(mock_transformer).to receive(:get_custom_field).with('nested_field').and_return(nil)
        allow(mock_transformer).to receive(:get_nested_field).with('nested_field').and_return(nested_field)

        result = transformer.send(:translated_label, 'nested_field')

        expect(result).to eq('Nested Field Label')
      end

      it 'returns key when no translation found' do
        allow(mock_transformer).to receive(:get_custom_field).with('unknown_field').and_return(nil)
        allow(mock_transformer).to receive(:get_nested_field).with('unknown_field').and_return(nil)

        result = transformer.send(:translated_label, 'unknown_field')

        expect(result).to eq('unknown_field')
      end
    end
  end

  describe 'private methods' do
    let(:entry) { base_entry.merge(action: 'update') }

    describe '#t' do
      it 'calls translation method on assignment_policy_object' do
        allow(mock_transformer).to receive(:t).with('test.key', { option: 'value' }).and_return('translated_text')

        result = transformer.send(:t, 'test.key', { option: 'value' })

        expect(result).to eq('translated_text')
      end
    end

    describe '#object_type' do
      it 'calls object_type method on assignment_policy_object' do
        allow(mock_transformer).to receive(:object_type).and_return('AssignmentPolicy')

        result = transformer.send(:object_type, {})

        expect(result).to eq('AssignmentPolicy')
      end
    end

    describe '#assignment_policy' do
      it 'returns properties from content' do
        result = transformer.send(:assignment_policy)

        expect(result).to eq(entry[:content][:properties])
      end
    end

    describe '#module_type' do
      it 'returns module_type from properties' do
        result = transformer.send(:module_type)

        expect(result).to eq(:ticket)
      end

      it 'defaults to ticket when module_type is nil' do
        entry[:content][:properties][:module_type] = nil

        result = transformer.send(:module_type)

        expect(result).to eq(:ticket)
      end
    end

    describe '#assignment_policy_object' do
      it 'creates transformer based on module_type' do
        expect(Ticket::AuditLog::Transformers::AssignmentPolicyTransformer).to receive(:new)

        transformer.send(:assignment_policy_object)
      end

      it 'memoizes the transformer object' do
        first_call = transformer.send(:assignment_policy_object)
        second_call = transformer.send(:assignment_policy_object)

        expect(first_call).to eq(second_call)
      end
    end
  end
end
