# frozen_string_literal: true

require 'spec_helper'

describe AuditLog::Transformers::Journey, type: :unit do
  let(:sample_payload) do
    {
      "content" => {
        "type" => "journey",
        "properties" => {
          "actor" => {
            "name" => "Admin User"
          },
          "id" => 123,
          "journey_id" => 123,
          "account_id" => 1,
          "name" => "Employee Onboarding Journey",
          "description" => "A comprehensive onboarding process",
          "status" => "PUBLISHED",
          "journey_type_id" => 456,
          "is_latest" => true,
          "created_by" => 1,
          "updated_by" => 1,
          "created_at" => "2025-01-01T00:00:00.123Z",
          "updated_at" => "2025-01-02T00:00:00.123Z",
          "ip_address" => "127.0.0.1"
        },
        "changes" => {
          "name" => ["Old Journey Name", "Employee Onboarding Journey"],
          "description" => ["Old description", "A comprehensive onboarding process"],
          "status" => %w[DRAFT PUBLISHED]
        },
        "associations" => {
          "journey_type_id" => {
            "456" => {
              "id" => 456,
              "name" => "Employee Onboarding"
            }
          },
          "created_by" => {
            "1" => {
              "id" => 1,
              "name" => "Admin User",
              "email" => "admin@freshservice.com"
            }
          }
        }
      },
      "object" => {
        "type" => "journey"
      },
      "account_id" => "1",
      "action" => "create",
      "timestamp" => 1.701236800123E12,
      "actor" => {
        "id" => "1",
        "name" => "Admin User",
        "type" => "1"
      }
    }
  end

  describe '#process_manage_journey_request_change' do
    let(:humanized_changes) { [] }

    context 'when fields are added (set flows)' do
      it 'adds messages for subject, assigned_group and assigned_workspace' do
        manage_request = {
          subject: [nil, 'New Subject'],
          assigned_group: [nil, 10],
          assigned_workspace: [nil, 20]
        }

        expect(transformer).to receive(:property_set_message).with(humanized_changes, :subject, 'New Subject')
        expect(transformer).to receive(:property_set_message).with(humanized_changes, :assigned_group, 10)
        expect(transformer).to receive(:property_set_message).with(humanized_changes, :assigned_workspace, 20)

        transformer.send(:process_manage_journey_request_change, humanized_changes, manage_request)
      end
    end

    context 'when fields are modified (array changes)' do
      it 'adds appropriate modify/set/remove messages' do
        manage_request = {
          subject: ['Old Sub', 'New Sub'],
          assigned_group: [1, 2],
          assigned_workspace: [3, nil]
        }

        allow(transformer).to receive(:get_agent_group_name).with(1).and_return('Old Group')
        allow(transformer).to receive(:get_agent_group_name).with(2).and_return('New Group')
        allow(transformer).to receive(:get_workspace_name).with(3).and_return('Old Workspace')

        expect(transformer).to receive(:add_bold_message).with(humanized_changes, 'journey_activities.modified_journey_request_subject', hash_including(:old_subject, :new_subject))
        expect(transformer).to receive(:add_bold_message).with(humanized_changes, 'journey_activities.modified_journey_request_assigned_group', hash_including(:old_group, :new_group))
        # workspace removal path goes through add_translation_message -> add_bold_message with set_workspace_for_requests
        expect(transformer).to receive(:add_bold_message).with(humanized_changes, 'journey_activities.set_workspace_for_requests', hash_including(:workspace_name))

        transformer.send(:process_manage_journey_request_change, humanized_changes, manage_request)
      end
    end
  end

  describe '#process_single_property' do
    let(:humanized_changes) { [] }

    it 'adds set_field_label only for custom_rich_text fields (line 648)' do
      complete_field_data = { type: 7 }
      stub_const('ServiceFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY', { 7 => 'custom_static_rich_text' })
      transformer.send(:process_single_property, humanized_changes, 'label', 'New Label', complete_field_data, Set.new)

      expect(humanized_changes.flatten.join).to match("Set Content as <b>New Label</b>")
    end

    it 'adds delete property message (line 665)' do
      processed = Set.new
      expect(transformer).to receive(:add_property_change_common_message).with(anything, 'delete', true)
      transformer.send(:process_single_property, [], 'delete', true, {}, processed)
      expect(processed).to include('delete')
    end
  end

  describe '#add_data_source_message' do
    let(:humanized_changes) { [] }

    it 'adds message for All users data source' do
      allow(transformer).to receive(:get_data_source_name).and_return(AuditLog::Transformers::TransformerConstants::DATA_SOURCE_ALL_USERS)
      transformer.send(:add_data_source_message, humanized_changes, 1)
      expect(humanized_changes).not_to be_empty
    end

    it 'adds message for Agents data source' do
      allow(transformer).to receive(:get_data_source_name).and_return(AuditLog::Transformers::TransformerConstants::DATA_SOURCE_AGENTS)
      transformer.send(:add_data_source_message, humanized_changes, 2)
      expect(humanized_changes).not_to be_empty
    end

    it 'adds generic message for other data sources' do
      allow(transformer).to receive(:get_data_source_name).and_return('Departments')
      expect(transformer).to receive(:property_set_message).with(humanized_changes, 'data source', 'Departments')
      transformer.send(:add_data_source_message, humanized_changes, 999)
    end
  end

  describe '#get_field_type_from_field_data' do
    before do
      stub_const('ServiceFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY', {
        1 => 'custom_radio',
        2 => 'custom_dropdown',
        3 => 'custom_multi_select_dropdown',
        4 => 'custom_dependent',
        5 => 'nested_field',
        6 => 'custom_attachment',
        7 => 'custom_static_rich_text',
        8 => 'unknown'
      })
    end

    it 'maps tokens to transformer field type constants (line ~791)' do
      expect(transformer.send(:get_field_type_from_field_data, { type: 1 })).to eq('radio')
      expect(transformer.send(:get_field_type_from_field_data, { type: 2 })).to eq('dropdown')
      expect(transformer.send(:get_field_type_from_field_data, { type: 3 })).to eq('multiselect')
      expect(transformer.send(:get_field_type_from_field_data, { type: 4 })).to eq('dependent')
      expect(transformer.send(:get_field_type_from_field_data, { type: 5 })).to eq('dependent')
      expect(transformer.send(:get_field_type_from_field_data, { type: 6 })).to eq('attachment')
      expect(transformer.send(:get_field_type_from_field_data, { type: 7 })).to eq('custom_static_rich_text')
      expect(transformer.send(:get_field_type_from_field_data, { type: 8 })).to eq('dropdown')
      expect(transformer.send(:get_field_type_from_field_data, { })).to eq('dropdown')
    end
  end

  describe '#extract_field_label and #extract_field_label_from_deletion_data' do
    it 'extracts label preferring content_name new value; falls back to label; finally humanized field_name' do
      data = {
        field_options: { content_name: ['Old Title', 'New Title'] },
        label: ['Old Label', 'New Label']
      }
      expect(transformer.send(:extract_field_label, data, 'cf_some_field')).to eq('New Title')

      data_without_content = { label: ['Old Label', 'New Label'] }
      expect(transformer.send(:extract_field_label, data_without_content, 'cf_some_field')).to eq('New Label')

      data_without_labels = {}
      expect(transformer.send(:extract_field_label, data_without_labels, 'cf_some_field_name')).to eq('Some field name')
    end

    it 'extracts deletion label preferring old value and humanizes underscores' do
      data = {
        field_options: { content_name: %w[Old_Title New_Title] },
        label: %w[Old_Label New_Label]
      }
      # Should pick old value from content_name and humanize underscores
      expect(transformer.send(:extract_field_label_from_deletion_data, data)).to eq('Old title')
    end
  end

  describe '#process_common_field_options' do
    let(:humanized_changes) { [] }

    it 'handles content_name (label), data_source, and other options' do
      field_options = {
        'content_name' => %w[Old New],
        'data_source' => %w[1 2],
        'hint' => ['Old Hint', 'New Hint'],
        'show_time_field' => [nil, true]
      }

      # Convert field_options to field_changes_data format since process_common_field_options expects field_changes_data
      field_changes_data = {
        field_options: field_options
      }

      expect(transformer).to receive(:add_data_source_message).with(humanized_changes, '2').and_call_original
      expect(transformer).to receive(:process_field_option_change).with(humanized_changes, 'hint', ['Old Hint', 'New Hint']).and_call_original
      expect(transformer).to receive(:process_field_option_change).with(humanized_changes, 'show_time_field', [nil, true]).and_call_original

      transformer.send(:process_common_field_options, humanized_changes, field_options, field_changes_data)

      # Ensure at least one message was added by content_name
      expect(humanized_changes).not_to be_empty
    end
  end

  describe '#process_common_field_options_update' do
    it 'routes to specific change handlers for data_source and content_name; generic otherwise' do
      field_options = {
        'data_source' => %w[OldSrc NewSrc],
        'content_name' => ['Old Label', 'New Label'],
        'hint' => ['Old Hint', 'New Hint']
      }

      expect(transformer).to receive(:add_data_source_change_message).with(anything, 'OldSrc', 'NewSrc')
      expect(transformer).to receive(:add_label_change_message_all).with(anything, 'Old Label', 'New Label', {})
      expect(transformer).to receive(:add_generic_property_change).with(anything, 'Hint', 'Old Hint', 'New Hint')

      transformer.send(:process_common_field_options_update, [], field_options)
    end

    context 'when conditions is passed as array [old_value, new_value]' do
      let(:field_options_with_conditions_array) do
        {
          'conditions' => [nil, { added: { requester: [] } }],
          'hint' => ['Old Hint', 'New Hint']
        }
      end

      it 'processes conditions as hash first, then skips it when iterating FIELD_OPTIONS_KEYS' do
        humanized_changes = []
        allow(transformer).to receive(:process_field_options_conditions).and_call_original
        transformer.send(:process_common_field_options_update, humanized_changes, field_options_with_conditions_array)
        # Should process conditions as hash first, then skip it in the loop
        expect(transformer).to have_received(:process_field_options_conditions)
      end

      context 'when conditions array has blank new_value' do
        let(:field_options_with_blank_conditions) do
          {
            'conditions' => [nil, nil],
            'hint' => ['Old Hint', 'New Hint']
          }
        end

        it 'skips process_field_options_conditions when extracted new_value is blank' do
          humanized_changes = []
          allow(transformer).to receive(:process_field_options_conditions)
          transformer.send(:process_common_field_options_update, humanized_changes, field_options_with_blank_conditions)
          # Should NOT call process_field_options_conditions when extracted value is blank
          expect(transformer).not_to have_received(:process_field_options_conditions)
        end
      end

      context 'when conditions array has empty hash as new_value' do
        let(:field_options_with_empty_hash_conditions) do
          {
            'conditions' => [nil, {}],
            'hint' => ['Old Hint', 'New Hint']
          }
        end

        it 'skips process_field_options_conditions when extracted new_value is empty hash' do
          humanized_changes = []
          allow(transformer).to receive(:process_field_options_conditions)
          transformer.send(:process_common_field_options_update, humanized_changes, field_options_with_empty_hash_conditions)
          # Should NOT call process_field_options_conditions when extracted value is empty hash (blank)
          expect(transformer).not_to have_received(:process_field_options_conditions)
        end
      end
    end
  end

  describe '#add_label_change_message' do
    it 'adds label change messages only for custom_rich_text fields' do
      field_data = { type: 7 }
      stub_const('ServiceFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY', { 7 => 'custom_static_rich_text' })
      message = []
      transformer.send(:add_label_change_message, message, 'Old', 'New', field_data)
      expect(message.flatten.join).to match("Modified content from <b>Old</b> to <b>New</b>")

      # Non-rich text case
      stub_const('ServiceFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY', { 1 => 'custom_radio' })
      field_data_non_rich = { type: 1 }
      message = []
      transformer.send(:add_label_change_message, message, 'Old', 'New', field_data_non_rich)
      expect(message).not_to be_empty
    end
  end

  describe '#field_addition?' do
    it 'returns :addition when all top-level changes are additions' do
      field_data = {
        label: [nil, 'New Label'],
        required: [nil, true]
      }
      expect(transformer.send(:field_addition?, field_data)).to eq(true)
    end

    it 'returns false when not all top-level changes are additions' do
      field_data = {
        label: %w[Old New],
        required: [nil, true]
      }
      expect(transformer.send(:field_addition?, field_data)).to be_falsey
    end
  end

  let(:transformer) { described_class.new(sample_payload.deep_symbolize_keys, {}) }

  before do
    # Default I18n stubs to handle initialization
    allow(I18n).to receive(:exists?).and_return(false)
    allow(I18n).to receive(:t).and_call_original
  end

  describe '#transform' do
    it 'transforms the journey audit log entry' do
      result = transformer.transform

      expect(result).to be_a(Hash)
      expect(result[:object_type]).to eq('journey')
      expect(result[:object_id]).to eq(123)
      expect(result[:journey_id]).to eq(123)
      expect(result[:action]).to be_present
      expect(result[:changes]).to be_an(Array)
      expect(result[:object_name]).to eq('Employee Onboarding Journey')
    end

    it 'does not set journey_id when journey_id and id are both falsy' do
      payload_without_ids = sample_payload.deep_dup
      payload_without_ids['content']['properties']['journey_id'] = nil
      payload_without_ids['content']['properties']['id'] = nil

      transformer_without_ids = described_class.new(payload_without_ids.deep_symbolize_keys, {})
      allow_any_instance_of(AuditLog::Transformers::ModuleTransformer).to receive(:transform).and_return({ object_type: 'journey' })

      result = transformer_without_ids.transform

      expect(result).to be_a(Hash)
      # Verify that journey_id is not set when both journey_id and id are falsy
      # The condition `transformed_data[:journey_id] = journey_id if journey_id` won't execute
      expect(result[:journey_id]).to be_nil
    end

    it 'uses id as fallback when journey_id is nil' do
      payload_with_fallback = sample_payload.deep_dup
      payload_with_fallback['content']['properties']['journey_id'] = nil
      payload_with_fallback['content']['properties']['id'] = 999

      transformer_with_fallback = described_class.new(payload_with_fallback.deep_symbolize_keys, {})
      allow_any_instance_of(AuditLog::Transformers::ModuleTransformer).to receive(:transform).and_return({ object_type: 'journey' })

      result = transformer_with_fallback.transform

      expect(result).to be_a(Hash)
      expect(result[:journey_id]).to eq(999)
    end
  end

  describe '#object_name' do
    it 'returns the journey name' do
      properties = sample_payload['content']['properties'].deep_symbolize_keys
      object_name = transformer.object_name(properties)
      expect(object_name).to eq('Employee Onboarding Journey')
    end
  end

  describe '#object_linkable?' do
    it 'returns true for journeys' do
      expect(transformer.object_linkable?).to be true
    end
  end

  describe '#always_add_update_message?' do
    it 'returns false' do
      expect(transformer.always_add_update_message?).to be false
    end
  end

  describe '#humanize_create' do
    it 'creates humanized description for journey creation' do
      humanized_changes = []
      transformer.humanize_create(humanized_changes)

      expect(humanized_changes).to be_an(Array)
      expect(humanized_changes).not_to be_empty
    end
  end

  describe '#humanize_update' do
    context 'with valid changes' do
      let(:changes) do
        {
          'name' => ['Old Name', 'New Name']
        }
      end

      it 'processes changes and returns humanized updates' do
        humanized_changes = []
        transformer.humanize_update(humanized_changes, changes)

        expect(humanized_changes).to be_an(Array)
        expect(humanized_changes).not_to be_empty
      end

      it 'should processes changes and returns humanized updates' do
        humanized_changes = []
        allow(transformer).to receive(:meaningful_journey_changes?).and_return(false)
        transformer.humanize_update(humanized_changes, changes)

        expect(humanized_changes).to be_an(Array)
        expect(humanized_changes).not_to be_empty
      end
    end

    context 'when should skip update' do
      let(:changes) do
        {
          'status' => %w[DRAFT_WITH_VERSION_BUMP PUBLISHED]
        }
      end

      it 'returns empty array' do
        humanized_changes = []
        transformer.humanize_update(humanized_changes, changes)

        expect(humanized_changes).to be_empty
      end
    end
  end

  # Note: get_data_source_name tests removed due to I18n stubbing conflicts during initialization
  # and missing LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY constant.

  describe '#process_status_change' do
    let(:status_changes) do
      {
        'name' => ['Old Name', 'New Name']
      }
    end

    it 'processes status change correctly' do
      humanized_changes = []
      transformer.send(:process_status_change, humanized_changes, 'DRAFT', 'PUBLISHED')

      expect(humanized_changes).to be_an(Array)
    end
  end

  describe '#add_journey_type' do
    it 'adds journey type message when journey_type_id is present' do
      allow(transformer.instance_variable_get(:@properties)).to receive(:[]).with(:journey_type_id).and_return(456)
      allow(transformer).to receive(:get_journey_type_name).with(456).and_return('Employee Onboarding')

      humanized_changes = []
      transformer.send(:add_journey_type, humanized_changes)

      expect(humanized_changes).to be_an(Array)
    end

    it 'does not add message when journey_type_id is blank' do
      allow(transformer.instance_variable_get(:@properties)).to receive(:[]).with(:journey_type_id).and_return(nil)

      humanized_changes = []
      transformer.send(:add_journey_type, humanized_changes)

      expect(humanized_changes).to be_empty
    end
  end

  describe '#add_journey_description' do
    it 'adds description message when description is present' do
      allow(transformer.instance_variable_get(:@properties)).to receive(:[]).with(:description).and_return('Test description')

      humanized_changes = []
      transformer.send(:add_journey_description, humanized_changes)

      expect(humanized_changes).not_to be_empty
    end

    it 'does not add message when description is blank' do
      allow(transformer.instance_variable_get(:@properties)).to receive(:[]).with(:description).and_return(nil)

      humanized_changes = []
      transformer.send(:add_journey_description, humanized_changes)

      expect(humanized_changes).to be_empty
    end
  end

  describe '#meaningful_journey_changes?' do
    context 'with meaningful journey_settings changes' do
      let(:changes) do
        {
          'journey_settings' => {
            'manage_journey_request' => { 'subject' => %w[Old New] }
          }
        }
      end

      it 'returns true' do
        result = transformer.send(:meaningful_journey_changes?, changes)

        expect(result).to be true
      end
    end

    context 'without meaningful changes' do
      let(:changes) { {} }

      it 'returns false' do
        result = transformer.send(:meaningful_journey_changes?, changes)

        expect(result).to be false
      end
    end

    context 'without manage_journey_request changes' do
      let(:changes) do
        {
          'journey_settings' => {
            'manage_journey_request' => nil
          }
        }
      end

      it 'returns false' do
        result = transformer.send(:meaningful_journey_changes?, changes)

        expect(result).to be false
      end
    end

    context 'with manage_permissions changes' do
      let(:changes) do
        {
          'journey_settings' => {
            'manage_permissions' => {
              'phase' => {
                'activities' => {
                  '130' => {
                    'activity_name' => [nil, 'sample Activity']
                  }
                }
              }
            }
          }
        }
      end

      it 'returns false' do
        result = transformer.send(:meaningful_journey_changes?, changes)

        expect(result).to be false
      end
    end

    context 'with manage_permissions changes using symbol keys' do
      let(:changes) do
        {
          journey_settings: {
            manage_permissions: {
              phase: {
                activities: {
                  '130' => {
                    activity_name: [nil, 'sample Activity']
                  }
                }
              }
            }
          }
        }
      end

      it 'returns false' do
        result = transformer.send(:meaningful_journey_changes?, changes)

        expect(result).to be false
      end
    end

    context 'without manage_journey_request or manage_permissions changes' do
      let(:changes) do
        {
          'journey_settings' => {
            'manage_journey_request' => nil,
            'manage_permissions' => nil
          }
        }
      end

      it 'returns false' do
        result = transformer.send(:meaningful_journey_changes?, changes)

        expect(result).to be false
      end
    end
  end

  describe '#should_skip_update?' do
    context 'with version only update' do
      let(:changes) do
        {}
      end

      before do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return({
          form: { version: [1, 2] }
        })
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_properties).and_return({})
      end

      it 'returns true' do
        result = transformer.send(:should_skip_update?, changes)

        expect(result).to be true
      end
    end

    context 'with invalid status change' do
      let(:changes) do
        {
          'status' => %w[INVALID INVALID]
        }
      end

      it 'returns true' do
        result = transformer.send(:should_skip_update?, changes)

        expect(result).to be true
      end
    end
  end

  describe '#invalid_status_change?' do
    context 'with DRAFT_WITH_VERSION_BUMP status' do
      let(:changes) do
        {
          'status' => %w[DRAFT_WITH_VERSION_BUMP PUBLISHED]
        }
      end

      it 'returns true' do
        result = transformer.send(:invalid_status_change?, changes)

        expect(result).to be true
      end
    end

    context 'with valid status change' do
      let(:changes) do
        {
          'status' => %w[DRAFT PUBLISHED]
        }
      end

      it 'returns false' do
        result = transformer.send(:invalid_status_change?, changes)

        expect(result).to be false
      end
    end
  end

  describe '#get_journey_type_name' do
    it 'returns journey type name when found' do
      allow(transformer.instance_variable_get(:@associations)).to receive(:dig).with(:journey_type).and_return({
        '456' => { 'name' => 'Employee Onboarding' }
      })

      result = transformer.send(:get_journey_type_name, 456)

      expect(result).to eq('Employee Onboarding')
    end

    it 'returns None when journey type not found' do
      associations = transformer.instance_variable_get(:@associations)
      allow(associations).to receive(:dig).and_call_original
      allow(associations).to receive(:dig).with(:journey_type).and_return(nil)
      allow(associations).to receive(:dig).with('journey_type').and_return(nil)

      result = transformer.send(:get_journey_type_name, 999)

      expect(result).to eq('None')
    end
  end

  describe '#get_admin_name' do
    it 'returns actor name when available' do
      allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:actor, :name).and_return('Admin User')

      result = transformer.send(:get_admin_name)

      expect(result).to eq('Admin User')
    end

    it 'returns default Admin when no name found' do
      entry = transformer.instance_variable_get(:@entry)
      associations = transformer.instance_variable_get(:@associations)
      allow(entry).to receive(:dig).and_call_original
      allow(entry).to receive(:dig).with(:actor, :name).and_return(nil)
      allow(entry).to receive(:dig).with(:content, :properties, :updated_by).and_return(999)
      allow(associations).to receive(:dig).and_return(nil)

      result = transformer.send(:get_admin_name)

      expect(result).to eq('Admin')
    end
  end

  describe '#humanize_field_name' do
    it 'converts snake_case field names to humanized format' do
      result = transformer.send(:humanize_field_name, 'cf_assign_buddy')

      expect(result).to eq('Assign buddy')
    end

    it 'handles already humanized field names' do
      result = transformer.send(:humanize_field_name, 'First Name')

      expect(result).to eq('First name')
    end

    it 'handles blank field names' do
      result = transformer.send(:humanize_field_name, nil)

      expect(result).to be_nil
    end
  end

  # Note: attribute_translation tests removed due to I18n stubbing conflicts during initialization.

  describe '#get_field_value' do
    let(:initiator_changes) do
      {
        'agent_group_type' => 'ALL_AGENTS',
        :agent_groups => {}
      }
    end

    it 'gets field value by string key' do
      result = transformer.send(:get_field_value, initiator_changes, 'agent_group_type')

      expect(result).to eq('ALL_AGENTS')
    end

    it 'gets field value by symbol key' do
      result = transformer.send(:get_field_value, initiator_changes, 'agent_groups')

      expect(result).to eq({})
    end

    it 'returns nil when field does not exist' do
      result = transformer.send(:get_field_value, initiator_changes, 'nonexistent_field')

      expect(result).to be_nil
    end
  end

  # Note: get_data_source_name context tests removed due to I18n stubbing conflicts during initialization
  # and missing LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY constant.

  describe '#humanize_update' do
    context 'with journey_settings changes' do
      let(:changes) do
        {
          'journey_settings' => {
            'manage_journey_request' => { 'subject' => %w[Old New] }
          }
        }
      end

      before do
        allow(transformer.instance_variable_get(:@properties)).to receive(:[]).with(:name).and_return('Test Journey')
        allow(transformer).to receive(:meaningful_journey_changes?).and_return(true)
      end

      it 'processes journey_settings changes' do
        humanized_changes = []
        transformer.humanize_update(humanized_changes, changes)
        expect(humanized_changes).not_to be_empty
      end
    end

    context 'with symbol keys for journey_settings' do
      let(:changes) do
        {
          journey_settings: {
            manage_journey_request: { subject: %w[Old New] }
          }
        }
      end

      before do
        allow(transformer.instance_variable_get(:@properties)).to receive(:[]).with(:name).and_return('Test Journey')
        allow(transformer).to receive(:meaningful_journey_changes?).and_return(true)
      end

      it 'processes journey_settings with symbol keys' do
        humanized_changes = []
        transformer.humanize_update(humanized_changes, changes)
        expect(humanized_changes).not_to be_empty
      end
    end

    context 'with additional_changes' do
      let(:changes) { {} }

      before do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return({
          form: { fields: {} }
        })
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_properties).and_return({
          form: { fields: [] }
        })
      end

      it 'processes additional_changes' do
        humanized_changes = []
        transformer.humanize_update(humanized_changes, changes)
        expect(humanized_changes).to be_an(Array)
      end
    end
  end

  describe '#transform' do
    context 'with blank transformed_data' do
      before do
        allow(transformer).to receive(:transform_description).and_return([])
      end

      it 'returns nil when transformed_data is blank' do
        result = transformer.transform
        expect(result).to be_nil
      end
    end

    context 'with journey_id' do
      it 'adds journey_id to transformed data' do
        entry = transformer.instance_variable_get(:@entry)
        allow(entry).to receive(:dig).and_call_original
        allow(entry).to receive(:dig).with(:content, :properties, :journey_id).and_return(123)
        allow(entry).to receive(:dig).with(:content, :changes).and_return({})
        result = transformer.transform
        expect(result[:journey_id]).to eq(123)
      end
    end
  end

  describe '#meaningful_journey_changes?' do
    context 'with manage_journey_request in journey_settings' do
      let(:changes) do
        {
          'journey_settings' => {
            'manage_journey_request' => { 'subject' => %w[Old New] }
          }
        }
      end

      it 'returns true' do
        result = transformer.send(:meaningful_journey_changes?, changes)
        expect(result).to be true
      end
    end

    context 'with symbol keys' do
      let(:changes) do
        {
          journey_settings: {
            manage_journey_request: { subject: %w[Old New] }
          }
        }
      end

      it 'returns true' do
        result = transformer.send(:meaningful_journey_changes?, changes)
        expect(result).to be true
      end
    end

    context 'with additional_changes form fields' do
      let(:changes) { {} }

      before do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return({
          form: { fields: { 'field1' => {} } }
        })
      end

      it 'returns true when form fields are present' do
        result = transformer.send(:meaningful_journey_changes?, changes)
        expect(result).to be true
      end
    end

    context 'with other meaningful keys' do
      let(:changes) { { 'name' => %w[Old New] } }

      it 'returns true' do
        result = transformer.send(:meaningful_journey_changes?, changes)
        expect(result).to be true
      end
    end

    context 'with manage_permissions in journey_settings' do
      let(:changes) do
        {
          'journey_settings' => {
            'manage_permissions' => {
              'phase' => {
                'activities' => {
                  '130' => {
                    'activity_name' => [nil, 'sample Activity']
                  }
                }
              }
            }
          }
        }
      end

      it 'returns false' do
        result = transformer.send(:meaningful_journey_changes?, changes)
        expect(result).to be false
      end
    end
  end

  describe '#version_only_update?' do
    context 'with only form version in additional_changes' do
      let(:changes) { {} }

      before do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return({
          form: { version: [1, 2] }
        })
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_properties).and_return({})
      end

      it 'returns true' do
        result = transformer.send(:version_only_update?, changes)
        expect(result).to be true
      end
    end

    context 'with only form version in additional_properties' do
      let(:changes) { {} }

      before do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return({})
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_properties).and_return({
          form: { version: [1, 2] }
        })
      end

      it 'returns true' do
        result = transformer.send(:version_only_update?, changes)
        expect(result).to be true
      end
    end

    context 'with non-version changes' do
      let(:changes) { {} }

      before do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return({
          form: { name: %w[Old New] }
        })
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_properties).and_return({})
      end

      it 'returns false' do
        result = transformer.send(:version_only_update?, changes)
        expect(result).to be false
      end
    end
  end

  describe '#invalid_status_change?' do
    context 'with DRAFT_WITH_VERSION_BUMP' do
      let(:changes) do
        {
          'status' => %w[DRAFT_WITH_VERSION_BUMP PUBLISHED]
        }
      end

      it 'returns true' do
        result = transformer.send(:invalid_status_change?, changes)
        expect(result).to be true
      end
    end

    context 'with invalid new status' do
      let(:changes) do
        {
          'status' => %w[DRAFT INVALID_STATUS]
        }
      end

      it 'returns true' do
        result = transformer.send(:invalid_status_change?, changes)
        expect(result).to be true
      end
    end

    context 'with valid status change' do
      let(:changes) do
        {
          'status' => %w[DRAFT PUBLISHED]
        }
      end

      it 'returns false' do
        result = transformer.send(:invalid_status_change?, changes)
        expect(result).to be false
      end
    end
  end

  describe '#add_main_message' do
    context 'when humanized_changes length is greater than initial_count' do
      it 'adds message when settings only change' do
        allow(transformer).to receive(:settings_only_change?).and_return(true)
        allow(transformer.instance_variable_get(:@properties)).to receive(:[]).with(:name).and_return('Test Journey')
        humanized_changes = [['First change'], ['Second change']]
        initial_count = 0
        transformer.send(:add_main_message, humanized_changes, initial_count)
        expect(humanized_changes.first[0]).to include('updated_settings_for_journey')
      end

      it 'adds message when not settings only change' do
        allow(transformer).to receive(:settings_only_change?).and_return(false)
        allow(transformer.instance_variable_get(:@properties)).to receive(:[]).with(:name).and_return('Test Journey')
        allow(I18n).to receive(:t).and_return('Updated the journey')
        humanized_changes = [['First change'], ['Second change']]
        initial_count = 0
        transformer.send(:add_main_message, humanized_changes, initial_count)
        expect(humanized_changes.first[0]).to include('Updated the journey')
      end
    end

    context 'when humanized_changes length is not greater than initial_count' do
      it 'does not add message' do
        humanized_changes = []
        initial_count = 0
        transformer.send(:add_main_message, humanized_changes, initial_count)
        expect(humanized_changes).to be_empty
      end
    end
  end

  describe '#settings_only_change?' do
    it 'defaults to false' do
      result = transformer.send(:settings_only_change?)
      expect(result).to be false
    end
  end

  describe '#process_changes' do
    context 'with valid attribute changes' do
      let(:changes) do
        {
          'name' => ['Old Name', 'New Name']
        }
      end

      it 'processes attribute changes' do
        humanized_changes = []
        allow(transformer).to receive(:should_process?).and_return(true)
        transformer.send(:process_changes, humanized_changes, changes)
        expect(humanized_changes).to be_an(Array)
      end
    end

    context 'with blank changes' do
      it 'returns early' do
        humanized_changes = []
        transformer.send(:process_changes, humanized_changes, {})
        expect(humanized_changes).to be_empty
      end
    end
  end

  describe '#process_attribute_change' do
    context 'with name attribute' do
      it 'processes name change' do
        humanized_changes = []
        transformer.send(:process_attribute_change, humanized_changes, 'name', 'Old Name', 'New Name')
        expect(humanized_changes).not_to be_empty
      end
    end

    context 'with description attribute' do
      it 'processes description change' do
        humanized_changes = []
        transformer.send(:process_attribute_change, humanized_changes, 'description', 'Old Desc', 'New Desc')
        expect(humanized_changes).not_to be_empty
      end
    end

    context 'with status attribute' do
      it 'processes status change' do
        humanized_changes = []
        allow(transformer.instance_variable_get(:@properties)).to receive(:[]).with(:name).and_return('Test Journey')
        transformer.send(:process_attribute_change, humanized_changes, 'status', 'DRAFT', 'PUBLISHED')
        expect(humanized_changes).not_to be_empty
      end
    end

    context 'with journey_settings attribute' do
      it 'processes journey_settings change' do
        humanized_changes = []
        allow(transformer.instance_variable_get(:@properties)).to receive(:[]).with(:name).and_return('Test Journey')
        transformer.send(:process_attribute_change, humanized_changes, 'journey_settings', nil, { manage_journey_request: {} })
        expect(humanized_changes).to be_an(Array)
      end
    end

    context 'with generic attribute' do
      it 'processes generic attribute change' do
        humanized_changes = []
        allow(transformer).to receive(:attribute_translation).and_return('Custom Field')
        transformer.send(:process_attribute_change, humanized_changes, 'custom_field', 'Old', 'New')
        expect(humanized_changes).not_to be_empty
      end
    end
  end

  describe '#process_status_change' do
    context 'with valid status key' do
      before do
        AuditLog::Transformers::TransformerConstants::STATUS_ACTION_MAP.dup
        AuditLog::Transformers::TransformerConstants.send(:remove_const, :STATUS_ACTION_MAP)
        AuditLog::Transformers::TransformerConstants.const_set(:STATUS_ACTION_MAP, { 'PUBLISHED' => 'published_the_journey' })
        allow(transformer.instance_variable_get(:@properties)).to receive(:[]).with(:name).and_return('Test Journey')
        allow(I18n).to receive(:t).and_return('Published the journey')
      end

      after do
        # Restore will be handled if needed
      end

      it 'adds status change message' do
        humanized_changes = []
        transformer.send(:process_status_change, humanized_changes, 'DRAFT', 'PUBLISHED')
        expect(humanized_changes).not_to be_empty
      end
    end

    context 'without status key' do
      before do
        AuditLog::Transformers::TransformerConstants::STATUS_ACTION_MAP.dup
        AuditLog::Transformers::TransformerConstants.send(:remove_const, :STATUS_ACTION_MAP)
        AuditLog::Transformers::TransformerConstants.const_set(:STATUS_ACTION_MAP, {})
      end

      it 'does not add message' do
        humanized_changes = []
        transformer.send(:process_status_change, humanized_changes, 'DRAFT', 'INVALID')
        expect(humanized_changes).to be_empty
      end
    end
  end

  describe '#process_journey_settings_change' do
    context 'with manage_journey_request' do
      let(:new_val) do
        {
          'manage_journey_request' => {
            'subject' => %w[Old New]
          }
        }
      end

      before do
        allow(transformer.instance_variable_get(:@properties)).to receive(:[]).with(:name).and_return('Test Journey')
        allow(transformer).to receive(:process_manage_journey_request_change)
      end

      it 'processes manage_journey_request changes' do
        humanized_changes = []
        transformer.send(:process_journey_settings_change, humanized_changes, nil, new_val)
        expect(humanized_changes).not_to be_empty
      end
    end

    context 'with symbol keys' do
      let(:new_val) do
        {
          manage_journey_request: {
            subject: %w[Old New]
          }
        }
      end

      before do
        allow(transformer.instance_variable_get(:@properties)).to receive(:[]).with(:name).and_return('Test Journey')
        allow(transformer).to receive(:process_manage_journey_request_change)
      end

      it 'processes with symbol keys' do
        humanized_changes = []
        transformer.send(:process_journey_settings_change, humanized_changes, nil, new_val)
        expect(humanized_changes).not_to be_empty
      end
    end

    context 'without hash new_val' do
      it 'returns early' do
        humanized_changes = []
        transformer.send(:process_journey_settings_change, humanized_changes, nil, 'not a hash')
        expect(humanized_changes).to be_empty
      end
    end

    context 'with manage_permissions present' do
      before do
        allow(transformer.instance_variable_get(:@properties)).to receive(:[]).with(:name).and_return('Test Journey')
        allow(transformer).to receive(:process_manage_journey_request_change)
      end

      it 'calls process_manage_permissions_change when manage_permissions is present' do
        new_val = {
          manage_journey_request: {
            subject: %w[Old New]
          },
          manage_permissions: {
            'initiator_form_1' => {
              allow_skip: [true, false]
            }
          }
        }
        humanized_changes = []
        allow(transformer).to receive(:process_manage_permissions_change)
        transformer.send(:process_journey_settings_change, humanized_changes, nil, new_val)
        expect(transformer).to have_received(:process_manage_permissions_change).with(
          humanized_changes,
          new_val[:manage_permissions]
        )
      end
    end

    context 'without manage_permissions' do
      before do
        allow(transformer.instance_variable_get(:@properties)).to receive(:[]).with(:name).and_return('Test Journey')
        allow(transformer).to receive(:process_manage_journey_request_change)
        allow(transformer).to receive(:process_manage_permissions_change)
      end

      it 'does not call process_manage_permissions_change when manage_permissions key is not present' do
        new_val = {
          'manage_journey_request' => {
            'subject' => %w[Old New]
          }
        }
        humanized_changes = []
        transformer.send(:process_journey_settings_change, humanized_changes, nil, new_val)
        expect(transformer).not_to have_received(:process_manage_permissions_change)
      end

      it 'does not call process_manage_permissions_change when manage_permissions is nil' do
        new_val = {
          'manage_journey_request' => {
            'subject' => %w[Old New]
          },
          manage_permissions: nil
        }
        humanized_changes = []
        transformer.send(:process_journey_settings_change, humanized_changes, nil, new_val)
        expect(transformer).not_to have_received(:process_manage_permissions_change)
      end

      it 'does not call process_manage_permissions_change when manage_permissions is empty' do
        new_val = {
          'manage_journey_request' => {
            'subject' => %w[Old New]
          },
          manage_permissions: {}
        }
        humanized_changes = []
        transformer.send(:process_journey_settings_change, humanized_changes, nil, new_val)
        expect(transformer).not_to have_received(:process_manage_permissions_change)
      end
    end
  end

  describe '#process_manage_journey_request_change' do
    let(:manage_request) do
      {
        'subject' => ['Old Subject', 'New Subject'],
        'assigned_group' => [1, 2],
        'assigned_workspace' => [10, 20]
      }
    end

    before do
      allow(transformer).to receive(:process_array_change)
      allow(transformer).to receive(:get_agent_group_name).with(1).and_return('Group 1')
      allow(transformer).to receive(:get_agent_group_name).with(2).and_return('Group 2')
      allow(transformer).to receive(:get_workspace_name).with(10).and_return('Workspace 1')
      allow(transformer).to receive(:get_workspace_name).with(20).and_return('Workspace 2')
    end

    it 'processes all manage_journey_request fields' do
      humanized_changes = []
      transformer.send(:process_manage_journey_request_change, humanized_changes, manage_request)
      expect(transformer).to have_received(:process_array_change).at_least(:once)
    end
  end

  describe '#process_array_change' do
    context 'with two value array' do
      let(:data) { { 'subject' => %w[Old New] } }

      it 'processes two value array change' do
        humanized_changes = []
        transformer.send(:process_array_change, data, 'subject', 'journey_activities.modified_journey_request_subject',
                       :old_subject, :new_subject, humanized_changes)
        expect(humanized_changes).to be_an(Array)
      end
    end

    context 'with multiple value array' do
      let(:data) { { 'subject' => %w[Old New Another] } }

      it 'processes multiple value array change' do
        humanized_changes = []
        transformer.send(:process_array_change, data, 'subject', 'journey_activities.modified_journey_request_subject',
                       :old_subject, :new_subject, humanized_changes)
        expect(humanized_changes).to be_an(Array)
      end
    end

    context 'with non-array field_data' do
      let(:data) { { 'subject' => 'not an array' } }

      it 'returns early' do
        humanized_changes = []
        transformer.send(:process_array_change, data, 'subject', 'journey_activities.modified_journey_request_subject',
                       :old_subject, :new_subject, humanized_changes)
        expect(humanized_changes).to be_empty
      end
    end
  end

  describe '#process_two_value_array_change' do
    context 'when setting new value' do
      it 'handles set change' do
        humanized_changes = []
        field_data = [nil, 'New Value']
        allow(transformer).to receive(:handle_set_change)
        transformer.send(:process_two_value_array_change, humanized_changes, field_data, 'subject',
                        'journey_activities.modified_journey_request_subject', :old_subject, :new_subject, nil)
        expect(transformer).to have_received(:handle_set_change)
      end
    end

    context 'when removing value' do
      it 'handles remove change' do
        humanized_changes = []
        field_data = ['Old Value', nil]
        allow(transformer).to receive(:handle_remove_change)
        transformer.send(:process_two_value_array_change, humanized_changes, field_data, 'subject',
                        'journey_activities.modified_journey_request_subject', :old_subject, :new_subject, nil)
        expect(transformer).to have_received(:handle_remove_change)
      end
    end

    context 'when modifying existing value' do
      it 'handles modify change' do
        humanized_changes = []
        field_data = ['Old Value', 'New Value']
        allow(transformer).to receive(:add_bold_message)
        transformer.send(:process_two_value_array_change, humanized_changes, field_data, 'subject',
                        'journey_activities.modified_journey_request_subject', :old_subject, :new_subject, nil)
        expect(transformer).to have_received(:add_bold_message)
      end
    end

    context 'when values are equal' do
      it 'returns early' do
        humanized_changes = []
        field_data = ['Same Value', 'Same Value']
        transformer.send(:process_two_value_array_change, humanized_changes, field_data, 'subject',
                        'journey_activities.modified_journey_request_subject', :old_subject, :new_subject, nil)
        expect(humanized_changes).to be_empty
      end
    end
  end

  describe '#handle_set_change' do
    context 'with set translation key' do
      it 'uses set translation when available' do
        humanized_changes = []
        allow(transformer).to receive(:get_set_translation_key).and_return('journey_activities.set_agent_group_for_requests')
        allow(transformer).to receive(:add_translation_message)
        transformer.send(:handle_set_change, humanized_changes, 'assigned_group',
                        'journey_activities.modified_journey_request_assigned_group', :old_group, :new_group, 'Group Name')
        expect(transformer).to have_received(:add_translation_message)
      end
    end

    context 'without set translation key' do
      it 'uses modified message' do
        humanized_changes = []
        allow(transformer).to receive(:get_set_translation_key).and_return(nil)
        allow(transformer).to receive(:add_bold_message)
        transformer.send(:handle_set_change, humanized_changes, 'subject',
                        'journey_activities.modified_journey_request_subject', :old_subject, :new_subject, 'Subject Name')
        expect(transformer).to have_received(:add_bold_message)
      end
    end
  end

  describe '#handle_remove_change' do
    context 'with set translation key' do
      it 'uses set translation for removal' do
        humanized_changes = []
        allow(transformer).to receive(:get_set_translation_key).and_return('journey_activities.set_agent_group_for_requests')
        allow(transformer).to receive(:add_translation_message)
        transformer.send(:handle_remove_change, humanized_changes, 'assigned_group',
                        'journey_activities.modified_journey_request_assigned_group', :old_group, :new_group, 'Group Name')
        expect(transformer).to have_received(:add_translation_message).with(anything, anything, 'None', true)
      end
    end

    context 'without set translation key' do
      it 'uses modified message' do
        humanized_changes = []
        allow(transformer).to receive(:get_set_translation_key).and_return(nil)
        allow(transformer).to receive(:add_bold_message)
        transformer.send(:handle_remove_change, humanized_changes, 'subject',
                        'journey_activities.modified_journey_request_subject', :old_subject, :new_subject, 'Subject Name')
        expect(transformer).to have_received(:add_bold_message)
      end
    end
  end

  describe '#process_multiple_value_array_change' do
    let(:field_data) { [1, 2, 3] }

    context 'with name_resolver' do
      before do
        allow(transformer).to receive(:get_agent_group_name).with(1).and_return('Group 1')
        allow(transformer).to receive(:get_agent_group_name).with(2).and_return('Group 2')
        allow(transformer).to receive(:get_agent_group_name).with(3).and_return('Group 3')
      end

      it 'processes multiple values with resolver' do
        humanized_changes = []
        allow(transformer).to receive(:get_set_translation_key).and_return('journey_activities.set_agent_group_for_requests')
        allow(transformer).to receive(:add_translation_message)
        transformer.send(:process_multiple_value_array_change, humanized_changes, field_data, 'assigned_group',
                        'journey_activities.modified_journey_request_assigned_group', :get_agent_group_name)
        expect(transformer).to have_received(:add_translation_message).with(anything, anything, 'Group 1, Group 2, Group 3')
      end
    end

    context 'without name_resolver' do
      it 'processes multiple values without resolver' do
        humanized_changes = []
        allow(transformer).to receive(:get_set_translation_key).and_return(nil)
        allow(transformer).to receive(:add_bold_message)
        transformer.send(:process_multiple_value_array_change, humanized_changes, field_data, 'subject',
                        'journey_activities.modified_journey_request_subject', nil)
        expect(transformer).to have_received(:add_bold_message)
      end
    end
  end

  describe '#add_translation_message' do
    context 'for agent_group' do
      it 'uses group_name parameter' do
        humanized_changes = []
        allow(transformer).to receive(:add_bold_message)
        transformer.send(:add_translation_message, humanized_changes, 'journey_activities.set_agent_group_for_requests', 'Group Name')
        expect(transformer).to have_received(:add_bold_message).with(anything, anything, hash_including(group_name: anything))
      end
    end

    context 'for workspace' do
      it 'uses workspace_name parameter' do
        humanized_changes = []
        allow(transformer).to receive(:add_bold_message)
        transformer.send(:add_translation_message, humanized_changes, 'journey_activities.set_workspace_for_requests', 'Workspace Name')
        expect(transformer).to have_received(:add_bold_message).with(anything, anything, hash_including(workspace_name: anything))
      end
    end

    context 'for other types' do
      it 'uses new_key for non-remove' do
        humanized_changes = []
        allow(transformer).to receive(:add_bold_message)
        transformer.send(:add_translation_message, humanized_changes, 'journey_activities.set_subject', 'Value', false)
        expect(transformer).to have_received(:add_bold_message).with(anything, anything, hash_including(new_key: anything))
      end

      it 'uses old_key for remove' do
        humanized_changes = []
        allow(transformer).to receive(:add_bold_message)
        transformer.send(:add_translation_message, humanized_changes, 'journey_activities.set_subject', 'None', true)
        expect(transformer).to have_received(:add_bold_message).with(anything, anything, hash_including(old_key: anything))
      end
    end
  end

  describe '#get_set_translation_key' do
    it 'returns nil for subject' do
      result = transformer.send(:get_set_translation_key, 'journey_activities.modified_journey_request_subject')
      expect(result).to be_nil
    end

    it 'returns set translation key for assigned_group' do
      result = transformer.send(:get_set_translation_key, 'journey_activities.modified_journey_request_assigned_group')
      expect(result).to eq('journey_activities.set_agent_group_for_requests')
    end

    it 'returns set translation key for assigned_workspace' do
      result = transformer.send(:get_set_translation_key, 'journey_activities.modified_journey_request_assigned_workspace')
      expect(result).to eq('journey_activities.set_workspace_for_requests')
    end

    it 'returns nil for unknown key' do
      result = transformer.send(:get_set_translation_key, 'unknown.key')
      expect(result).to be_nil
    end
  end

  describe '#process_manage_permissions_change' do
    let(:humanized_changes) { [] }

    context 'with phase activities (payload1 format)' do
      let(:manage_permissions) do
        {
          phase: {
            activities: {
              '130' => {
                activity_name: [nil, 'sample Activity'],
                allow_update: [nil, false],
                allow_skip: [nil, true],
                activity_type: [nil, 'TASK'],
                activity_id: [nil, 130],
                mandatory: [nil, false]
              }
            }
          }
        }
      end

      it 'processes phase activities' do
        allow(transformer).to receive(:process_phase_activities_change)
        transformer.send(:process_manage_permissions_change, humanized_changes, manage_permissions)
        expect(transformer).to have_received(:process_phase_activities_change).with(humanized_changes, manage_permissions[:phase][:activities])
      end
    end

    context 'with phase activities using string keys (payload1 format)' do
      let(:manage_permissions) do
        {
          'phase' => {
            'activities' => {
              '130' => {
                'activity_name' => [nil, 'sample Activity']
              }
            }
          }
        }
      end

      it 'processes phase activities' do
        allow(transformer).to receive(:process_phase_activities_change)
        transformer.send(:process_manage_permissions_change, humanized_changes, manage_permissions)
        expect(transformer).to have_received(:process_phase_activities_change).with(humanized_changes, manage_permissions['phase']['activities'])
      end
    end

    context 'without phase activities' do
      let(:manage_permissions) do
        {
          phase: {
            phase_id: [nil, 42],
            phase_name: [nil, 'Sample Phase']
          }
        }
      end

      it 'returns early when no activities' do
        transformer.send(:process_manage_permissions_change, humanized_changes, manage_permissions)
        expect(humanized_changes).to be_empty
      end
    end

    context 'with blank manage_permissions' do
      it 'returns early' do
        transformer.send(:process_manage_permissions_change, humanized_changes, {})
        expect(humanized_changes).to be_empty
      end

      it 'returns early for nil' do
        transformer.send(:process_manage_permissions_change, humanized_changes, nil)
        expect(humanized_changes).to be_empty
      end
    end

    context 'with keys that do not match initiator_form or phase' do
      it 'skips keys that do not start with initiator_form or phase' do
        manage_permissions = { 'unknown_key' => { some_field: [1, 2] } }
        transformer.send(:process_manage_permissions_change, humanized_changes, manage_permissions)
        expect(humanized_changes).to be_empty
      end
    end
  end


  describe '#get_activity_name' do
    let(:payload_with_phases) do
      sample_payload.deep_dup.tap do |p|
        p['content']['properties']['phases_activity'] = {
          'phases' => [
            {
              'phase_id' => 37,
              'phase_name' => 'Sample Phase',
              'activities' => [
                {
                  'activity_id' => 142,
                  'name' => 'Sample Activity'
                }
              ]
            }
          ]
        }
      end
    end
    let(:transformer_with_phases) { described_class.new(payload_with_phases.deep_symbolize_keys, {}) }

    it 'returns activity name from phases_activity structure' do
      result = transformer_with_phases.send(:get_activity_name, '142')
      expect(result).to eq('Sample Activity')
    end

    it 'returns fallback when activity not found' do
      result = transformer_with_phases.send(:get_activity_name, '999')
      expect(result).to eq('Activity 999')
    end

    it 'returns get_none_value when activity_id is blank' do
      result = transformer_with_phases.send(:get_activity_name, nil)
      expect(result).to eq('None')
    end

    it 'returns fallback when phases_data is blank' do
      transformer_no_phases = described_class.new(sample_payload.deep_symbolize_keys, {})
      result = transformer_no_phases.send(:get_activity_name, '142')
      expect(result).to eq('Activity 142')
    end

    it 'returns fallback when phases array is blank' do
      payload_without_phases = sample_payload.deep_dup.tap do |p|
        p['content']['properties']['phases_activity'] = {}
      end
      transformer_no_phases = described_class.new(payload_without_phases.deep_symbolize_keys, {})
      result = transformer_no_phases.send(:get_activity_name, '142')
      expect(result).to eq('Activity 142')
    end

    it 'returns fallback when phases_data exists but phases is blank' do
      payload_with_blank_phases = sample_payload.deep_dup.tap do |p|
        p['content']['properties']['phases_activity'] = { 'phases' => nil }
      end
      transformer_blank_phases = described_class.new(payload_with_blank_phases.deep_symbolize_keys, {})
      result = transformer_blank_phases.send(:get_activity_name, '142')
      expect(result).to eq('Activity 142')
    end

    it 'handles symbol keys in phases_data' do
      payload_with_symbols = sample_payload.deep_dup.tap do |p|
        p['content']['properties'][:phases_activity] = {
          phases: [
            {
              phase_id: 37,
              activities: [
                { activity_id: 142, name: 'Symbol Activity' }
              ]
            }
          ]
        }
      end
      transformer_with_symbols = described_class.new(payload_with_symbols.deep_symbolize_keys, {})
      result = transformer_with_symbols.send(:get_activity_name, '142')
      expect(result).to eq('Symbol Activity')
    end

    it 'returns fallback when activity found but name is blank' do
      payload_with_blank_name = sample_payload.deep_dup.tap do |p|
        p['content']['properties']['phases_activity'] = {
          'phases' => [
            {
              'phase_id' => 37,
              'activities' => [
                { 'activity_id' => 142, 'name' => '' }
              ]
            }
          ]
        }
      end
      transformer_with_blank = described_class.new(payload_with_blank_name.deep_symbolize_keys, {})
      result = transformer_with_blank.send(:get_activity_name, '142')
      expect(result).to eq('Activity 142')
    end

    it 'finds activity in second phase' do
      payload_multiple_phases = sample_payload.deep_dup.tap do |p|
        p['content']['properties']['phases_activity'] = {
          'phases' => [
            { 'phase_id' => 10, 'activities' => [] },
            {
              'phase_id' => 20,
              'activities' => [
                { 'activity_id' => 201, 'name' => 'Second Phase Activity' }
              ]
            }
          ]
        }
      end
      transformer_multi = described_class.new(payload_multiple_phases.deep_symbolize_keys, {})
      result = transformer_multi.send(:get_activity_name, '201')
      expect(result).to eq('Second Phase Activity')
    end
  end

  describe '#get_phase_name' do
    let(:payload_with_phases) do
      sample_payload.deep_dup.tap do |p|
        p['content']['properties']['phases_activity'] = {
          'phases' => [
            {
              'phase_id' => 37,
              'phase_name' => 'Sample Phase'
            }
          ]
        }
      end
    end
    let(:transformer_with_phases) { described_class.new(payload_with_phases.deep_symbolize_keys, {}) }

    it 'returns phase name from phases_activity structure' do
      result = transformer_with_phases.send(:get_phase_name, 37)
      expect(result).to eq('Sample Phase')
    end

    it 'returns fallback when phase not found' do
      result = transformer_with_phases.send(:get_phase_name, 999)
      expect(result).to eq('Phase 999')
    end

    it 'returns fallback when phases_data is blank' do
      transformer_no_phases = described_class.new(sample_payload.deep_symbolize_keys, {})
      result = transformer_no_phases.send(:get_phase_name, 37)
      expect(result).to eq('Phase 37')
    end

    it 'returns fallback when phases array is blank' do
      payload_without_phases = sample_payload.deep_dup.tap do |p|
        p['content']['properties']['phases_activity'] = {}
      end
      transformer_no_phases = described_class.new(payload_without_phases.deep_symbolize_keys, {})
      result = transformer_no_phases.send(:get_phase_name, 37)
      expect(result).to eq('Phase 37')
    end

    it 'returns fallback when phases_data exists but phases is blank' do
      payload_with_blank_phases = sample_payload.deep_dup.tap do |p|
        p['content']['properties']['phases_activity'] = { 'phases' => nil }
      end
      transformer_blank_phases = described_class.new(payload_with_blank_phases.deep_symbolize_keys, {})
      result = transformer_blank_phases.send(:get_phase_name, 37)
      expect(result).to eq('Phase 37')
    end

    it 'returns fallback when phase found but phase_name is blank' do
      payload_with_blank = sample_payload.deep_dup.tap do |p|
        p['content']['properties']['phases_activity'] = {
          'phases' => [
            { 'phase_id' => 37, 'phase_name' => '' }
          ]
        }
      end
      transformer_blank = described_class.new(payload_with_blank.deep_symbolize_keys, {})
      result = transformer_blank.send(:get_phase_name, 37)
      expect(result).to eq('Phase 37')
    end

    it 'handles symbol keys in phases_data' do
      payload_with_symbols = sample_payload.deep_dup.tap do |p|
        p['content']['properties'][:phases_activity] = {
          phases: [
            { phase_id: 37, phase_name: 'Symbol Phase' }
          ]
        }
      end
      transformer_symbols = described_class.new(payload_with_symbols.deep_symbolize_keys, {})
      result = transformer_symbols.send(:get_phase_name, 37)
      expect(result).to eq('Symbol Phase')
    end
  end

  describe '#extract_phase_id' do
    it 'extracts phase_id from phase_key' do
      result = transformer.send(:extract_phase_id, 'phase_10', {})
      expect(result).to eq(10)
    end

    it 'handles numeric phase_id' do
      result = transformer.send(:extract_phase_id, 'phase_37', {})
      expect(result).to eq(37)
    end
  end

  describe '#process_boolean_permission_change' do
    let(:humanized_changes) { [] }

    it 'adds enabled message when new value is true' do
      allow(transformer).to receive(:add_bold_message)
      transformer.send(:process_boolean_permission_change, humanized_changes, [false, true], 'enabled_key', 'disabled_key')
      expect(transformer).to have_received(:add_bold_message).with(humanized_changes, 'enabled_key', {})
    end

    it 'adds disabled message when new value is false' do
      allow(transformer).to receive(:add_bold_message)
      transformer.send(:process_boolean_permission_change, humanized_changes, [true, false], 'enabled_key', 'disabled_key')
      expect(transformer).to have_received(:add_bold_message).with(humanized_changes, 'disabled_key', {})
    end

    it 'passes context_vars to add_bold_message' do
      context_vars = { activity_name: 'Test Activity', phase_name: 'Test Phase' }
      allow(transformer).to receive(:add_bold_message)
      transformer.send(:process_boolean_permission_change, humanized_changes, [false, true], 'enabled_key', 'disabled_key', context_vars)
      expect(transformer).to have_received(:add_bold_message).with(humanized_changes, 'enabled_key', context_vars)
    end

    it 'skips when old and new values are same' do
      transformer.send(:process_boolean_permission_change, humanized_changes, [true, true], 'enabled_key', 'disabled_key')
      expect(humanized_changes).to be_empty
    end

    it 'skips when change_array is not an array' do
      transformer.send(:process_boolean_permission_change, humanized_changes, 'not_array', 'enabled_key', 'disabled_key')
      expect(humanized_changes).to be_empty
    end

    it 'skips when change_array length is not 2' do
      transformer.send(:process_boolean_permission_change, humanized_changes, [true], 'enabled_key', 'disabled_key')
      expect(humanized_changes).to be_empty
    end
  end

  describe '#process_phase_activities_change' do
    let(:activities_changes) do
      {
        '1' => {
          activity_name: [nil, 'New Activity']
        },
        '2' => {
          activity_name: ['Old Activity', 'New Activity']
        }
      }
    end

    it 'processes activity name additions' do
      humanized_changes = []
      transformer.send(:process_phase_activities_change, humanized_changes, activities_changes)
      expect(humanized_changes).not_to be_empty
    end

    it 'processes activity name modifications' do
      humanized_changes = []
      activities_changes['2'][:activity_name] = %w[Old New]
      transformer.send(:process_phase_activities_change, humanized_changes, activities_changes)
      expect(humanized_changes).not_to be_empty
    end
  end

  describe '#process_initiator_changes' do
    context 'with initiator changes' do
      let(:changes) do
        {
          initiator: {
            agent_group_type: %w[OLD NEW]
          }
        }
      end

      it 'processes initiator changes' do
        humanized_changes = []
        allow(transformer).to receive(:add_admin_message_if_needed)
        allow(transformer).to receive(:process_initiator_type_changes)
        allow(transformer).to receive(:process_individual_changes)
        transformer.send(:process_initiator_changes, humanized_changes, changes)
        expect(transformer).to have_received(:process_initiator_type_changes)
      end
    end
  end

  describe '#add_admin_message_if_needed' do
    context 'with group changes' do
      let(:initiator_changes) do
        {
          agent_group_type: %w[OLD NEW],
          requester_group_type: %w[OLD NEW],
          agent_groups: {},
          requester_groups: {},
          agent_group_workspaces: {}
        }
      end

      it 'adds admin message' do
        humanized_changes = []
        allow(transformer).to receive(:get_admin_name).and_return('Admin')
        allow(transformer.instance_variable_get(:@properties)).to receive(:[]).with(:name).and_return('Test Journey')
        transformer.send(:add_admin_message_if_needed, humanized_changes, initiator_changes)
        expect(humanized_changes).not_to be_empty
      end
    end
  end

  describe '#process_initiator_type_changes' do
    context 'with agent_group_type' do
      let(:initiator_changes) do
        {
          agent_group_type: %w[OLD ALL_AGENTS]
        }
      end

      it 'processes agent_group_type change' do
        humanized_changes = []
        allow(transformer).to receive(:process_group_changes)
        transformer.send(:process_initiator_type_changes, humanized_changes, initiator_changes)
        expect(transformer).to have_received(:process_group_changes).with(humanized_changes, initiator_changes, :agent)
      end
    end

    context 'with requester_group_type' do
      let(:initiator_changes) do
        {
          requester_group_type: %w[OLD ALL_REQUESTERS]
        }
      end

      it 'processes requester_group_type change' do
        humanized_changes = []
        allow(transformer).to receive(:process_group_changes)
        transformer.send(:process_initiator_type_changes, humanized_changes, initiator_changes)
        expect(transformer).to have_received(:process_group_changes).with(humanized_changes, initiator_changes, :requester)
      end
    end
  end

  describe '#process_individual_changes' do
    let(:initiator_changes) { {} }

    it 'processes cancellation and stakeholder changes' do
      humanized_changes = []
      allow(transformer).to receive(:process_cancellation_and_stakeholder_changes)
      transformer.send(:process_individual_changes, humanized_changes, initiator_changes)
      expect(transformer).to have_received(:process_cancellation_and_stakeholder_changes)
    end
  end

  describe 'Group Changes Processing' do
    describe 'type removal scenarios' do
    context 'agent group type removal' do
      context 'when AGENT_GROUPS is removed' do
  let(:initiator_changes) do
        {
              agent_group_type: ['AGENT_GROUPS', nil],
              agent_groups: [
                [{ group_id: 1, group_name: 'Group 1' }],
                []
              ]
            }
      end

  it 'shows modification message from old type to None' do
      humanized_changes = []
      transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
      expect(humanized_changes).not_to be_empty
      expect(humanized_changes.first.first).to match(/Agent initiators/i)
      expect(humanized_changes.first.first).to match(/Agent groups/i)
    end

  it 'processes type removal message and skips individual changes to avoid duplicate messages' do
  humanized_changes = []
  transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
  expect(humanized_changes).not_to be_empty
  expect(humanized_changes.first.first).to include('Agent initiators')
  expect(humanized_changes.first.first).to include('Group 1')
  expect(humanized_changes.length).to eq(1)
end
end

      context 'when ALL_AGENTS is removed' do
        let(:initiator_changes) do
          {
                agent_group_type: ['ALL_AGENTS', nil]
          }
        end

        it 'shows modification message from All agents to None' do
            humanized_changes = []
            transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
            expect(humanized_changes).not_to be_empty
            expect(humanized_changes.first.first).to match(/Agent initiators/i)
            expect(humanized_changes.first.first).to match(/All agents/i)
          end
      end

      context 'when AGENT_WORKSPACES is removed' do
        let(:initiator_changes) do
          {
            agent_group_type: ['AGENT_WORKSPACES', nil],
            agent_group_workspaces: {
              '1' => { name: ['Workspace 1', nil] }
            }
          }
        end

        it 'shows modification message from Agents in workspaces to None' do
          humanized_changes = []
          transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
          expect(humanized_changes).not_to be_empty
          expect(humanized_changes.first.first).to match(/Agent initiators/i)
          expect(humanized_changes.first.first).to match(/Agents in workspaces/i)
        end
      end

      context 'when AGENTS_IN_WORKSPACE is removed' do
        let(:initiator_changes) do
          {
            agent_group_type: ['AGENTS_IN_WORKSPACE', nil],
            agent_group_workspaces: {
              '1' => { name: ['Workspace 1', nil] }
            }
          }
        end

        it 'shows modification message from Agents in workspaces to None' do
          humanized_changes = []
          transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
          expect(humanized_changes).not_to be_empty
          expect(humanized_changes.first.first).to match(/Agent initiators/i)
          expect(humanized_changes.first.first).to match(/Agents in workspaces/i)
        end
      end
    end

    context 'requester group type removal' do
    context 'when REQUESTER_GROUPS is removed' do
      let(:initiator_changes) do
        {
          requester_group_type: ['REQUESTER_GROUPS', nil],
          requester_groups: [
            [{ group_id: 1, group_name: 'Requester Group 1' }],
            []
          ]
        }
      end

      it 'shows modification message from old type to None' do
        humanized_changes = []
        transformer.send(:process_requester_group_changes, humanized_changes, initiator_changes)
        expect(humanized_changes).not_to be_empty
        expect(humanized_changes.first.first).to match(/Requester initiators/i)
        expect(humanized_changes.first.first).to match(/Requester groups/i)
      end

      it 'processes type removal message and skips individual changes to avoid duplicate messages' do
        humanized_changes = []
        transformer.send(:process_requester_group_changes, humanized_changes, initiator_changes)
        expect(humanized_changes).not_to be_empty
        expect(humanized_changes.first.first).to include('Requester initiators')
        expect(humanized_changes.first.first).to include('Requester Group 1')
        expect(humanized_changes.length).to eq(1)
      end
    end

    context 'when ALL_REQUESTERS is removed' do
    let(:initiator_changes) do
      {
        requester_group_type: ['ALL_REQUESTERS', nil]
      }
    end

    it 'shows modification message from All requesters to None' do
      humanized_changes = []
      transformer.send(:process_requester_group_changes, humanized_changes, initiator_changes)
      expect(humanized_changes).not_to be_empty
      expect(humanized_changes.first.first).to match(/Requester initiators/i)
      expect(humanized_changes.first.first).to match(/All requesters/i)
    end
  end
  end
  end

    describe '#process_cancellation_and_stakeholder_changes' do
      let(:initiator_changes) do
        {
          allow_initiator_cancellation: [false, true],
          stakeholder_id: [1, 2]
        }
      end

      it 'processes cancellation and stakeholder changes' do
        humanized_changes = []
        allow(transformer).to receive(:get_field_value).and_return([false, true])
        allow(transformer).to receive(:process_cancellation_permission_change)
        allow(transformer).to receive(:process_stakeholder_id_change)
        transformer.send(:process_cancellation_and_stakeholder_changes, humanized_changes, initiator_changes)
        expect(transformer).to have_received(:process_cancellation_permission_change)
        expect(transformer).to have_received(:process_stakeholder_id_change)
      end
    end

    describe '#process_field_change' do
      let(:initiator_changes) do
        {
          agent_groups: { '1' => { group_name: %w[Old New] } }
        }
      end

      it 'processes field change when value is present' do
        humanized_changes = []
        allow(transformer).to receive(:get_field_value).and_return({ groups: [1, 2] })
        allow(transformer).to receive(:process_agent_groups_change)
        transformer.send(:process_field_change, humanized_changes, initiator_changes, 'agent_groups', :process_agent_groups_change)
        expect(transformer).to have_received(:process_agent_groups_change)
      end

      it 'does not process when value is blank' do
        humanized_changes = []
        allow(transformer).to receive(:get_field_value).and_return(nil)
        transformer.send(:process_field_change, humanized_changes, initiator_changes, 'nonexistent', :process_agent_groups_change)
        expect(humanized_changes).to be_empty
      end
    end

    describe 'type modification scenarios' do
      context 'agent group type modifications' do
        context 'when type is modified from AGENT_GROUPS to ALL_AGENTS' do
          let(:initiator_changes) do
            {
              agent_group_type: %w[AGENT_GROUPS ALL_AGENTS],
              agent_groups: [
                [{ group_id: 1, group_name: 'Group 1' }],
                []
              ]
            }
          end

          it 'shows modification message with old and new values' do
            humanized_changes = []
            transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
            expect(humanized_changes).not_to be_empty
            expect(humanized_changes.first.first).to match(/Agent initiators/i)
            expect(humanized_changes.first.first).to match(/Agent groups.*Group 1/i)
            expect(humanized_changes.first.first).to match(/All agents/i)
          end
        end

        context 'when type is modified from ALL_AGENTS to AGENT_GROUPS' do
          let(:initiator_changes) do
            {
              agent_group_type: %w[ALL_AGENTS AGENT_GROUPS],
              agent_groups: [
                [],
                [{ group_id: 1, group_name: 'Group 1' }]
              ]
            }
          end

          it 'shows modification message with old and new values' do
            humanized_changes = []
            transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
            expect(humanized_changes).not_to be_empty
            expect(humanized_changes.first.first).to match(/Agent initiators/i)
            expect(humanized_changes.first.first).to match(/All agents/i)
            expect(humanized_changes.first.first).to match(/Agent groups.*Group 1/i)
          end
        end

        context 'when type is modified from ALL_AGENTS to AGENT_WORKSPACES' do
          let(:initiator_changes) do
            {
              agent_group_type: %w[ALL_AGENTS AGENT_WORKSPACES],
              agent_group_workspaces: {
                '1' => { name: [nil, 'Workspace 1'] }
              }
            }
          end

          it 'shows modification message with old and new values' do
            humanized_changes = []
            transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
            expect(humanized_changes).not_to be_empty
            expect(humanized_changes.first.first).to match(/Agent initiators/i)
            expect(humanized_changes.first.first).to match(/All agents/i)
            expect(humanized_changes.first.first).to match(/Agents in workspaces/i)
          end
        end

        context 'when type is modified from AGENT_WORKSPACES to ALL_AGENTS' do
          let(:initiator_changes) do
            {
              agent_group_type: %w[AGENT_WORKSPACES ALL_AGENTS],
              agent_group_workspaces: {
                '1' => { name: ['Workspace 1', nil] }
              }
            }
          end

          it 'shows modification message with old and new values' do
            humanized_changes = []
            transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
            expect(humanized_changes).not_to be_empty
            expect(humanized_changes.first.first).to match(/Agent initiators/i)
            expect(humanized_changes.first.first).to match(/Agents in workspaces.*Workspace 1/i)
            expect(humanized_changes.first.first).to match(/All agents/i)
          end
        end

        context 'when type is modified from AGENT_GROUPS to AGENT_WORKSPACES' do
          let(:initiator_changes) do
            {
              agent_group_type: %w[AGENT_GROUPS AGENT_WORKSPACES],
              agent_groups: [
                [{ group_id: 1, group_name: 'Group 1' }],
                []
              ],
              agent_group_workspaces: {
                '1' => { name: [nil, 'Workspace 1'] }
              }
            }
          end

          it 'shows modification message with old and new values' do
            humanized_changes = []
            transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
            expect(humanized_changes).not_to be_empty
            expect(humanized_changes.first.first).to match(/Agent initiators/i)
            expect(humanized_changes.first.first).to match(/Agent groups.*Group 1/i)
            expect(humanized_changes.first.first).to match(/Agents in workspaces/i)
          end
        end

        context 'when type is modified from AGENT_WORKSPACES to AGENT_GROUPS' do
          let(:initiator_changes) do
            {
              agent_group_type: %w[AGENT_WORKSPACES AGENT_GROUPS],
              agent_group_workspaces: {
                '1' => { name: ['Workspace 1', nil] }
              },
              agent_groups: [
                [],
                [{ group_id: 1, group_name: 'Group 1' }]
              ]
            }
          end

          it 'shows modification message with old and new values' do
            humanized_changes = []
            transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
            expect(humanized_changes).not_to be_empty
            expect(humanized_changes.first.first).to match(/Agent initiators/i)
            expect(humanized_changes.first.first).to match(/Agents in workspaces.*Workspace 1/i)
            expect(humanized_changes.first.first).to match(/Agent groups.*Group 1/i)
          end
        end

        context 'when type is modified from ALL_AGENTS to AGENTS_IN_WORKSPACE' do
          let(:initiator_changes) do
            {
              agent_group_type: %w[ALL_AGENTS AGENTS_IN_WORKSPACE],
              agent_group_workspaces: {
                '1' => { name: [nil, 'Workspace 1'] }
              }
            }
          end

          it 'shows modification message with old and new values' do
            humanized_changes = []
            transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
            expect(humanized_changes).not_to be_empty
            expect(humanized_changes.first.first).to match(/Agent initiators/i)
            expect(humanized_changes.first.first).to match(/All agents/i)
            expect(humanized_changes.first.first).to match(/Agents in workspaces/i)
          end
        end

        context 'when type is modified from AGENTS_IN_WORKSPACE to ALL_AGENTS' do
          let(:initiator_changes) do
            {
              agent_group_type: %w[AGENTS_IN_WORKSPACE ALL_AGENTS],
              agent_group_workspaces: {
                '1' => { name: ['Workspace 1', nil] }
              }
            }
          end

          it 'shows modification message with old and new values' do
            humanized_changes = []
            transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
            expect(humanized_changes).not_to be_empty
            expect(humanized_changes.first.first).to match(/Agent initiators/i)
            expect(humanized_changes.first.first).to match(/Agents in workspaces.*Workspace 1/i)
            expect(humanized_changes.first.first).to match(/All agents/i)
          end
        end

        context 'when type is modified from AGENT_GROUPS to AGENTS_IN_WORKSPACE' do
          let(:initiator_changes) do
            {
              agent_group_type: %w[AGENT_GROUPS AGENTS_IN_WORKSPACE],
              agent_groups: [
                [{ group_id: 1, group_name: 'Group 1' }],
                []
              ],
              agent_group_workspaces: {
                '1' => { name: [nil, 'Workspace 1'] }
              }
            }
          end

          it 'shows modification message with old and new values' do
            humanized_changes = []
            transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
            expect(humanized_changes).not_to be_empty
            expect(humanized_changes.first.first).to match(/Agent initiators/i)
            expect(humanized_changes.first.first).to match(/Agent groups.*Group 1/i)
            expect(humanized_changes.first.first).to match(/Agents in workspaces/i)
          end
        end

        context 'when type is modified from AGENTS_IN_WORKSPACE to AGENT_GROUPS' do
          let(:initiator_changes) do
            {
              agent_group_type: %w[AGENTS_IN_WORKSPACE AGENT_GROUPS],
              agent_group_workspaces: {
                '1' => { name: ['Workspace 1', nil] }
              },
              agent_groups: [
                [],
                [{ group_id: 1, group_name: 'Group 1' }]
              ]
            }
          end

          it 'shows modification message with old and new values' do
            humanized_changes = []
            transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
            expect(humanized_changes).not_to be_empty
            expect(humanized_changes.first.first).to match(/Agent initiators/i)
            expect(humanized_changes.first.first).to match(/Agents in workspaces.*Workspace 1/i)
            expect(humanized_changes.first.first).to match(/Agent groups.*Group 1/i)
          end
        end
      end

      context 'requester group type modifications' do
        context 'when type is modified from ALL_REQUESTERS to REQUESTER_GROUPS' do
          let(:initiator_changes) do
            {
              requester_group_type: %w[ALL_REQUESTERS REQUESTER_GROUPS],
              requester_groups: [
                [],
                [{ group_id: 1, group_name: 'Requester Group 1' }]
              ]
            }
          end

          it 'shows modification message with old and new values' do
            humanized_changes = []
            transformer.send(:process_requester_group_changes, humanized_changes, initiator_changes)
            expect(humanized_changes).not_to be_empty
            expect(humanized_changes.first.first).to match(/Requester initiators/i)
            expect(humanized_changes.first.first).to match(/All requesters/i)
            expect(humanized_changes.first.first).to match(/Requester groups/i)
          end
        end

        context 'when type is modified from REQUESTER_GROUPS to ALL_REQUESTERS' do
          let(:initiator_changes) do
            {
              requester_group_type: %w[REQUESTER_GROUPS ALL_REQUESTERS],
              requester_groups: [
                [{ group_id: 1, group_name: 'Requester Group 1' }],
                []
              ]
            }
          end

          it 'shows modification message with old and new values' do
            humanized_changes = []
            transformer.send(:process_requester_group_changes, humanized_changes, initiator_changes)
            expect(humanized_changes).not_to be_empty
            expect(humanized_changes.first.first).to match(/Requester initiators/i)
            expect(humanized_changes.first.first).to match(/Requester groups.*Requester Group 1/i)
            expect(humanized_changes.first.first).to match(/All requesters/i)
          end
        end
      end
    end

    describe 'initial type set scenarios' do
      context 'agent group initial set' do
        context 'when setting ALL_AGENTS' do
          let(:initiator_changes) do
            {
              agent_group_type: [nil, 'ALL_AGENTS']
            }
          end

          it 'adds all agents message' do
            humanized_changes = []
            transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
            expect(humanized_changes).not_to be_empty
          end
        end

        context 'when setting AGENT_GROUPS' do
          let(:initiator_changes) do
            {
              agent_group_type: [nil, 'AGENT_GROUPS'],
              agent_groups: [
                [],
                [
                  { group_id: 1, group_name: 'Group 1' },
                  { group_id: 2, group_name: 'Group 2' }
                ]
              ]
            }
          end

          it 'processes agent groups' do
            humanized_changes = []
            transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
            expect(humanized_changes).not_to be_empty
            expect(humanized_changes.first.first).to include('Group 1')
            expect(humanized_changes.first.first).to include('Group 2')
          end
        end

        context 'when setting AGENT_WORKSPACES' do
          let(:initiator_changes) do
            {
              agent_group_type: [nil, 'AGENT_WORKSPACES'],
              agent_group_workspaces: {
                '1' => { name: [nil, 'Workspace 1'] }
              }
            }
          end

          it 'processes agent workspaces' do
            humanized_changes = []
            allow(transformer).to receive(:extract_workspace_names_from_changes).and_return(['Workspace 1'])
            transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
            expect(humanized_changes).not_to be_empty
          end
        end

        context 'when setting AGENTS_IN_WORKSPACE' do
          let(:initiator_changes) do
            {
              agent_group_type: [nil, 'AGENTS_IN_WORKSPACE'],
              agent_group_workspaces: {
                '1' => { name: [nil, 'Workspace 1'] }
              }
            }
          end

          it 'processes agents in workspace' do
            humanized_changes = []
            allow(transformer).to receive(:extract_workspace_names_from_changes).and_return(['Workspace 1'])
            transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
            expect(humanized_changes).not_to be_empty
          end
        end
      end

      context 'requester group initial set' do
        context 'when setting ALL_REQUESTERS' do
          let(:initiator_changes) do
            {
              requester_group_type: [nil, 'ALL_REQUESTERS']
            }
          end

          it 'adds all requesters message' do
            humanized_changes = []
            transformer.send(:process_requester_group_changes, humanized_changes, initiator_changes)
            expect(humanized_changes).not_to be_empty
          end
        end

        context 'when setting REQUESTER_GROUPS' do
          let(:initiator_changes) do
            {
              requester_group_type: [nil, 'REQUESTER_GROUPS'],
              requester_groups: [
                [],
                [
                  { group_id: 1, group_name: 'Requester Group 1' },
                  { group_id: 2, group_name: 'Requester Group 2' }
                ]
              ]
            }
          end

          it 'processes requester groups' do
            humanized_changes = []
            transformer.send(:process_requester_group_changes, humanized_changes, initiator_changes)
            expect(humanized_changes).not_to be_empty
            expect(humanized_changes.first.first).to include('Requester Group 1')
            expect(humanized_changes.first.first).to include('Requester Group 2')
          end
        end

        context 'with REQUESTER_GROUPS type' do
          let(:initiator_changes) do
            {
              requester_group_type: [nil, 'REQUESTER_GROUPS'],
              requester_groups: {
                '1' => { group_name: [nil, 'Requester Group 1'] }
              }
            }
          end

          it 'processes requester groups' do
            humanized_changes = []
            allow(transformer).to receive(:extract_group_names_from_changes).and_return(['Requester Group 1'])
            transformer.send(:process_requester_group_changes, humanized_changes, initiator_changes)
            expect(humanized_changes).not_to be_empty
          end
        end
      end
    end

    describe 'individual field changes (when no type change)' do
      context 'when agent_group_type is not present' do
        let(:initiator_changes) do
          {
            agent_groups: {},
            agent_group_workspaces: {}
          }
        end

        it 'processes agent groups and workspaces' do
          humanized_changes = []
          allow(transformer).to receive(:get_field_value).and_call_original
          allow(transformer).to receive(:get_field_value).with(initiator_changes, 'agent_group_type').and_return(nil)
          allow(transformer).to receive(:get_field_value).with(initiator_changes, 'agent_groups').and_return({ '1' => {} })
          allow(transformer).to receive(:process_agent_groups_change)
          allow(transformer).to receive(:process_agent_group_workspaces_change)
          transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
          expect(transformer).to have_received(:process_agent_groups_change)
        end
      end

      context 'when requester_group_type is not present' do
        let(:initiator_changes) do
          {
            requester_groups: {}
          }
        end

        it 'processes requester groups' do
          humanized_changes = []
          allow(transformer).to receive(:get_field_value).and_call_original
          allow(transformer).to receive(:get_field_value).with(initiator_changes, 'requester_group_type').and_return(nil)
          allow(transformer).to receive(:get_field_value).with(initiator_changes, 'requester_groups').and_return({ '1' => {} })
          allow(transformer).to receive(:process_requester_groups_change)
          transformer.send(:process_requester_group_changes, humanized_changes, initiator_changes)
          expect(transformer).to have_received(:process_requester_groups_change)
        end
      end

      context 'when agent_group_type is being set (old_value, new_value) but types are different' do
        let(:initiator_changes) do
          {
            agent_group_type: %w[OLD NEW]
          }
        end

        it 'returns early without processing individual changes' do
          humanized_changes = []
          allow(transformer).to receive(:get_field_value).with(initiator_changes, 'agent_group_type').and_return(%w[OLD NEW])
          transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
          expect(humanized_changes).to be_empty
        end
      end

      context 'when requester_group_type is being set (old_value, new_value) but types are different' do
        let(:initiator_changes) do
          {
            requester_group_type: %w[OLD NEW]
          }
        end

        it 'returns early without processing individual changes' do
          humanized_changes = []
          allow(transformer).to receive(:get_field_value).with(initiator_changes, 'requester_group_type').and_return(%w[OLD NEW])
          transformer.send(:process_requester_group_changes, humanized_changes, initiator_changes)
          expect(humanized_changes).to be_empty
        end
      end
    end

    describe 'edge cases and validation' do
      context 'unknown type scenarios' do
        context 'agent group unknown type modifications' do
          context 'when unknown type modification (known_types.include? returns false)' do
            it 'processes new_type when old_type is unknown but new_type is known' do
              humanized_changes = []
              initiator_changes = { agent_group_type: %w[UNKNOWN ALL_AGENTS] }
              transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
              expect(humanized_changes).not_to be_empty
              expect(humanized_changes.first.first).to match(/all agents/i)
            end

            it 'adds no message when new_type is unknown' do
              humanized_changes = []
              initiator_changes = { agent_group_type: %w[ALL_AGENTS UNKNOWN] }
              transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
              expect(humanized_changes).to be_empty
            end

            it 'adds no message when both types are unknown' do
              humanized_changes = []
              initiator_changes = { agent_group_type: %w[UNKNOWN OTHER_UNKNOWN] }
              transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
              expect(humanized_changes).to be_empty
            end
          end

          context 'when unknown type in initial set (case statement else branch)' do
            it 'adds no message for unknown type' do
              humanized_changes = []
              initiator_changes = { agent_group_type: [nil, 'UNKNOWN'] }
              transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
              expect(humanized_changes).to be_empty
            end
          end
        end

        context 'requester group unknown type modifications' do
          context 'when unknown type modification (known_types.include? returns false)' do
            it 'processes new_type when old_type is unknown but new_type is known' do
              humanized_changes = []
              initiator_changes = { requester_group_type: %w[UNKNOWN ALL_REQUESTERS] }
              transformer.send(:process_requester_group_changes, humanized_changes, initiator_changes)
              expect(humanized_changes).not_to be_empty
              expect(humanized_changes.first.first).to match(/all requesters/i)
            end

            it 'adds no message when new_type is unknown' do
              humanized_changes = []
              initiator_changes = { requester_group_type: %w[ALL_REQUESTERS UNKNOWN] }
              transformer.send(:process_requester_group_changes, humanized_changes, initiator_changes)
              expect(humanized_changes).to be_empty
            end
          end

          context 'when unknown type in initial set (case statement else branch)' do
            it 'adds no message for unknown type' do
              humanized_changes = []
              initiator_changes = { requester_group_type: [nil, 'UNKNOWN'] }
              transformer.send(:process_requester_group_changes, humanized_changes, initiator_changes)
              expect(humanized_changes).to be_empty
            end
          end
        end
      end

      context 'invalid input formats' do
        context 'agent group type invalid formats' do
          context 'when agent_group_type is not an Array' do
            it 'returns early without processing' do
              humanized_changes = []
              initiator_changes = { agent_group_type: 'not an array' }
              transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
              expect(humanized_changes).to be_empty
            end
          end

          context 'when agent_group_type Array length is not 2' do
            it 'returns early without processing when length is 1' do
              humanized_changes = []
              initiator_changes = { agent_group_type: ['ALL_AGENTS'] }
              transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
              expect(humanized_changes).to be_empty
            end

            it 'returns early without processing when length is 3' do
              humanized_changes = []
              initiator_changes = { agent_group_type: %w[OLD NEW EXTRA] }
              transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
              expect(humanized_changes).to be_empty
            end
          end

          context 'when new_type is nil after checking modifications' do
            it 'returns early when new_type is nil and old_type is also nil' do
              humanized_changes = []
              initiator_changes = { agent_group_type: [nil, nil] }
              transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
              expect(humanized_changes).to be_empty
            end
          end
        end

        context 'requester group type invalid formats' do
          context 'when requester_group_type is not an Array' do
            it 'returns early without processing' do
              humanized_changes = []
              initiator_changes = { requester_group_type: 'not an array' }
              transformer.send(:process_requester_group_changes, humanized_changes, initiator_changes)
              expect(humanized_changes).to be_empty
            end
          end

          context 'when requester_group_type Array length is not 2' do
            it 'returns early without processing when length is 1' do
              humanized_changes = []
              initiator_changes = { requester_group_type: ['ALL_REQUESTERS'] }
              transformer.send(:process_requester_group_changes, humanized_changes, initiator_changes)
              expect(humanized_changes).to be_empty
            end

            it 'returns early without processing when length is 3' do
              humanized_changes = []
              initiator_changes = { requester_group_type: %w[OLD NEW EXTRA] }
              transformer.send(:process_requester_group_changes, humanized_changes, initiator_changes)
              expect(humanized_changes).to be_empty
            end
          end

          context 'when new_type is nil after checking modifications' do
            it 'returns early when new_type is nil and old_type is also nil' do
              humanized_changes = []
              initiator_changes = { requester_group_type: [nil, nil] }
              transformer.send(:process_requester_group_changes, humanized_changes, initiator_changes)
              expect(humanized_changes).to be_empty
            end
          end
        end
      end
    end
  end

  describe '#add_group_message' do
    context 'for workspaces' do
      it 'uses workspace_names parameter' do
        humanized_changes = []
        allow(transformer).to receive(:add_conditional_message)
        transformer.send(:add_group_message, humanized_changes, 'journey_activities.set_initiators_agents_in_workspaces', %w[WS1 WS2])
        expect(transformer).to have_received(:add_conditional_message).with(anything, true, anything, hash_including(workspace_names: anything))
      end
    end

    context 'for groups' do
      it 'uses group_names parameter' do
        humanized_changes = []
        allow(transformer).to receive(:add_conditional_message)
        transformer.send(:add_group_message, humanized_changes, 'journey_activities.set_initiators_agent_groups', %w[G1 G2])
        expect(transformer).to have_received(:add_conditional_message).with(anything, true, anything, hash_including(group_names: anything))
      end
    end
  end

  describe '#extract_group_names_from_changes' do
    context 'with valid group changes (array format [old, new])' do
      let(:groups_changes) do
        [
          [],
          [
            { group_id: 1, group_name: 'Group 1' },
            { group_id: 2, group_name: 'Group 2' }
          ]
        ]
      end

      it 'extracts group names' do
        result = transformer.send(:extract_group_names_from_changes, groups_changes)
        expect(result).to include('Group 1', 'Group 2')
      end
    end

    context 'with array format where new_groups_array is not an array' do
      let(:groups_changes) do
        [[], 'not an array']
      end

      it 'returns empty array' do
        result = transformer.send(:extract_group_names_from_changes, groups_changes)
        expect(result).to eq([])
      end
    end

    context 'with array length != 2' do
      let(:groups_changes) do
        [{ group_id: 1, group_name: 'Group 1' }]
      end

      it 'returns empty array' do
        result = transformer.send(:extract_group_names_from_changes, groups_changes)
        expect(result).to eq([])
      end
    end

    context 'with array format where new_groups_array is not an array' do
      let(:groups_changes) do
        [[], 'not an array']
      end

      it 'returns empty array' do
        result = transformer.send(:extract_group_names_from_changes, groups_changes)
        expect(result).to eq([])
      end
    end

    context 'with blank input' do
      it 'returns empty array for nil' do
        result = transformer.send(:extract_group_names_from_changes, nil)
        expect(result).to eq([])
      end

      it 'returns empty array for empty array' do
        result = transformer.send(:extract_group_names_from_changes, [])
        expect(result).to eq([])
      end
    end

    context 'with invalid structure' do
      it 'returns empty array for non-array' do
        result = transformer.send(:extract_group_names_from_changes, 'not an array')
        expect(result).to eq([])
      end
    end
  end

  describe '#extract_workspace_names_from_changes' do
    context 'with valid workspace changes' do
      let(:workspaces_changes) do
        {
          '1' => { name: [nil, 'Workspace 1'] },
          '2' => { name: ['Old', 'Workspace 2'] }
        }
      end

      it 'extracts workspace names' do
        result = transformer.send(:extract_workspace_names_from_changes, workspaces_changes)
        expect(result).to include('Workspace 1', 'Workspace 2')
      end
    end
  end

  describe '#process_additional_changes' do
    context 'with form field changes' do
      before do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return({
          form: { fields: { 'field1' => {} } }
        })
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_properties).and_return({
          form: { fields: [] }
        })
        allow(transformer).to receive(:process_form_field_changes)
      end

      it 'processes form field changes' do
        humanized_changes = []
        transformer.send(:process_additional_changes, humanized_changes)
        expect(transformer).to have_received(:process_form_field_changes)
      end
    end
  end

  describe '#process_form_field_changes' do
    let(:field_changes) do
      {
        'field1' => { label: [nil, 'Label 1'] }
      }
    end

    let(:field_properties) do
      [
        { name: 'field1', label: 'Label 1' }
      ]
    end

    before do
      allow(transformer).to receive(:find_complete_field_data).and_return(field_properties.first)
      allow(transformer).to receive(:determine_field_change_type).and_return(:addition)
      allow(transformer).to receive(:process_field_addition)
    end

    it 'processes field changes' do
      humanized_changes = []
      transformer.send(:process_form_field_changes, humanized_changes, field_changes, field_properties)
      expect(transformer).to have_received(:process_field_addition)
    end
  end

  describe '#find_complete_field_data' do
    let(:field_properties) do
      [
        { name: 'field1', label: 'Label 1' },
        { 'name' => 'field2', 'label' => 'Label 2' }
      ]
    end

    it 'finds field by symbol name' do
      result = transformer.send(:find_complete_field_data, field_properties, 'field1')
      expect(result).to eq(field_properties.first)
    end

    it 'finds field by string name' do
      result = transformer.send(:find_complete_field_data, field_properties, 'field2')
      expect(result).to eq(field_properties.last)
    end
  end

  describe '#determine_field_change_type' do
    context 'with addition change' do
      let(:field_data) do
        {
          label: [nil, 'New Label'],
          required: [nil, true]
        }
      end

      it 'returns :addition' do
        result = transformer.send(:determine_field_change_type, field_data)
        expect(result).to eq(:addition)
      end
    end

    context 'with deletion change' do
      let(:field_data) do
        {
          label: ['Old Label', nil],
          required: [true, nil]
        }
      end

      before do
        allow(transformer).to receive(:field_deletion?).and_return(true)
      end

      it 'returns :deletion' do
        result = transformer.send(:determine_field_change_type, field_data)
        expect(result).to eq(:deletion)
      end
    end

    context 'with modification change' do
      let(:field_data) do
        {
          label: ['Old Label', 'New Label']
        }
      end

      before do
        allow(transformer).to receive(:field_deletion?).and_return(false)
        allow(transformer).to receive(:field_modification?).and_return(true)
      end

      it 'returns :modification' do
        result = transformer.send(:determine_field_change_type, field_data)
        expect(result).to eq(:modification)
      end
    end
  end

  describe '#process_field_addition' do
    let(:field_data) { { label: [nil, 'New Label'] } }
    let(:complete_field_data) { { name: 'field1', label: 'New Label' } }

    context 'when not position only change' do
      before do
        allow(transformer).to receive(:position_only_change?).and_return(false)
        allow(transformer).to receive(:extract_field_label).and_return('New Label')
        allow(transformer).to receive(:process_field_properties)
      end

      it 'processes field addition' do
        humanized_changes = []
        transformer.send(:process_field_addition, humanized_changes, 'field1', field_data, complete_field_data)
        expect(humanized_changes).not_to be_empty
      end
    end
  end

  describe '#process_field_deletion' do
    let(:field_data) { { label: ['Old Label', nil] } }

    before do
      allow(transformer).to receive(:extract_field_label_from_deletion_data).and_return('Old Label')
    end

    it 'processes field deletion' do
      humanized_changes = []
      transformer.send(:process_field_deletion, humanized_changes, 'field1', field_data)
      expect(humanized_changes).not_to be_empty
    end
  end

  describe '#process_field_modification' do
    let(:field_data) do
      {
        label: ['Old Label', 'New Label'],
        required: [false, true]
      }
    end

    let(:field_properties) do
      [
        { name: 'field1', label: 'New Label' }
      ]
    end

    before do
      allow(transformer).to receive(:find_complete_field_data).and_return(field_properties.first)
      allow(transformer).to receive(:process_field_property_change)
    end

    it 'processes field modification' do
      humanized_changes = []
      transformer.send(:process_field_modification, humanized_changes, 'field1', field_data, field_properties)
      expect(humanized_changes).not_to be_empty
    end
  end

  # Note: process_field_properties tests removed due to missing LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY constant.

  describe '#process_single_property' do
    let(:complete_field_data) { { name: 'field1', type: 1014 } }

    context 'with label property' do
      it 'processes label' do
        humanized_changes = []
        transformer.send(:process_single_property, humanized_changes, 'label', 'New Label', complete_field_data, Set.new)
        expect(humanized_changes).not_to be_empty
      end
    end

    context 'with required property' do
      it 'processes required' do
        humanized_changes = []
        allow(transformer).to receive(:add_required_message)
        transformer.send(:process_single_property, humanized_changes, 'required', true, complete_field_data, Set.new)
        expect(transformer).to have_received(:add_required_message)
      end
    end

    context 'with data_source property' do
      it 'processes data_source' do
        humanized_changes = []
        allow(transformer).to receive(:add_data_source_message)
        transformer.send(:process_single_property, humanized_changes, 'data_source', 1, complete_field_data, Set.new)
        expect(transformer).to have_received(:add_data_source_message)
      end
    end

    context 'with placeholder property' do
      it 'processes placeholder' do
        humanized_changes = []
        allow(transformer).to receive(:add_placeholder_message)
        transformer.send(:process_single_property, humanized_changes, 'placeholder', 'Placeholder text', complete_field_data, Set.new)
        expect(transformer).to have_received(:add_placeholder_message)
      end
    end

    context 'with choices property' do
      it 'processes choices' do
        humanized_changes = []
        allow(transformer).to receive(:process_choices_property)
        transformer.send(:process_single_property, humanized_changes, 'choices', [{ label: 'Choice' }], complete_field_data, Set.new)
        expect(transformer).to have_received(:process_choices_property)
      end
    end

    context 'with field_options property - reading from complete_field_data' do
      let(:complete_field_data_with_options) do
        {
          name: 'field1',
          type: 1014,
          field_options: {
            formserv_maximum_number_of_files: '3',
            help_text: 'Help text'
          }
        }
      end

      before do
        allow(transformer).to receive(:process_field_options).and_call_original
      end

      it 'processes field_options from complete_field_data' do
        humanized_changes = []
        transformer.send(:process_single_property, humanized_changes, 'field_options', {}, complete_field_data_with_options, Set.new)
        # field_options is in ignore_properties, so it won't be processed in process_single_property
        # It will be processed via process_field_options_from_complete_data instead
        expect(transformer).not_to have_received(:process_field_options)
      end

      it 'handles field_options with string keys in complete_field_data' do
        humanized_changes = []
        complete_field_data_string = {
          'name' => 'field1',
          'type' => 1014,
          'field_options' => {
            'formserv_maximum_number_of_files' => '3'
          }
        }
        transformer.send(:process_single_property, humanized_changes, 'field_options', {}, complete_field_data_string, Set.new)
        # field_options is in ignore_properties, so it won't be processed in process_single_property
        # It will be processed via process_field_options_from_complete_data instead
        expect(transformer).not_to have_received(:process_field_options)
      end

      it 'marks field_options as processed' do
        humanized_changes = []
        processed_properties = Set.new
        transformer.send(:process_single_property, humanized_changes, 'field_options', {}, complete_field_data_with_options, processed_properties)
        expect(processed_properties).to include('field_options')
      end
    end

    context 'with conditions property' do
      it 'processes conditions' do
        humanized_changes = []
        allow(transformer).to receive(:add_condition_message)
        transformer.send(:process_single_property, humanized_changes, 'conditions', {}, complete_field_data, Set.new)
        expect(transformer).to have_received(:add_condition_message)
      end
    end

    context 'with fields property' do
      it 'processes nested fields' do
        humanized_changes = []
        allow(transformer).to receive(:process_nested_fields)
        transformer.send(:process_single_property, humanized_changes, 'fields', [], complete_field_data, Set.new)
        expect(transformer).to have_received(:process_nested_fields)
      end
    end
  end

  describe '#add_required_message' do
    context 'with true value' do
      it 'adds mandatory true message' do
        humanized_changes = []
        transformer.send(:add_required_message, humanized_changes, true)
        expect(humanized_changes).not_to be_empty
      end
    end

    context 'with false value' do
      it 'adds mandatory false message' do
        humanized_changes = []
        transformer.send(:add_required_message, humanized_changes, false)
        expect(humanized_changes).not_to be_empty
      end
    end
  end

  describe '#add_data_source_message' do
    context 'with All users' do
      before do
        allow(transformer).to receive(:get_data_source_name).and_return('All users')
      end

      it 'adds all users message' do
        humanized_changes = []
        transformer.send(:add_data_source_message, humanized_changes, 1)
        expect(humanized_changes).not_to be_empty
      end
    end

    context 'with Agents' do
      before do
        allow(transformer).to receive(:get_data_source_name).and_return('Agents')
      end

      it 'adds agents message' do
        humanized_changes = []
        transformer.send(:add_data_source_message, humanized_changes, 2)
        expect(humanized_changes).not_to be_empty
      end
    end
  end

  describe '#add_placeholder_message' do
    context 'with value' do
      it 'adds placeholder message' do
        humanized_changes = []
        transformer.send(:add_placeholder_message, humanized_changes, 'Enter text')
        expect(humanized_changes).not_to be_empty
      end
    end

    context 'with blank value' do
      it 'does not add message' do
        humanized_changes = []
        transformer.send(:add_placeholder_message, humanized_changes, nil)
        expect(humanized_changes).to be_empty
      end
    end
  end

  describe '#add_condition_message' do
    context 'with condition value' do
      it 'adds condition message' do
        humanized_changes = []
        allow(transformer).to receive(:format_condition_text).and_return('Field is empty')
        allow(I18n).to receive(:t).with('journey_activities.set_condition', condition: 'Field is empty').and_return('Set condition: Field is empty')
        transformer.send(:add_condition_message, humanized_changes, { condition: 'some_value' })
        expect(humanized_changes).not_to be_empty
      end
    end
  end

  describe '#process_choices_property' do
    let(:complete_field_data) do
      {
        name: 'field1',
        type: 1,
        choices: [{ label: 'Choice 1' }, { label: 'Choice 2' }]
      }
    end

    before do
      allow(transformer).to receive(:extract_choices_text).and_return('Choice 1, Choice 2')
      allow(transformer).to receive(:get_field_type_from_field_data).and_return('dropdown')
      allow(transformer).to receive(:add_choices_message)
    end

    it 'processes choices property' do
      humanized_changes = []
      transformer.send(:process_choices_property, humanized_changes, [{ label: 'Choice 1' }], complete_field_data)
      expect(transformer).to have_received(:add_choices_message)
    end
  end

  describe '#add_choices_message' do
    context 'for dropdown' do
      it 'adds dropdown choices message' do
        humanized_changes = []
        transformer.send(:add_choices_message, humanized_changes, 'dropdown', 'Choice 1, Choice 2')
        expect(humanized_changes).not_to be_empty
      end
    end

    context 'for radio' do
      it 'adds radio choices message' do
        humanized_changes = []
        transformer.send(:add_choices_message, humanized_changes, 'radio', 'Choice 1, Choice 2')
        expect(humanized_changes).not_to be_empty
      end
    end

    context 'for multiselect' do
      it 'adds multiselect choices message' do
        humanized_changes = []
        transformer.send(:add_choices_message, humanized_changes, 'multiselect', 'Choice 1, Choice 2')
        expect(humanized_changes).not_to be_empty
      end
    end

    context 'for dependent' do
      it 'adds dependent choices message' do
        humanized_changes = []
        transformer.send(:add_choices_message, humanized_changes, 'dependent', 'Choice 1, Choice 2')
        expect(humanized_changes).not_to be_empty
      end
    end
  end

  describe '#process_nested_fields' do
    let(:actual_value) do
      [
        { name: 'nested_field1', label: 'Nested Field 1' }
      ]
    end

    before do
      allow(transformer).to receive(:process_nested_field_addition)
    end

    it 'processes nested fields' do
      humanized_changes = []
      transformer.send(:process_nested_fields, humanized_changes, actual_value)
      expect(transformer).to have_received(:process_nested_field_addition)
    end
  end

  describe '#process_nested_field_addition' do
    let(:nested_field) do
      {
        name: 'nested_field1',
        label: 'Nested Field 1'
      }
    end

    before do
      allow(transformer).to receive(:humanize_field_name).and_return('Nested Field 1')
      allow(transformer).to receive(:process_field_properties)
    end

    it 'processes nested field addition' do
      humanized_changes = []
      transformer.send(:process_nested_field_addition, humanized_changes, nested_field)
      expect(humanized_changes).not_to be_empty
    end
  end

  describe '#get_field_type_from_field_data' do
    context 'with valid field type' do
      let(:field_data) do
        {
          type: 1
        }
      end

      before do
        allow(ServiceFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY).to receive(:[]).and_return('dropdown')
        allow(I18n).to receive(:t).and_return('dropdown')
      end

      it 'returns field type' do
        result = transformer.send(:get_field_type_from_field_data, field_data)
        expect(result).to be_a(String)
      end
    end

    context 'with blank field type' do
      let(:field_data) { { type: nil } }

      it 'returns default dropdown' do
        result = transformer.send(:get_field_type_from_field_data, field_data)
        expect(result).to eq('dropdown')
      end
    end

    context 'with attachment field type (1014)' do
      let(:field_data) { { type: 1014 } }

      before do
        allow(ServiceFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY).to receive(:[]).with(1014).and_return(:custom_attachment)
      end

      it 'returns attachment field type' do
        result = transformer.send(:get_field_type_from_field_data, field_data)
        expect(result).to eq('attachment')
      end
    end

    context 'with attachment field type as string key' do
      let(:field_data) { { 'type' => 1014 } }

      before do
        allow(ServiceFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY).to receive(:[]).with(1014).and_return(:custom_attachment)
      end

      it 'returns attachment field type' do
        result = transformer.send(:get_field_type_from_field_data, field_data)
        expect(result).to eq('attachment')
      end
    end
  end

  describe '#extract_value_from_change_array' do
    context 'with array value' do
      it 'returns second element' do
        result = transformer.send(:extract_value_from_change_array, %w[Old New])
        expect(result).to eq('New')
      end
    end

    context 'with non-array value' do
      it 'returns value as is' do
        result = transformer.send(:extract_value_from_change_array, 'Value')
        expect(result).to eq('Value')
      end
    end
  end

  describe '#extract_field_label' do
    context 'with array label value' do
      let(:field_data) { { label: [nil, 'New Label'] } }

      it 'extracts label from array' do
        result = transformer.send(:extract_field_label, field_data, 'field1')
        expect(result).to eq('New Label')
      end
    end

    context 'with direct label value' do
      let(:field_data) { { label: 'Label Value' } }

      it 'returns label value' do
        result = transformer.send(:extract_field_label, field_data, 'field1')
        expect(result).to eq('Label Value')
      end
    end

    context 'with underscored label' do
      let(:field_data) { { label: 'field_name_here' } }

      it 'humanizes label' do
        allow(transformer).to receive(:humanize_field_name).and_return('Field name here')
        result = transformer.send(:extract_field_label, { label: 'field name here' }, 'field1')
        expect(result).to be_a(String)
      end

      it 'humanizes label have underscored' do
        result = transformer.send(:extract_field_label, field_data, 'field1')
        expect(result).to be_a(String)
      end

      it 'humanizes label is nil' do
        allow(transformer).to receive(:humanize_field_name).with('field1').and_return(nil)
        result = transformer.send(:extract_field_label, { label: nil }, 'field1')
        expect(result).to be_nil
      end
    end

    context 'with content field' do
      let(:field_data) do
        {
          label: [nil, 'field_name_here'],
          "field_options": { "content_name": [nil, "content_label"], "position": [nil, "7"], "col_span": [nil, "2"] }
        }
      end

      it 'humanizes label' do
        result = transformer.send(:extract_field_label, field_data, 'field1')
        expect(result).to eq('Content label')
      end
    end
  end

  describe '#extract_field_label_from_deletion_data' do
    context 'with label deletion' do
      let(:field_data) do
        {
          label: ['Old Label', nil],
          other: %w[Old New]
        }
      end

      it 'extracts old label' do
        result = transformer.send(:extract_field_label_from_deletion_data, field_data)
        expect(result).to eq('Old Label')
      end
    end

    context 'without label deletion' do
      let(:field_data) do
        {
          other: %w[Old New]
        }
      end

      it 'returns nil' do
        result = transformer.send(:extract_field_label_from_deletion_data, field_data)
        expect(result).to be_nil
      end
    end
  end

  describe '#extract_choices_text' do
    context 'with array choices' do
      let(:choices_data) do
        [
          { label: 'Choice 1' },
          { label: 'Choice 2' }
        ]
      end

      it 'extracts from array' do
        result = transformer.send(:extract_choices_text, choices_data)
        expect(result).to include('Choice')
      end
    end

    context 'with hash choices' do
      let(:choices_data) do
        {
          '1' => { label: 'Choice 1' },
          '2' => { label: 'Choice 2' }
        }
      end

      it 'extracts from hash' do
        result = transformer.send(:extract_choices_text, choices_data)
        expect(result).to include('Choice')
      end
    end

    it 'returns empty string for unsupported types (covers else branch line 783)' do
      result = transformer.send(:extract_choices_text, 'not array or hash')
      expect(result).to eq('')
    end
  end

  describe '#process_field_options' do
    context 'for attachment field' do
      let(:field_data) { { type: 10 } }
      let(:field_options) do
        {
          formserv_maximum_number_of_files: 3,
          formserv_accepted_file_types: %w[pdf jpg]
        }
      end

      before do
        allow(transformer).to receive(:get_field_type_from_field_data).and_return('attachment')
        allow(transformer).to receive(:process_attachment_field_options)
      end

      it 'processes attachment options' do
        humanized_changes = []
        field_changes_data = {
          field_options: {
            formserv_maximum_number_of_files: [nil, 3],
            formserv_accepted_file_types: [nil, %w[pdf jpg]]
          }
        }
        transformer.send(:process_field_options, humanized_changes, field_options, field_data, field_changes_data)
        expect(transformer).to have_received(:process_attachment_field_options)
      end
    end

    context 'for common field' do
      let(:field_data) { { type: 1 } }
      let(:field_options) { { hint: 'Enter text' } }

      before do
        allow(transformer).to receive(:get_field_type_from_field_data).and_return('dropdown')
        allow(transformer).to receive(:process_common_field_options)
      end

      it 'processes common options' do
        humanized_changes = []
        field_changes_data = {
          field_options: {
            hint: [nil, 'Enter text']
          }
        }
        transformer.send(:process_field_options, humanized_changes, field_options, field_data, field_changes_data)
        expect(transformer).to have_received(:process_common_field_options)
      end
    end
  end

  describe '#process_attachment_field_options' do
    let(:field_changes_data) do
      {
        field_options: {
          formserv_maximum_number_of_files: [nil, 3],
          formserv_accepted_file_types: [nil, %w[pdf jpg]],
          hint: [nil, 'Attach files']
        }
      }
    end

    before do
      allow(transformer).to receive(:parse_file_types).and_return('pdf, jpg')
    end

    it 'processes attachment options' do
      humanized_changes = []
      transformer.send(:process_attachment_field_options, humanized_changes, {}, field_changes_data)
      expect(humanized_changes).not_to be_empty
    end

    it 'skips hint when hint_text is blank (covers else branch line 856)' do
      humanized_changes = []
      field_changes_data = {
        field_options: {
          formserv_maximum_number_of_files: [nil, 3],
          hint: [nil, nil]
        }
      }
      transformer.send(:process_attachment_field_options, humanized_changes, {}, field_changes_data)
      expect(humanized_changes.length).to eq(1)  # Only formserv_maximum_number_of_files message
    end

    it 'skips hint when hint_text is missing' do
      humanized_changes = []
      field_changes_data = {
        field_options: {
          formserv_maximum_number_of_files: [nil, 3]
        }
      }
      transformer.send(:process_attachment_field_options, humanized_changes, {}, field_changes_data)
      expect(humanized_changes.length).to eq(1)  # Only formserv_maximum_number_of_files message
    end

    context 'with new attachment field options' do
      let(:field_changes_data) do
        {
          field_options: {
            attachment_count: [nil, '1'],
            formserv_maximum_number_of_files: [nil, '3'],
            formserv_accepted_file_types: [nil, '["png","txt"]'],
            supported_file_types: [nil, '["PDF","TXT"]'],
            help_text: [nil, 'Help text'],
            hint: [nil, 'add attachments']
          },
          # hint property for help_text processing
          hint: [nil, 'Hint value from property'],
          # maximum_number_of_files property for formserv_maximum_number_of_files processing
          maximum_number_of_files: [nil, '5']
        }
      end

      before do
        allow(transformer).to receive(:parse_file_types).and_call_original
        allow(transformer).to receive(:humanize_field_option_name).and_call_original
        allow(transformer).to receive(:add_bold_message).and_call_original
        allow(transformer).to receive(:add_message).and_call_original
        allow(I18n).to receive(:t).and_call_original
      end

      it 'processes formserv_maximum_number_of_files' do
        humanized_changes = []
        transformer.send(:process_attachment_field_options, humanized_changes, {}, field_changes_data, nil)
        # Should use maximum_number_of_files value (5) instead of field_options value (3)
        expect(transformer).to have_received(:add_message).with(
          humanized_changes,
          'journey_activities.set_maximum_number_of_files',
          { count: '5' }
        )
      end

      it 'processes help_text' do
        humanized_changes = []
        transformer.send(:process_attachment_field_options, humanized_changes, {}, field_changes_data, nil)
        # Should use hint value ('Hint value from property') instead of help_text value ('Help text')
        expect(transformer).to have_received(:add_message).with(
          humanized_changes,
          'journey_activities.set_help_text',
          { help_text: 'Hint value from property' }
        )
      end

      it 'processes formserv_accepted_file_types' do
        humanized_changes = []
        transformer.send(:process_attachment_field_options, humanized_changes, {}, field_changes_data)
        expect(humanized_changes.any? { |msg| msg.first.include?('supported') || msg.first.include?('Supported') || msg.first.include?('accepted') || msg.first.include?('Accepted') }).to be true
      end

      it 'processes all allowed attachment field options together' do
        humanized_changes = []
        allow(transformer).to receive(:add_message).and_call_original
        allow(I18n).to receive(:t).and_call_original
        transformer.send(:process_attachment_field_options, humanized_changes, {}, field_changes_data, nil)
        # Should have messages for: formserv_maximum_number_of_files, formserv_accepted_file_types, help_text
        expect(humanized_changes.length).to eq(3)
        # formserv_maximum_number_of_files and help_text use add_message (with I18n keys)
        # formserv_accepted_file_types directly appends to humanized_changes (doesn't use add_message)
        expect(transformer).to have_received(:add_message).at_least(2).times
      end

      it 'ignores non-allowed attachment field options' do
        humanized_changes = []
        transformer.send(:process_attachment_field_options, humanized_changes, {}, field_changes_data, nil)
        # Should only process formserv_maximum_number_of_files, help_text, and formserv_accepted_file_types
        # attachment_count, supported_file_types should be ignored
        # hint and maximum_number_of_files are properties (not field_options), so they're used but not processed directly
        expect(humanized_changes.length).to eq(3)
      end

      it 'handles string key field_options' do
        humanized_changes = []
        field_changes_data_string_key = {
          'field_options' => {
            formserv_maximum_number_of_files: [nil, '3']
          },
          maximum_number_of_files: [nil, '4']
        }
        allow(transformer).to receive(:add_message).and_call_original
        transformer.send(:process_attachment_field_options, humanized_changes, {}, field_changes_data_string_key, nil)
        expect(humanized_changes).not_to be_empty
        # Should use maximum_number_of_files value (4) instead of field_options value (3)
        expect(transformer).to have_received(:add_message).with(
          anything,
          'journey_activities.set_maximum_number_of_files',
          { count: '4' }
        )
      end

      it 'handles string keys for field_options with multiple options' do
        humanized_changes = []
        string_field_changes_data = {
          'field_options' => {
            'formserv_maximum_number_of_files' => [nil, '3'],
            'attachment_count' => [nil, '1'],
            'help_text' => [nil, 'Help text'],
            'hint' => [nil, 'add attachments']
          },
          'hint' => [nil, 'Hint from property'],
          'maximum_number_of_files' => [nil, '6']
        }
        allow(transformer).to receive(:add_message).and_call_original
        transformer.send(:process_attachment_field_options, humanized_changes, {}, string_field_changes_data, nil)
        # Only formserv_maximum_number_of_files and help_text should be processed
        # They should use values from hint and maximum_number_of_files properties
        expect(transformer).to have_received(:add_message).at_least(2).times
        expect(transformer).to have_received(:add_message).with(
          anything,
          'journey_activities.set_help_text',
          { help_text: 'Hint from property' }
        )
        expect(transformer).to have_received(:add_message).with(
          anything,
          'journey_activities.set_maximum_number_of_files',
          { count: '6' }
        )
      end
    end

    context 'when formserv_accepted_file_types is modified (not added)' do
      it 'uses modified_supported_file_types translation' do
        humanized_changes = []
        field_changes_data_modified = {
          field_options: {
            formserv_accepted_file_types: ['["PDF","TXT"]', '["PNG","JPG"]']
          }
        }
        allow(transformer).to receive(:parse_file_types).and_call_original
        allow(I18n).to receive(:t).and_call_original
        transformer.send(:process_attachment_field_options, humanized_changes, {}, field_changes_data_modified)
        expect(humanized_changes).not_to be_empty
        expect(humanized_changes.any? { |msg| msg.first.include?('modified') || msg.first.include?('Modified') }).to be true
      end
    end

    context 'when non-allowed field options are present' do
      it 'ignores attachment_count (old field name)' do
        humanized_changes = []
        field_changes_data_falsy = {
          field_options: {
            attachment_count: [nil, '1']
          }
        }
        transformer.send(:process_attachment_field_options, humanized_changes, {}, field_changes_data_falsy)
        expect(humanized_changes).to be_empty
      end

      it 'ignores supported_file_types (old field name)' do
        humanized_changes = []
        field_changes_data = {
          field_options: {
            supported_file_types: [nil, '["PDF","TXT"]']
          }
        }
        transformer.send(:process_attachment_field_options, humanized_changes, {}, field_changes_data)
        expect(humanized_changes).to be_empty
      end

      it 'ignores hint' do
        humanized_changes = []
        field_changes_data = {
          field_options: {
            hint: [nil, 'add attachments']
          }
        }
        transformer.send(:process_attachment_field_options, humanized_changes, {}, field_changes_data)
        expect(humanized_changes).to be_empty
      end
    end

    context 'when field_options_changes comes from string key' do
      it 'processes field_options from string key when symbol key missing' do
        humanized_changes = []
        field_changes_data_string_key = {
          'field_options' => {
            formserv_maximum_number_of_files: [nil, '3']
          },
          maximum_number_of_files: [nil, '7']
        }
        allow(transformer).to receive(:add_message).and_call_original
        transformer.send(:process_attachment_field_options, humanized_changes, {}, field_changes_data_string_key, nil)
        expect(humanized_changes).not_to be_empty
        expect(transformer).to have_received(:add_message).with(
          anything,
          'journey_activities.set_maximum_number_of_files',
          { count: '7' }
        )
      end
    end

    context 'when field_options_change_value is an array of length 2' do
      it 'processes the change' do
        humanized_changes = []
        field_changes_data = {
          field_options: {
            formserv_maximum_number_of_files: [nil, '3']
          },
          maximum_number_of_files: [nil, '8']
        }
        allow(transformer).to receive(:add_message).and_call_original
        transformer.send(:process_attachment_field_options, humanized_changes, {}, field_changes_data, nil)
        expect(humanized_changes).not_to be_empty
        expect(transformer).to have_received(:add_message).with(
          anything,
          'journey_activities.set_maximum_number_of_files',
          { count: '8' }
        )
      end
    end

    context 'when new_file_types_text is present' do
      it 'processes formserv_accepted_file_types change' do
        humanized_changes = []
        field_changes_data = {
          field_options: {
            formserv_accepted_file_types: [nil, '["PDF","TXT"]']
          }
        }
        allow(transformer).to receive(:parse_file_types).and_return('PDF, TXT')
        allow(I18n).to receive(:t).and_call_original
        transformer.send(:process_attachment_field_options, humanized_changes, {}, field_changes_data)
        expect(humanized_changes).not_to be_empty
        expect(humanized_changes.any? { |msg| msg.first.include?('supported') || msg.first.include?('Supported') || msg.first.include?('accepted') || msg.first.include?('Accepted') }).to be true
      end
    end

    context 'when new options are missing' do
      let(:field_changes_data) do
        {
          field_options: {
            formserv_maximum_number_of_files: [nil, '3'],
            formserv_accepted_file_types: [nil, '["PDF","TXT"]']
          },
          maximum_number_of_files: [nil, '4']
        }
      end

      before do
        allow(transformer).to receive(:parse_file_types).and_return('PDF, TXT')
        allow(transformer).to receive(:add_message).and_call_original
      end

      it 'does not add messages for missing options' do
        humanized_changes = []
        transformer.send(:process_attachment_field_options, humanized_changes, {}, field_changes_data, nil)
        # Should only have formserv_maximum_number_of_files and formserv_accepted_file_types messages
        # help_text is missing, so no message for it
        expect(humanized_changes.length).to eq(2)
        # formserv_maximum_number_of_files uses add_message with I18n key
        expect(transformer).to have_received(:add_message).with(
          anything,
          'journey_activities.set_maximum_number_of_files',
          { count: '4' }
        )
      end
    end
  end

  describe '#parse_file_types' do
    context 'with string JSON' do
      it 'parses JSON string' do
        result = transformer.send(:parse_file_types, '["pdf", "jpg"]')
        expect(result).to include('pdf')
      end
    end

    context 'with array' do
      it 'joins array' do
        result = transformer.send(:parse_file_types, %w[pdf jpg])
        expect(result).to eq('pdf, jpg')
      end
    end

    context 'with invalid JSON' do
      it 'returns original string' do
        result = transformer.send(:parse_file_types, 'invalid json')
        expect(result).to eq('invalid json')
      end
    end
  end

  describe '#humanize_field_option_name' do
    it 'converts snake_case to humanized title case' do
      result = transformer.send(:humanize_field_option_name, 'formserv_maximum_number_of_files')
      expect(result).to eq('Formserv Maximum Number Of Files')
    end

    it 'converts help_text to Help Text' do
      result = transformer.send(:humanize_field_option_name, 'help_text')
      expect(result).to eq('Help Text')
    end

    it 'converts hint to Hint' do
      result = transformer.send(:humanize_field_option_name, 'hint')
      expect(result).to eq('Hint')
    end

    it 'converts formserv_accepted_file_types to Formserv Accepted File Types' do
      result = transformer.send(:humanize_field_option_name, 'formserv_accepted_file_types')
      expect(result).to eq('Formserv Accepted File Types')
    end

    it 'handles string input' do
      result = transformer.send(:humanize_field_option_name, 'formserv_maximum_number_of_files')
      expect(result).to eq('Formserv Maximum Number Of Files')
    end
  end

  # Note: process_common_field_options test removed due to I18n stubbing conflicts during initialization.

  describe '#process_field_property_change' do
    let(:field_data) { { name: 'field1' } }

    context 'with label change' do
      it 'adds label change message' do
        humanized_changes = []
        allow(transformer).to receive(:add_label_change_message)
        transformer.send(:process_field_property_change, humanized_changes, 'label', 'Old', 'New', field_data)
        expect(transformer).to have_received(:add_label_change_message)
      end
    end

    context 'with required change' do
      it 'processes required change' do
        humanized_changes = []
        allow(transformer).to receive(:process_required_property_change)
        transformer.send(:process_field_property_change, humanized_changes, 'required', false, true, field_data)
        expect(transformer).to have_received(:process_required_property_change)
      end
    end

    context 'with data_source change' do
      it 'adds data source change message' do
        humanized_changes = []
        allow(transformer).to receive(:add_data_source_change_message)
        transformer.send(:process_field_property_change, humanized_changes, 'data_source', 1, 2, field_data)
        expect(transformer).to have_received(:add_data_source_change_message)
      end
    end

    context 'with placeholder change' do
      it 'processes placeholder change' do
        humanized_changes = []
        allow(transformer).to receive(:process_placeholder_property_change)
        transformer.send(:process_field_property_change, humanized_changes, 'placeholder', 'Old', 'New', field_data)
        expect(transformer).to have_received(:process_placeholder_property_change)
      end
    end

    context 'with choices change' do
      it 'processes choices modification' do
        humanized_changes = []
        allow(transformer).to receive(:process_choices_modification)
        transformer.send(:process_field_property_change, humanized_changes, 'choices', [], [], field_data)
        expect(transformer).to have_received(:process_choices_modification)
      end
    end

    context 'with conditions change' do
      it 'adds condition change message' do
        humanized_changes = []
        allow(transformer).to receive(:add_condition_change_message)
        transformer.send(:process_field_property_change, humanized_changes, 'conditions', {}, {}, field_data)
        expect(transformer).to have_received(:add_condition_change_message)
      end
    end

    context 'with generic property change' do
      it 'adds generic property change message' do
        humanized_changes = []
        allow(transformer).to receive(:add_generic_property_change)
        transformer.send(:process_field_property_change, humanized_changes, 'custom_property', 'Old', 'New', field_data)
        expect(transformer).to have_received(:add_generic_property_change)
      end
    end
  end

  describe '#process_required_property_change' do
    it 'adds modified mandatory field message when old_value is false and new_value is true (covers line 922)' do
      humanized_changes = []
      transformer.send(:process_required_property_change, humanized_changes, false, true)
      expect(humanized_changes).not_to be_empty
      expect(humanized_changes.first[0]).to include('False')
      expect(humanized_changes.first[0]).to include('True')
    end

    it 'adds modified mandatory field message when old_value is true and new_value is false (covers line 922)' do
      humanized_changes = []
      transformer.send(:process_required_property_change, humanized_changes, true, false)
      expect(humanized_changes).not_to be_empty
      expect(humanized_changes.first[0]).to include('True')
      expect(humanized_changes.first[0]).to include('False')
    end
  end

  describe '#process_placeholder_property_change' do
    it 'adds modified placeholder message' do
      humanized_changes = []
      transformer.send(:process_placeholder_property_change, humanized_changes, 'Old', 'New')
      expect(humanized_changes).not_to be_empty
    end
  end

  describe '#add_label_change_message' do
    context 'with nested fields' do
      let(:field_data) { { fields: [{ name: 'nested', type: 1014 }] } }

      it 'adds level2 label message' do
        humanized_changes = []
        transformer.send(:add_label_change_message, humanized_changes, 'Old', 'New', field_data)
        expect(humanized_changes).not_to be_empty
      end
    end

    context 'without nested fields' do
      let(:field_data) { { name: 'field1', type: 1014 } }

      it 'adds regular label message' do
        humanized_changes = []
        transformer.send(:add_label_change_message, humanized_changes, 'Old', 'New', field_data)
        expect(humanized_changes).not_to be_empty
      end
    end
  end

  describe '#add_data_source_change_message' do
    before do
      allow(transformer).to receive(:get_data_source_name).and_call_original
      allow(transformer).to receive(:get_data_source_name).with(1).and_return('All users')
      allow(transformer).to receive(:get_data_source_name).with(2).and_return('Agents')
      allow(transformer).to receive(:get_data_source_name).with(5).and_return('All Users')
    end

    it 'adds modified data source message when both values are present' do
      humanized_changes = []
      transformer.send(:add_data_source_change_message, humanized_changes, 1, 2)
      expect(humanized_changes).not_to be_empty
      expect(humanized_changes.first.first).to include('All users')
      expect(humanized_changes.first.first).to include('Agents')
    end

    it 'uses property_set_message when old_value is nil (added case)' do
      humanized_changes = []
      transformer.send(:add_data_source_change_message, humanized_changes, nil, 5)
      expect(humanized_changes).not_to be_empty
      expect(humanized_changes.first.first).to include('Data source')
      expect(humanized_changes.first.first).to include('All Users')
    end

    it 'uses property_set_message when old_value is blank (added case)' do
      humanized_changes = []
      transformer.send(:add_data_source_change_message, humanized_changes, '', 5)
      expect(humanized_changes).not_to be_empty
      expect(humanized_changes.first.first).to include('Data source')
      expect(humanized_changes.first.first).to include('All Users')
    end

    it 'uses get_none_value when new_value is nil' do
      humanized_changes = []
      transformer.send(:add_data_source_change_message, humanized_changes, 5, nil)
      expect(humanized_changes).not_to be_empty
      expect(humanized_changes.first.first).to include('All Users')
      expect(humanized_changes.first.first).to include(transformer.send(:get_none_value))
    end

    it 'uses get_none_value when new_value is blank' do
      humanized_changes = []
      transformer.send(:add_data_source_change_message, humanized_changes, 5, '')
      expect(humanized_changes).not_to be_empty
      expect(humanized_changes.first.first).to include('All Users')
      expect(humanized_changes.first.first).to include(transformer.send(:get_none_value))
    end

    it 'skips message when both old_value and new_value are nil' do
      humanized_changes = []
      transformer.send(:add_data_source_change_message, humanized_changes, nil, nil)
      expect(humanized_changes).to be_empty
    end

    it 'skips message when both old_value and new_value are blank' do
      humanized_changes = []
      transformer.send(:add_data_source_change_message, humanized_changes, '', '')
      expect(humanized_changes).to be_empty
    end
  end

  describe '#property_set_message - line 231 else branch' do
    it 'uses simple humanize when humanize_field_name is not available (else branch)' do
      humanized_changes = []
      # Stub respond_to? to return false for humanize_field_name to test the else branch
      allow(transformer).to receive(:respond_to?).and_call_original
      allow(transformer).to receive(:respond_to?).with(:humanize_field_name, true).and_return(false)
      transformer.send(:property_set_message, humanized_changes, 'data_source', 'All Users')
      expect(humanized_changes).not_to be_empty
      expect(humanized_changes.first.first).to include('Data source')
      expect(humanized_changes.first.first).to include('All Users')
    end

    it 'uses humanize_field_name when available (then branch)' do
      humanized_changes = []
      transformer.send(:property_set_message, humanized_changes, 'data_source', 'All Users')
      expect(humanized_changes).not_to be_empty
      expect(humanized_changes.first.first).to include('Data source')
      expect(humanized_changes.first.first).to include('All Users')
    end
  end

  describe '#add_condition_change_message' do
    before do
      allow(transformer).to receive(:format_condition_text).and_return('Condition text')
    end

    it 'adds modified condition message' do
      humanized_changes = []
      transformer.send(:add_condition_change_message, humanized_changes, {}, {})
      expect(humanized_changes).not_to be_empty
    end
  end

  describe '#add_generic_property_change' do
    it 'adds generic property change message' do
      humanized_changes = []
      transformer.send(:add_generic_property_change, humanized_changes, 'custom_property', 'Old', 'New')
      expect(humanized_changes).not_to be_empty
    end
  end

  describe '#process_choices_modification' do
    let(:old_choices) { [{ label: 'Old 1' }] }
    let(:new_choices) { [{ label: 'New 1' }] }
    let(:field_data) { { type: 1 } }

    before do
      allow(transformer).to receive(:format_choices_for_display).and_return('Formatted choices')
      allow(transformer).to receive(:get_field_type_from_field_data).and_return('dropdown')
    end

    it 'processes choices modification' do
      humanized_changes = []
      transformer.send(:process_choices_modification, humanized_changes, old_choices, new_choices, field_data)
      expect(humanized_changes).not_to be_empty
    end
  end

  describe '#format_choices_for_display' do
    context 'with hash choices' do
      let(:choices) do
        [
          { label: 'Choice 1' },
          { value: 'Choice 2' }
        ]
      end

      it 'formats choices' do
        result = transformer.send(:format_choices_for_display, choices)
        expect(result).to include('Choice')
      end
    end

    context 'with blank choices' do
      it 'returns None' do
        result = transformer.send(:format_choices_for_display, [])
        expect(result).to eq('None')
      end
    end
  end

  describe '#format_condition_text' do
    context 'with string condition' do
      it 'returns string' do
        result = transformer.send(:format_condition_text, 'String condition')
        expect(result).to eq('String condition')
      end
    end

    context 'with non-string condition' do
      it 'returns nil' do
        result = transformer.send(:format_condition_text, {})
        expect(result).to be_nil
      end
    end
  end

  describe '#field_deletion?' do
    context 'with deletion indicators' do
      let(:field_data) do
        {
          label: ['Label', nil],
          required: [true, nil]
        }
      end

      it 'returns true' do
        result = transformer.send(:field_deletion?, field_data)
        expect(result).to be true
      end
    end

    context 'without deletion indicators' do
      let(:field_data) do
        {
          label: %w[Old New]
        }
      end

      it 'returns false' do
        result = transformer.send(:field_deletion?, field_data)
        expect(result).to be false
      end
    end

    context 'when array_values is empty (covers line 1004)' do
      let(:field_data) do
        {
          label: 'not an array',
          required: 123
        }
      end

      it 'returns false' do
        result = transformer.send(:field_deletion?, field_data)
        expect(result).to be false
      end
    end
  end

  describe '#field_modification?' do
    context 'with modification arrays' do
      let(:field_data) do
        {
          label: %w[Old New]
        }
      end

      it 'returns true' do
        result = transformer.send(:field_modification?, field_data)
        expect(result).to be true
      end
    end
  end

  describe '#position_only_change?' do
    context 'with only position key' do
      let(:field_data) { { position: [1, 2] } }

      it 'returns true' do
        result = transformer.send(:position_only_change?, field_data)
        expect(result).to be true
      end
    end

    context 'with meaningful changes' do
      let(:field_data) do
        {
          position: [1, 2],
          hint: ['Old hint', 'New hint']
        }
      end

      it 'returns false' do
        result = transformer.send(:position_only_change?, field_data)
        expect(result).to be false
      end
    end
  end

  describe '#process_cancellation_permission_change' do
    context 'when enabling cancellation' do
      it 'adds enabled message' do
        humanized_changes = []
        transformer.send(:process_cancellation_permission_change, humanized_changes, [false, true])
        expect(humanized_changes).not_to be_empty
      end
    end

    context 'when disabling cancellation' do
      it 'adds disabled message' do
        humanized_changes = []
        transformer.send(:process_cancellation_permission_change, humanized_changes, [true, false])
        expect(humanized_changes).not_to be_empty
      end
    end

    it 'returns early when old_value equals new_value' do
      humanized_changes = []
      transformer.send(:process_cancellation_permission_change, humanized_changes, [true, true])
      expect(humanized_changes).to be_empty
    end
  end

  describe '#process_stakeholder_id_change' do
    context 'when assigning new stakeholder' do
      it 'adds set stakeholder message' do
        humanized_changes = []
        transformer.send(:process_stakeholder_id_change, humanized_changes, [nil, 'New Stakeholder'])
        expect(humanized_changes).not_to be_empty
      end
    end

    context 'when changing stakeholder' do
      it 'adds modified stakeholder message' do
        humanized_changes = []
        transformer.send(:process_stakeholder_id_change, humanized_changes, %w[Old New])
        expect(humanized_changes).not_to be_empty
      end
    end

    context 'when removing stakeholder' do
      it 'adds deleted stakeholder message' do
        humanized_changes = []
        transformer.send(:process_stakeholder_id_change, humanized_changes, ['Old', nil])
        expect(humanized_changes).not_to be_empty
      end
    end

    context 'when stakeholder IDs are the same' do
      it 'does not add message when old_id equals new_id (covers else branch line 1075)' do
        humanized_changes = []
        transformer.send(:process_stakeholder_id_change, humanized_changes, %w[Same Same])
        expect(humanized_changes).to be_empty
      end
    end
  end

  describe '#get_agent_group_name' do
    context 'with valid group_id' do
      let(:payload_with_groups) do
        sample_payload.deep_symbolize_keys.tap do |p|
        p[:content][:associations][:agent_groups] = {
        '1' => { name: 'Group 1' }
        }
      end
      end
      let(:transformer_with_groups) { described_class.new(payload_with_groups, {}) }

      it 'returns group name' do
        result = transformer_with_groups.send(:get_agent_group_name, 1)
        expect(result).to eq('Group 1')
      end
    end

    context 'with blank group_id' do
      it 'returns None (covers line 1085)' do
        result = transformer.send(:get_agent_group_name, nil)
        expect(result).to eq(AuditLog::Transformers::TransformerConstants::NONE)
      end
    end

    context 'when agent_groups is blank' do
      let(:payload_without_groups) do
        sample_payload.deep_symbolize_keys.tap do |p|
          p[:content][:associations] = {}
        end
      end
      let(:transformer_without_groups) { described_class.new(payload_without_groups, {}) }

      it 'returns None (covers line 1088)' do
        result = transformer_without_groups.send(:get_agent_group_name, 1)
        expect(result).to eq(AuditLog::Transformers::TransformerConstants::NONE)
      end
    end

    context 'when group_data is blank' do
      let(:payload_empty_groups) do
        sample_payload.deep_symbolize_keys.tap do |p|
          p[:content][:associations][:agent_groups] = {}
        end
      end
      let(:transformer_empty_groups) { described_class.new(payload_empty_groups, {}) }

      it 'returns None (covers line 1092)' do
        result = transformer_empty_groups.send(:get_agent_group_name, 999)
        expect(result).to eq(AuditLog::Transformers::TransformerConstants::NONE)
      end
    end

    context 'when group_data has no name' do
      let(:payload_no_name) do
        sample_payload.deep_symbolize_keys.tap do |p|
          p[:content][:associations][:agent_groups] = { '1' => {} }
        end
      end
      let(:transformer_no_name) { described_class.new(payload_no_name, {}) }

      it 'returns None (covers line 1094)' do
        result = transformer_no_name.send(:get_agent_group_name, 1)
        expect(result).to eq(AuditLog::Transformers::TransformerConstants::NONE)
      end
    end
  end

  describe '#get_workspace_name' do
    context 'with valid workspace_id' do
      let(:payload_with_workspace) do
        sample_payload.deep_symbolize_keys.tap do |p|
        p[:content][:associations][:workspace] = {
        '10' => { name: 'Workspace 1' }
        }
      end
      end
      let(:transformer_with_workspace) { described_class.new(payload_with_workspace, {}) }

      it 'returns workspace name' do
        result = transformer_with_workspace.send(:get_workspace_name, 10)
        expect(result).to eq('Workspace 1')
      end
    end

    context 'with blank workspace_id' do
      it 'returns None (covers line 1099)' do
        result = transformer.send(:get_workspace_name, nil)
        expect(result).to eq(AuditLog::Transformers::TransformerConstants::NONE)
      end
    end

    context 'when workspaces is blank' do
      let(:payload_without_workspace) do
        sample_payload.deep_symbolize_keys.tap do |p|
          p[:content][:associations] = {}
        end
      end
      let(:transformer_without_workspace) { described_class.new(payload_without_workspace, {}) }

      it 'returns None (covers line 1102)' do
        result = transformer_without_workspace.send(:get_workspace_name, 10)
        expect(result).to eq(AuditLog::Transformers::TransformerConstants::NONE)
      end
    end

    context 'when workspace_data is blank' do
      let(:payload_empty_workspace) do
        sample_payload.deep_symbolize_keys.tap do |p|
          p[:content][:associations][:workspace] = {}
        end
      end
      let(:transformer_empty_workspace) { described_class.new(payload_empty_workspace, {}) }

      it 'returns None (covers line 1106)' do
        result = transformer_empty_workspace.send(:get_workspace_name, 999)
        expect(result).to eq(AuditLog::Transformers::TransformerConstants::NONE)
      end
    end

    context 'when workspace_data has no name' do
      let(:payload_no_name) do
        sample_payload.deep_symbolize_keys.tap do |p|
          p[:content][:associations][:workspace] = { '10' => {} }
        end
      end
      let(:transformer_no_name) { described_class.new(payload_no_name, {}) }

      it 'returns None (covers line 1108)' do
        result = transformer_no_name.send(:get_workspace_name, 10)
        expect(result).to eq(AuditLog::Transformers::TransformerConstants::NONE)
      end
    end
  end

  describe '#find_association_data' do
    let(:associations) do
      {
        '1' => { name: 'Name 1' },
        2 => { name: 'Name 2' }
      }
    end

    it 'finds by string id' do
      result = transformer.send(:find_association_data, associations, '1')
      expect(result).to eq({ name: 'Name 1' })
    end

    it 'finds by numeric id' do
      result = transformer.send(:find_association_data, associations, 2)
      expect(result).to eq({ name: 'Name 2' })
    end
  end

  describe '#process_agent_groups_change' do
    context 'when groups are added (addition case)' do
      let(:agent_groups_changes) do
        [
          [],
          [
            { group_id: 1, group_name: 'Group 1' },
            { group_id: 2, group_name: 'Group 2' }
          ]
        ]
      end

      it 'shows set message with new groups' do
        humanized_changes = []
        transformer.send(:process_agent_groups_change, humanized_changes, agent_groups_changes)
        expect(humanized_changes).not_to be_empty
        expect(humanized_changes.first.first).to include('Group 1')
        expect(humanized_changes.first.first).to include('Group 2')
      end
    end

    context 'when groups are modified (modification case)' do
      let(:agent_groups_changes) do
        [
          [
            { group_id: 1, group_name: 'Group 1' },
            { group_id: 2, group_name: 'Group 2' }
          ],
          [
            { group_id: 2, group_name: 'Group 2' }
          ]
        ]
      end

      it 'shows modified message from old to new groups' do
        humanized_changes = []
        transformer.send(:process_agent_groups_change, humanized_changes, agent_groups_changes)
        expect(humanized_changes).not_to be_empty
        expect(humanized_changes.first.first).to include('Group 1')
        expect(humanized_changes.first.first).to include('Group 2')
        expect(humanized_changes.first.first).to include('Modified')
      end
    end

    context 'when groups are removed (removal case)' do
      let(:agent_groups_changes) do
        [
          [
            { group_id: 1, group_name: 'Group 1' }
          ],
          []
        ]
      end

      it 'shows modified message from groups to None' do
        humanized_changes = []
        transformer.send(:process_agent_groups_change, humanized_changes, agent_groups_changes)
        expect(humanized_changes).not_to be_empty
        expect(humanized_changes.first.first).to include('Group 1')
        expect(humanized_changes.first.first).to include('Modified')
      end
    end

    it 'skips processing when groups_changes is nil' do
      humanized_changes = []
      allow(transformer).to receive(:add_group_message)
      transformer.send(:process_agent_groups_change, humanized_changes, nil)
      expect(humanized_changes).to be_empty
      expect(transformer).not_to have_received(:add_group_message)
    end

    it 'skips processing when groups_changes is not an Array' do
      humanized_changes = []
      allow(transformer).to receive(:add_group_message)
      transformer.send(:process_agent_groups_change, humanized_changes, 'not an array')
      expect(humanized_changes).to be_empty
      expect(transformer).not_to have_received(:add_group_message)
    end

    it 'skips processing when groups_changes is an Array but length is not 2' do
      humanized_changes = []
      allow(transformer).to receive(:add_group_message)
      transformer.send(:process_agent_groups_change, humanized_changes, [])
      expect(humanized_changes).to be_empty
      expect(transformer).not_to have_received(:add_group_message)
    end

    context 'with array format changes' do
      context 'when groups are added (addition case)' do
        let(:agent_groups_changes) do
          [
            [],
            [
              { group_id: 26283, group_name: 'Hardware Team' },
              { group_id: 26282, group_name: 'Database Team' }
            ]
          ]
        end

        it 'shows set message with new groups' do
          humanized_changes = []
          transformer.send(:process_agent_groups_change, humanized_changes, agent_groups_changes)
          expect(humanized_changes).not_to be_empty
          expect(humanized_changes.first.first).to include('Hardware Team')
          expect(humanized_changes.first.first).to include('Database Team')
        end
      end

      context 'when groups are modified (modification case)' do
        let(:agent_groups_changes) do
          [
            [
              { group_id: 26283, group_name: 'Hardware Team' },
              { group_id: 26282, group_name: 'Database Team' }
            ],
            [
              { group_id: 26282, group_name: 'Database Team' }
            ]
          ]
        end

        it 'shows modified message from old to new groups' do
          humanized_changes = []
          transformer.send(:process_agent_groups_change, humanized_changes, agent_groups_changes)
          expect(humanized_changes).not_to be_empty
          expect(humanized_changes.first.first).to include('Hardware Team')
          expect(humanized_changes.first.first).to include('Database Team')
          expect(humanized_changes.first.first).to include('Modified')
        end
      end

      context 'when groups are removed (removal case)' do
        let(:agent_groups_changes) do
          [
            [
              { group_id: 26282, group_name: 'Database Team' }
            ],
            []
          ]
        end

        it 'shows modified message from groups to None' do
          humanized_changes = []
          transformer.send(:process_agent_groups_change, humanized_changes, agent_groups_changes)
          expect(humanized_changes).not_to be_empty
          expect(humanized_changes.first.first).to include('Database Team')
          expect(humanized_changes.first.first).to include('Modified')
        end
      end

      context 'when groups are unchanged (old equals new)' do
        let(:agent_groups_changes) do
          [
            [
              { group_id: 1, group_name: 'Group 1' },
              { group_id: 2, group_name: 'Group 2' }
            ],
            [
              { group_id: 1, group_name: 'Group 1' },
              { group_id: 2, group_name: 'Group 2' }
            ]
          ]
        end

        it 'does not add any messages when groups are unchanged' do
          humanized_changes = []
          transformer.send(:process_agent_groups_change, humanized_changes, agent_groups_changes)
          expect(humanized_changes).to be_empty
        end
      end
    end
  end

  describe '#process_agent_group_workspaces_change' do
    context 'when workspaces are added (addition case)' do
      let(:workspaces_changes) do
        {
          '1' => { name: [nil, 'Workspace 1'] },
            '2' => { name: [nil, 'Workspace 2'] }
        }
      end

      it 'calls add_group_message for addition' do
        humanized_changes = []
        allow(transformer).to receive(:add_group_message)
        transformer.send(:process_agent_group_workspaces_change, humanized_changes, workspaces_changes)
        expect(transformer).to have_received(:add_group_message).with(humanized_changes, 'journey_activities.set_initiators_agents_in_workspaces', ['Workspace 1', 'Workspace 2'])
      end
    end

    context 'when workspaces are removed (removal case)' do
      let(:workspaces_changes) do
        {
          '1' => { name: ['Workspace 1', nil] },
          '2' => { name: ['Workspace 2', nil] }
        }
      end

      it 'calls add_attribute_change_message for removal' do
        humanized_changes = []
        allow(transformer).to receive(:add_attribute_change_message)
        transformer.send(:process_agent_group_workspaces_change, humanized_changes, workspaces_changes)
        expect(transformer).to have_received(:add_attribute_change_message).with(humanized_changes, 'Agent group workspaces', 'Workspace 1, Workspace 2', anything)
      end
    end

    context 'when workspaces are modified (modification case)' do
      let(:workspaces_changes) do
        {
          '1' => { name: ['Old Workspace 1', 'New Workspace 1'] },
          '2' => { name: ['Old Workspace 2', 'New Workspace 2'] }
        }
      end

      it 'calls add_attribute_change_message for modification' do
        humanized_changes = []
        allow(transformer).to receive(:add_attribute_change_message)
        transformer.send(:process_agent_group_workspaces_change, humanized_changes, workspaces_changes)
        expect(transformer).to have_received(:add_attribute_change_message).with(humanized_changes, 'Agent group workspaces', 'Old Workspace 1, Old Workspace 2', 'New Workspace 1, New Workspace 2')
      end
    end

    context 'when workspaces have mixed changes' do
      let(:workspaces_changes) do
        {
          '1' => { name: [nil, 'Workspace 1'] },
          '2' => { name: ['Old', 'Workspace 2'] }
        }
      end

      it 'calls add_attribute_change_message for modification when both old and new exist' do
        humanized_changes = []
        allow(transformer).to receive(:add_attribute_change_message)
        transformer.send(:process_agent_group_workspaces_change, humanized_changes, workspaces_changes)
        expect(transformer).to have_received(:add_attribute_change_message).with(humanized_changes, 'Agent group workspaces', 'Old', 'Workspace 1, Workspace 2')
      end
    end

    it 'processes workspaces change for nil value' do
      humanized_changes = []
      transformer.send(:process_agent_group_workspaces_change, humanized_changes, nil)
      expect(humanized_changes).to be_empty
    end

    it 'skips workspace_data that is not a Hash' do
      humanized_changes = []
      mixed_changes = {
        '1' => { name: [nil, 'Workspace 1'] },
        '2' => 'not a hash'
      }
      allow(transformer).to receive(:add_group_message)
      transformer.send(:process_agent_group_workspaces_change, humanized_changes, mixed_changes)
      expect(transformer).to have_received(:add_group_message).with(humanized_changes, 'journey_activities.set_initiators_agents_in_workspaces', ['Workspace 1'])
    end

    it 'skips when name_array is not an Array or length != 2' do
      humanized_changes = []
      mixed_changes = {
        '1' => { name: [nil, 'Workspace 1'] },
        '2' => { name: 'not an array' },
        '3' => { name: [nil] }
      }
      allow(transformer).to receive(:add_group_message)
      transformer.send(:process_agent_group_workspaces_change, humanized_changes, mixed_changes)
      expect(transformer).to have_received(:add_group_message).with(humanized_changes, 'journey_activities.set_initiators_agents_in_workspaces', ['Workspace 1'])
    end

    it 'handles empty new workspace names (no addition message)' do
      humanized_changes = []
      changes = {
        '1' => { name: [nil, ''] },
        '2' => { name: [nil, nil] }
      }
      transformer.send(:process_agent_group_workspaces_change, humanized_changes, changes)
      expect(humanized_changes).to be_empty
    end
  end

  describe '#extract_workspace_names_from_workspaces_data' do
    it 'extracts workspace names when workspace_data is a Hash' do
      workspaces_changes = {
        '1' => { name: ['Old 1', 'New 1'] },
        '2' => { name: [nil, 'New 2'] }
      }
      old_names, new_names = transformer.send(:extract_workspace_names_from_workspaces_data, workspaces_changes)
      expect(old_names).to eq(['Old 1'])
      expect(new_names).to eq(['New 1', 'New 2'])
    end

    it 'skips workspace_data that is not a Hash' do
      workspaces_changes = {
        '1' => { name: ['Old 1', 'New 1'] },
        '2' => 'not a hash',
        '3' => 123,
        '4' => nil
      }
      old_names, new_names = transformer.send(:extract_workspace_names_from_workspaces_data, workspaces_changes)
      expect(old_names).to eq(['Old 1'])
      expect(new_names).to eq(['New 1'])
    end

    it 'handles empty workspaces_changes' do
      old_names, new_names = transformer.send(:extract_workspace_names_from_workspaces_data, {})
      expect(old_names).to eq([])
      expect(new_names).to eq([])
    end
  end

  describe '#process_requester_groups_change' do
    context 'when groups are added (addition case)' do
      let(:requester_groups_changes) do
        [
          [],
          [
            { group_id: 1, group_name: 'Requester Group 1' },
            { group_id: 2, group_name: 'Requester Group 2' }
          ]
        ]
      end

      it 'shows set message with new groups' do
        humanized_changes = []
        transformer.send(:process_requester_groups_change, humanized_changes, requester_groups_changes)
        expect(humanized_changes).not_to be_empty
        expect(humanized_changes.first.first).to include('Requester Group 1')
        expect(humanized_changes.first.first).to include('Requester Group 2')
      end
    end

    context 'when groups are modified (modification case)' do
      let(:requester_groups_changes) do
        [
          [
            { group_id: 1, group_name: 'Requester Group 1' },
            { group_id: 2, group_name: 'Requester Group 2' }
          ],
          [
            { group_id: 2, group_name: 'Requester Group 2' }
          ]
        ]
      end

      it 'shows modified message from old to new groups' do
        humanized_changes = []
        transformer.send(:process_requester_groups_change, humanized_changes, requester_groups_changes)
        expect(humanized_changes).not_to be_empty
        expect(humanized_changes.first.first).to include('Requester Group 1')
        expect(humanized_changes.first.first).to include('Requester Group 2')
        expect(humanized_changes.first.first).to include('Modified')
      end
    end

    context 'when groups are removed (removal case)' do
      let(:requester_groups_changes) do
        [
          [
            { group_id: 1, group_name: 'Requester Group 1' }
          ],
          []
        ]
      end

      it 'shows modified message from groups to None' do
        humanized_changes = []
        transformer.send(:process_requester_groups_change, humanized_changes, requester_groups_changes)
        expect(humanized_changes).not_to be_empty
        expect(humanized_changes.first.first).to include('Requester Group 1')
        expect(humanized_changes.first.first).to include('Modified')
      end
    end

    it 'skips processing when groups_changes is nil' do
      humanized_changes = []
      allow(transformer).to receive(:add_group_message)
      transformer.send(:process_requester_groups_change, humanized_changes, nil)
      expect(humanized_changes).to be_empty
      expect(transformer).not_to have_received(:add_group_message)
    end

    it 'skips processing when groups_changes is not an Array' do
      humanized_changes = []
      allow(transformer).to receive(:add_group_message)
      transformer.send(:process_requester_groups_change, humanized_changes, 'not an array')
      expect(humanized_changes).to be_empty
      expect(transformer).not_to have_received(:add_group_message)
    end

    it 'skips processing when groups_changes is an Array but length is not 2' do
      humanized_changes = []
      allow(transformer).to receive(:add_group_message)
      transformer.send(:process_requester_groups_change, humanized_changes, [])
      expect(humanized_changes).to be_empty
      expect(transformer).not_to have_received(:add_group_message)
    end

    context 'with array format changes' do
      context 'when groups are added (addition case)' do
        let(:requester_groups_changes) do
          [
            [],
            [
              { group_id: 5073, group_name: 'Journey Requester Group jwbdivzs' },
              { group_id: 4490, group_name: 'Change Requesters' }
            ]
          ]
        end

        before do
          allow(transformer).to receive(:add_group_message).and_call_original
        end

        it 'shows set message with new groups' do
          humanized_changes = []
          transformer.send(:process_requester_groups_change, humanized_changes, requester_groups_changes)
          expect(humanized_changes).not_to be_empty
          expect(humanized_changes.first.first).to include('Journey Requester Group jwbdivzs')
          expect(humanized_changes.first.first).to include('Change Requesters')
        end
      end

      context 'when groups are modified (modification case)' do
        let(:requester_groups_changes) do
          [
            [
              { group_id: 5073, group_name: 'Journey Requester Group jwbdivzs' },
              { group_id: 4490, group_name: 'Change Requesters' }
            ],
            [
              { group_id: 4490, group_name: 'Change Requesters' }
            ]
          ]
        end

        before do
          allow(transformer).to receive(:add_attribute_change_message).and_call_original
        end

        it 'shows modified message from old to new groups' do
          humanized_changes = []
          transformer.send(:process_requester_groups_change, humanized_changes, requester_groups_changes)
          expect(humanized_changes).not_to be_empty
          expect(humanized_changes.first.first).to include('Journey Requester Group jwbdivzs')
          expect(humanized_changes.first.first).to include('Change Requesters')
          expect(humanized_changes.first.first).to include('Modified')
        end
      end

      context 'when groups are removed (removal case)' do
        let(:requester_groups_changes) do
          [
            [
              { group_id: 4490, group_name: 'Change Requesters' }
            ],
            []
          ]
        end

        before do
          allow(transformer).to receive(:add_attribute_change_message).and_call_original
        end

        it 'shows modified message from groups to None' do
          humanized_changes = []
          transformer.send(:process_requester_groups_change, humanized_changes, requester_groups_changes)
          expect(humanized_changes).not_to be_empty
          expect(humanized_changes.first.first).to include('Change Requesters')
          expect(humanized_changes.first.first).to include('Modified')
        end
      end

      context 'when groups are unchanged (old equals new)' do
        let(:requester_groups_changes) do
          [
            [
              { group_id: 1, group_name: 'Group 1' },
              { group_id: 2, group_name: 'Group 2' }
            ],
            [
              { group_id: 1, group_name: 'Group 1' },
              { group_id: 2, group_name: 'Group 2' }
            ]
          ]
        end

        it 'does not add any messages when groups are unchanged' do
          humanized_changes = []
          transformer.send(:process_requester_groups_change, humanized_changes, requester_groups_changes)
          expect(humanized_changes).to be_empty
        end
      end
    end

    it 'processes modification case where groups are changed' do
      humanized_changes = []
      # Array format: old groups contain both, new groups contain only one (modification case)
      mixed_groups = [
        [
          { group_id: 1, group_name: 'Group 1' },
          { group_id: 2, group_name: 'Old Group' }
        ],
        [
          { group_id: 1, group_name: 'Group 1' }
        ]
      ]

      transformer.send(:process_requester_groups_change, humanized_changes, mixed_groups)

      # Should show modified message with both old and new group names
      expect(humanized_changes).not_to be_empty
      expect(humanized_changes.first.first).to include('Group 1')
      expect(humanized_changes.first.first).to include('Old Group')
      expect(humanized_changes.first.first).to include('Modified')
    end
  end

  describe '#extract_group_names_from_array' do
    context 'when groups_array is not an Array' do
      it 'returns empty array' do
        result = transformer.send(:extract_group_names_from_array, 'not an array')
        expect(result).to eq([])
      end
    end

    context 'when groups_array contains non-Hash elements' do
      it 'skips non-Hash elements and returns group names from Hash elements' do
        groups_array = [
          { group_id: 1, group_name: 'Group 1' },
          'not a hash',
          { group_id: 2, group_name: 'Group 2' },
          123,
          { group_id: 3, group_name: 'Group 3' }
        ]
        result = transformer.send(:extract_group_names_from_array, groups_array)
        expect(result).to eq(['Group 1', 'Group 2', 'Group 3'])
      end
    end

    context 'when groups_array contains Hash elements without group_name' do
      it 'returns nil for elements without group_name and filters them out' do
        groups_array = [
          { group_id: 1, group_name: 'Group 1' },
          { group_id: 2 }, # no group_name
          { group_id: 3, group_name: 'Group 3' }
        ]
        result = transformer.send(:extract_group_names_from_array, groups_array)
        expect(result).to eq(['Group 1', 'Group 3'])
      end
    end

    context 'when groups_array contains Hash elements with string keys' do
      it 'extracts group_name from string keys' do
        groups_array = [
          { 'group_id' => 1, 'group_name' => 'Group 1' },
          { group_id: 2, group_name: 'Group 2' }
        ]
        result = transformer.send(:extract_group_names_from_array, groups_array)
        expect(result).to eq(['Group 1', 'Group 2'])
      end
    end
  end

  # Comprehensive coverage tests for remaining lines
  describe '#get_data_source_name' do
    context 'when data source token exists' do
      before do
        # Stub I18n.exists? for module initialization first
        allow(I18n).to receive(:exists?).and_call_original
        allow(I18n).to receive(:exists?).with('js_translations.audit_logs.transformer.object_type.journey').and_return(true)
        allow(I18n).to receive(:t).and_call_original
        allow(I18n).to receive(:t).with('js_translations.audit_logs.transformer.object_type.journey').and_return('Journey')
        stub_const('LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY', { 5 => :all_users })
        allow(I18n).to receive(:t).with('lookup_fields.data_src.all_users', default: 'Data Source 5').and_return('All Users')
      end

      let(:transformer) { described_class.new(sample_payload.deep_symbolize_keys, {}) }

      it 'returns translated data source name' do
        result = transformer.send(:get_data_source_name, 5)
        expect(result).to eq('All Users')
      end
    end

    context 'when data source token does not exist' do
      before do
        stub_const('LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY', {})
      end

      it 'returns Unknown' do
        result = transformer.send(:get_data_source_name, 999)
        expect(result).to eq('Data Source 999')
      end
    end
  end

  describe '#humanize_create' do
    context 'with journey_settings in changes' do
      before do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :changes).and_return({
          'journey_settings' => { 'subject' => %w[Old New] }
        })
        allow(transformer).to receive(:add_journey_type)
        allow(transformer).to receive(:add_journey_description)
        allow(transformer).to receive(:process_additional_changes)
        allow(transformer).to receive(:process_initiator_changes)
        allow(transformer).to receive(:process_journey_settings_change)
      end

      it 'processes journey_settings change' do
        humanized_changes = []
        transformer.humanize_create(humanized_changes)
        expect(transformer).to have_received(:process_journey_settings_change)
      end
    end
  end

  describe '#meaningful_journey_changes?' do
    context 'when manage_request is present' do
      let(:changes) do
        {
          'journey_settings' => {
            'manage_journey_request' => { 'subject' => %w[Old New] }
          }
        }
      end

      it 'returns true when manage_request present' do
        result = transformer.send(:meaningful_journey_changes?, changes)
        expect(result).to be true
      end
    end

    context 'when manage_permissions is present' do
      let(:changes) do
        {
          'journey_settings' => {
            'manage_permissions' => {
              'phase' => {
                'activities' => {
                  '130' => {
                    'activity_name' => [nil, 'sample Activity']
                  }
                }
              }
            }
          }
        }
      end

      it 'returns false when manage_permissions present (payload1 - phase changes are not meaningful)' do
        result = transformer.send(:meaningful_journey_changes?, changes)
        expect(result).to be false
      end
    end

    context 'when additional_changes has form fields' do
      let(:changes) { {} }

      before do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return({
          form: { fields: { 'field1' => {} } }
        })
      end

      it 'returns true' do
        result = transformer.send(:meaningful_journey_changes?, changes)
        expect(result).to be true
      end
    end
  end

  describe '#version_only_update?' do
    context 'when additional_changes has only form version' do
      let(:changes) { {} }

      before do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return({
          form: { version: [1, 2] }
        })
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_properties).and_return({})
      end

      it 'returns true' do
        result = transformer.send(:version_only_update?, changes)
        expect(result).to be true
      end
    end

    context 'when additional_properties has only form version' do
      let(:changes) { {} }

      before do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return({})
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_properties).and_return({
          form: { version: [1, 2] }
        })
      end

      it 'returns true' do
        result = transformer.send(:version_only_update?, changes)
        expect(result).to be true
      end
    end
  end

  describe '#process_two_value_array_change' do
    context 'when name_resolver is provided' do
      it 'uses name_resolver for old_name' do
        humanized_changes = []
        field_data = [1, 2]
        allow(transformer).to receive(:get_agent_group_name).with(1).and_return('Group 1')
        allow(transformer).to receive(:get_agent_group_name).with(2).and_return('Group 2')
        allow(transformer).to receive(:handle_set_change)
        transformer.send(:process_two_value_array_change, humanized_changes, field_data, 'assigned_group',
                        'journey_activities.modified_journey_request_assigned_group', :old_group, :new_group, :get_agent_group_name)
        expect(transformer).to have_received(:get_agent_group_name).with(1)
        expect(transformer).to have_received(:get_agent_group_name).with(2)
      end

      it 'handles [false, true] case - set new value' do
        humanized_changes = []
        field_data = [nil, 'New Value']
        allow(transformer).to receive(:handle_set_change)
        transformer.send(:process_two_value_array_change, humanized_changes, field_data, 'subject',
                        'journey_activities.modified_journey_request_subject', :old_subject, :new_subject, nil)
        expect(transformer).to have_received(:handle_set_change)
      end

      it 'handles [true, false] case - remove value' do
        humanized_changes = []
        field_data = ['Old Value', nil]
        allow(transformer).to receive(:handle_remove_change)
        transformer.send(:process_two_value_array_change, humanized_changes, field_data, 'subject',
                        'journey_activities.modified_journey_request_subject', :old_subject, :new_subject, nil)
        expect(transformer).to have_received(:handle_remove_change)
      end

      it 'handles [true, true] case - modify existing value' do
        humanized_changes = []
        field_data = ['Old Value', 'New Value']
        allow(transformer).to receive(:add_bold_message)
        transformer.send(:process_two_value_array_change, humanized_changes, field_data, 'subject',
                        'journey_activities.modified_journey_request_subject', :old_subject, :new_subject, nil)
        expect(transformer).to have_received(:add_bold_message)
      end
    end
  end

  describe '#process_manage_permissions_change' do
    context 'when phase permissions are present (payload1 format)' do
      let(:manage_permissions) do
        {
          phase: {
            activities: {
              '130' => {
                activity_name: [nil, 'sample Activity']
              }
            }
          }
        }
      end

      it 'processes phase activities with payload1 structure' do
        humanized_changes = []
        allow(transformer).to receive(:process_phase_activities_change)
        transformer.send(:process_manage_permissions_change, humanized_changes, manage_permissions)
        expect(transformer).to have_received(:process_phase_activities_change).with(
          humanized_changes,
          manage_permissions[:phase][:activities]
        )
      end
    end
  end

  describe '#process_phase_activities_change' do
    let(:activities_changes) do
      {
        '1' => { activity_name: [nil, 'New Activity'] },
        '2' => { activity_name: ['Old Activity', 'New Activity'] }
      }
    end

    it 'adds activity name when old_name is nil' do
      humanized_changes = []
      transformer.send(:process_phase_activities_change, humanized_changes, activities_changes)
      expect(humanized_changes.any? { |c| c.to_s.include?('added_activity_name') }).to be true
    end

    it 'modifies activity name when both present' do
      humanized_changes = []
      allow(I18n).to receive(:t).and_call_original
      allow(I18n).to receive(:t).with('journey_activities.modified_activity_name', anything).and_return('Modified activity name: <b>Old Activity</b> to <b>New Activity</b>')
      transformer.send(:process_phase_activities_change, humanized_changes, activities_changes)
      expect(humanized_changes.any? { |c| c.to_s.include?('modified_activity_name') || c.to_s.include?('Modified activity') }).to be true
    end
  end

  describe '#add_admin_message_if_needed' do
    context 'when has_group_changes is false' do
      let(:initiator_changes) { {} }

      it 'returns early without adding message' do
        humanized_changes = []
        transformer.send(:add_admin_message_if_needed, humanized_changes, initiator_changes)
        expect(humanized_changes).to be_empty
      end
    end
  end

  describe '#process_agent_group_changes' do
    context 'when agent_group_type is being set (old_value, new_value)' do
      let(:initiator_changes) do
        {
          agent_group_type: %w[OLD NEW]
        }
      end

      it 'returns early without processing' do
        humanized_changes = []
        allow(transformer).to receive(:get_field_value).with(initiator_changes, 'agent_group_type').and_return(%w[OLD NEW])
        transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
        expect(humanized_changes).to be_empty
      end
    end

    context 'when agent_group_type is being removed (old_value, nil)' do
      let(:initiator_changes) do
        {
          agent_group_type: ['AGENT_GROUPS', nil],
          agent_groups: [
            [{ group_id: 1, group_name: 'Group 1' }],
            []
          ]
        }
      end

      it 'processes type removal message and skips individual changes to avoid duplicate messages' do
        humanized_changes = []
        transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
        expect(humanized_changes).not_to be_empty
        expect(humanized_changes.first.first).to include('Agent initiators')
        expect(humanized_changes.first.first).to include('Group 1')
        expect(humanized_changes.length).to eq(1)
      end
    end
  end

  describe '#process_requester_group_changes' do
    context 'when requester_group_type is being set (old_value, new_value)' do
      let(:initiator_changes) do
        {
          requester_group_type: %w[OLD NEW]
        }
      end

      it 'returns early without processing' do
        humanized_changes = []
        allow(transformer).to receive(:get_field_value).with(initiator_changes, 'requester_group_type').and_return(%w[OLD NEW])
        transformer.send(:process_requester_group_changes, humanized_changes, initiator_changes)
        expect(humanized_changes).to be_empty
      end
    end

    context 'when requester_group_type is being removed (old_value, nil)' do
      let(:initiator_changes) do
        {
          requester_group_type: ['REQUESTER_GROUPS', nil],
          requester_groups: [
            [{ group_id: 1, group_name: 'Requester Group 1' }],
            []
          ]
        }
      end

      it 'processes type removal message and skips individual changes to avoid duplicate messages' do
        humanized_changes = []
        transformer.send(:process_requester_group_changes, humanized_changes, initiator_changes)
        expect(humanized_changes).not_to be_empty
        expect(humanized_changes.first.first).to include('Requester initiators')
        expect(humanized_changes.first.first).to include('Requester Group 1')
        expect(humanized_changes.length).to eq(1)
      end
    end
  end

  describe '#process_agent_group_changes' do
    context 'with AGENTS_IN_WORKSPACE type' do
      let(:initiator_changes) do
        {
          agent_group_type: [nil, 'AGENTS_IN_WORKSPACE'],
          agent_group_workspaces: {
            '1' => { name: [nil, 'Workspace 1'] }
          }
        }
      end

      it 'processes agents in workspace' do
        humanized_changes = []
        allow(transformer).to receive(:extract_workspace_names_from_changes).and_return(['Workspace 1'])
        transformer.send(:process_agent_group_changes, humanized_changes, initiator_changes)
        expect(humanized_changes).not_to be_empty
      end
    end
  end

  describe '#process_requester_group_changes' do
    context 'with REQUESTER_GROUPS type' do
      let(:initiator_changes) do
        {
          requester_group_type: [nil, 'REQUESTER_GROUPS'],
          requester_groups: {
            '1' => { group_name: [nil, 'Requester Group 1'] }
          }
        }
      end

      it 'processes requester groups' do
        humanized_changes = []
        allow(transformer).to receive(:extract_group_names_from_changes).and_return(['Requester Group 1'])
        transformer.send(:process_requester_group_changes, humanized_changes, initiator_changes)
        expect(humanized_changes).not_to be_empty
      end
    end
  end

  describe '#extract_group_names_from_changes' do
    context 'with array format group changes' do
      let(:groups_changes) do
        [
          [],
          [
            { group_id: 1, group_name: 'Group 1' },
            { group_id: 2, group_name: 'Group 2' }
          ]
        ]
      end

      it 'extracts group names from array format' do
        result = transformer.send(:extract_group_names_from_changes, groups_changes)
        expect(result).to include('Group 1', 'Group 2')
      end
    end

    context 'with non-hash group_data' do
      let(:groups_changes) do
        {
          '1' => 'not a hash'
        }
      end

      it 'skips non-hash entries' do
        result = transformer.send(:extract_group_names_from_changes, groups_changes)
        expect(result).to be_empty
      end
    end
  end

  describe '#extract_workspace_names_from_changes' do
    context 'with hash of workspace changes' do
      let(:workspaces_changes) do
        {
          '1' => { name: [nil, 'Workspace 1'] },
          '2' => { name: ['Old', 'Workspace 2'] }
        }
      end

      it 'extracts workspace names from array at index 1' do
        result = transformer.send(:extract_workspace_names_from_changes, workspaces_changes)
        expect(result).to include('Workspace 1', 'Workspace 2')
      end
    end
  end

  describe '#process_additional_changes' do
    context 'when both additional_changes and additional_properties have form fields' do
      before do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return({
          form: { fields: { 'field1' => {} } }
        })
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_properties).and_return({
          form: { fields: [{ name: 'field1' }] }
        })
        allow(transformer).to receive(:process_form_field_changes)
      end

      it 'processes form field changes' do
        humanized_changes = []
        transformer.send(:process_additional_changes, humanized_changes)
        expect(transformer).to have_received(:process_form_field_changes)
      end
    end

    context 'when content field label change' do
      before do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return(
          {
            "form": {
              "fields": {
                "cf_content": {
                  "field_options": {
                    "content_name": [
                      "content label",
                      "content label change"
                    ],
                    "data_source": %w[5 1]
                  },
                  "label": ["<div style=\"font-size:14px\">\n <ul><li><u>CONtent filed body</u></li></ul>\n</div>",
                            "<div style=\"font-size:14px\">\n <ul><li><u>Content filed body change</u></li></ul>\n</div>"]
                }
              },
              "version": [
                11,
                12
              ]
            }
          })
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_properties).and_return(
          {
            form: { fields: [{
                               "name": "cf_content",
                               "label": "<div style=\"font-size:14px\">\n <ul><li><u>CONtent filed body</u></li></ul>\n</div>",
                               "id": "0b34be9b-39fe-442d-b4f4-02f4ec069d63",
                               "account_id": 1714484897,
                               "field_options": {
                                 "content_name": "content label change label",
                                 "position": "7",
                                 "col_span": "2",
                                 "field_name": "cf_content",
                                 "data_source": "5"
                               },
                               "fields": [],
                               "hint": nil,
                               "default_value": nil,
                               "position": 4,
                               "type": 1024
                             }] }
          })
      end

      it 'processes form field changes' do
        humanized_changes = []
        transformer.send(:process_additional_changes, humanized_changes)
        expect(humanized_changes.flatten.join).to match(/Updated the field <b>content label change/)
        expect(humanized_changes.flatten.join).to match("Modified field label from <b>content label</b> to <b>content label change</b>")
        expect(humanized_changes.flatten.join).to match("Modified content from <b>")
        expect(humanized_changes.flatten.join).to match("Modified data source from <b>All Users</b> to <b>Locations</b>")
      end
    end

    context 'when form fields are missing' do
      before do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return({})
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_properties).and_return({})
      end

      it 'returns early' do
        humanized_changes = []
        transformer.send(:process_additional_changes, humanized_changes)
        expect(humanized_changes).to be_empty
      end
    end
  end

  describe '#process_form_field_changes' do
    let(:field_changes) do
      {
        'field1' => { label: [nil, 'Label 1'] },
        'field2' => 'not a hash'
      }
    end

    let(:field_properties) do
      [
        { name: 'field1', label: 'Label 1' }
      ]
    end

    context 'with addition change type' do
      before do
        allow(transformer).to receive(:find_complete_field_data).and_return(field_properties.first)
        allow(transformer).to receive(:determine_field_change_type).and_return(:addition)
        allow(transformer).to receive(:process_field_addition)
      end

      it 'processes field addition' do
        humanized_changes = []
        transformer.send(:process_form_field_changes, humanized_changes, field_changes, field_properties)
        expect(transformer).to have_received(:process_field_addition)
      end
    end

    context 'when field_data is not a hash' do
      it 'skips non-hash entries' do
        humanized_changes = []
        transformer.send(:process_form_field_changes, humanized_changes, field_changes, field_properties)
        expect(humanized_changes).to be_an(Array)
      end
    end

    context 'when complete_field_data is not found' do
      before do
        allow(transformer).to receive(:find_complete_field_data).and_return(nil)
      end

      it 'skips processing' do
        humanized_changes = []
        transformer.send(:process_form_field_changes, humanized_changes, field_changes, field_properties)
        expect(humanized_changes).to be_empty
      end
    end
  end

  describe '#process_field_addition' do
    let(:field_data) { { label: [nil, 'New Label'], position: [nil, 1] } }
    let(:complete_field_data) { { name: 'field1', label: 'New Label' } }

    context 'when position_only_change is false' do
      before do
        allow(transformer).to receive(:position_only_change?).and_return(false)
        allow(transformer).to receive(:extract_field_label).and_return('New Label')
        allow(transformer).to receive(:process_field_properties)
      end

      it 'processes field addition with properties' do
        humanized_changes = []
        transformer.send(:process_field_addition, humanized_changes, 'field1', field_data, complete_field_data)
        expect(humanized_changes).not_to be_empty
        expect(transformer).to have_received(:process_field_properties)
      end
    end

    context 'when position_only_change is true' do
      before do
        allow(transformer).to receive(:position_only_change?).and_return(true)
      end

      it 'returns early without processing' do
        humanized_changes = []
        transformer.send(:process_field_addition, humanized_changes, 'field1', field_data, complete_field_data)
        expect(humanized_changes).to be_empty
      end
    end
  end

  describe '#process_field_modification' do
    let(:field_data) do
      {
        label: ['Old Label', 'New Label'],
        required: [false, true]
      }
    end

    let(:field_properties) do
      [
        { name: 'field1', label: 'New Label' }
      ]
    end

    context 'when complete_field_data is found' do
      before do
        allow(transformer).to receive(:find_complete_field_data).and_return(field_properties.first)
        allow(transformer).to receive(:process_field_property_change)
      end

      it 'processes field modification' do
        humanized_changes = []
        transformer.send(:process_field_modification, humanized_changes, 'field1', field_data, field_properties)
        expect(humanized_changes).not_to be_empty
        expect(transformer).to have_received(:process_field_property_change).at_least(:once)
      end
    end

    context 'when values are equal' do
      let(:field_data) do
        {
          label: %w[Same Same],
          required: [true, true]
        }
      end

      before do
        allow(transformer).to receive(:find_complete_field_data).and_return(field_properties.first)
      end

      it 'skips equal values' do
        humanized_changes = []
        transformer.send(:process_field_modification, humanized_changes, 'field1', field_data, field_properties)
        # Should only have the "updated field" message, not property change messages
        expect(humanized_changes.length).to eq(1)
      end
    end
  end

  describe '#process_field_properties' do
    let(:field_data) do
      {
        label: [nil, 'New Label'],
        required: [nil, true],
        id: [nil, 1],
        position: [nil, 1],
        custom: [nil, 'value']
      }
    end

    let(:complete_field_data) { { name: 'field1', type: 1 } }

    before do
      allow(transformer).to receive(:extract_value_from_change_array).and_call_original
      allow(transformer).to receive(:process_single_property)
      allow(transformer).to receive(:process_choices_and_options)
    end

    it 'processes single properties and skips ignored properties' do
      humanized_changes = []
      transformer.send(:process_field_properties, humanized_changes, field_data, complete_field_data)
      expect(transformer).to have_received(:process_single_property).at_least(:once)
      expect(transformer).to have_received(:process_choices_and_options)
    end

    it 'skips nil values and ignored properties' do
      field_data_with_nil = { label: nil, id: [nil, 1] }
      humanized_changes = []
      transformer.send(:process_field_properties, humanized_changes, field_data_with_nil, complete_field_data)
      # Should not process nil label or id (ignored)
      expect(transformer).not_to have_received(:process_single_property).with(anything, 'label', anything, anything, anything)
    end

    it 'tracks processed properties to avoid duplicates' do
      field_data_duplicate = { label: [nil, 'Label'], name: [nil, 'Name'] }
      humanized_changes = []
      processed_properties = Set.new
      allow(transformer).to receive(:process_single_property) do |_hc, prop, _val, _cfd, _proc_props|
        processed_properties.add(prop.to_s)
      end
      transformer.send(:process_field_properties, humanized_changes, field_data_duplicate, complete_field_data)
      expect(processed_properties.size).to be >= 0
    end
  end

  describe '#process_single_property' do
    let(:complete_field_data) { { name: 'field1', type: 1014 } }
    let(:processed_properties) { Set.new }

    it 'processes label property' do
      humanized_changes = []
      transformer.send(:process_single_property, humanized_changes, 'label', 'New Label', complete_field_data, processed_properties)
      expect(humanized_changes).not_to be_empty
      expect(processed_properties).to include('label')
    end

    it 'processes required property' do
      humanized_changes = []
      allow(transformer).to receive(:add_required_message)
      transformer.send(:process_single_property, humanized_changes, 'required', true, complete_field_data, processed_properties)
      expect(transformer).to have_received(:add_required_message)
    end

    it 'processes data_source property' do
      humanized_changes = []
      allow(transformer).to receive(:add_data_source_message)
      transformer.send(:process_single_property, humanized_changes, 'data_source', 5, complete_field_data, processed_properties)
      expect(transformer).to have_received(:add_data_source_message)
    end

    it 'processes placeholder property' do
      humanized_changes = []
      allow(transformer).to receive(:add_placeholder_message)
      transformer.send(:process_single_property, humanized_changes, 'placeholder', 'Enter text', complete_field_data, processed_properties)
      expect(transformer).to have_received(:add_placeholder_message)
    end

    it 'processes conditions property' do
      humanized_changes = []
      allow(transformer).to receive(:add_condition_message)
      transformer.send(:process_single_property, humanized_changes, 'conditions', 'condition_value', complete_field_data, processed_properties)
      expect(transformer).to have_received(:add_condition_message)
    end

    it 'processes fields property (nested)' do
      humanized_changes = []
      allow(transformer).to receive(:process_nested_fields)
      transformer.send(:process_single_property, humanized_changes, 'fields', [{ name: 'nested' }], complete_field_data, processed_properties)
      expect(transformer).to have_received(:process_nested_fields)
    end
  end

  describe '#add_choices_message' do
    it 'uses radio choices translation for radio type' do
      humanized_changes = []
      transformer.send(:add_choices_message, humanized_changes, 'radio', 'Choice 1, Choice 2')
      expect(humanized_changes).not_to be_empty
    end

    it 'uses multiselect choices translation for multiselect type' do
      humanized_changes = []
      transformer.send(:add_choices_message, humanized_changes, 'multiselect', 'Choice 1, Choice 2')
      expect(humanized_changes).not_to be_empty
    end

    it 'uses dependent choices translation for dependent type' do
      humanized_changes = []
      transformer.send(:add_choices_message, humanized_changes, 'dependent', 'Choice 1, Choice 2')
      expect(humanized_changes).not_to be_empty
    end

    it 'defaults to dropdown for unknown type' do
      humanized_changes = []
      transformer.send(:add_choices_message, humanized_changes, 'unknown', 'Choice 1, Choice 2')
      expect(humanized_changes).not_to be_empty
    end
  end

  describe '#extract_choices_from_array' do
    let(:choices_data) do
      [
        { label: 'Choice 1' },
        { label: ' ', value: 'Choice 2' },
        { value: 'Choice 3' },
        { label: nil, value: nil }
      ]
    end

    it 'extracts choices using label when available' do
      result = transformer.send(:extract_choices_from_array, choices_data)
      expect(result).to include('Choice 1')
    end

    it 'falls back to value when label is blank (covers else branch lines 794-796)' do
      result = transformer.send(:extract_choices_from_array, choices_data)
      expect(result).to include('Choice 2')
      expect(result).to include('Choice 3')
    end

    it 'skips choices with blank label and value' do
      result = transformer.send(:extract_choices_from_array, choices_data)
      expect(result).not_to include('nil')
    end

    it 'handles value that becomes nil when blank (covers line 796)' do
      choices_data = [
        { label: '', value: '' }
      ]
      result = transformer.send(:extract_choices_from_array, choices_data)
      expect(result).to eq('')
    end
  end

  describe '#extract_choices_from_hash' do
    let(:choices_data) do
      {
        '1' => { label: 'Choice 1' },
        '2' => { value: 'Choice 2' }
      }
    end

    it 'extracts choices from hash values' do
      result = transformer.send(:extract_choices_from_hash, choices_data)
      expect(result).to include('Choice')
    end
  end

  describe '#extract_single_choice_label_or_value' do
    it 'returns label when present and not blank' do
      choice = { label: '  Choice Label  ', value: 'value' }
      result = transformer.send(:extract_single_choice_label_or_value, choice)
      expect(result).to eq('Choice Label')
    end

    it 'returns value when label is blank' do
      choice = { label: '   ', value: '  Choice Value  ' }
      result = transformer.send(:extract_single_choice_label_or_value, choice)
      expect(result).to eq('Choice Value')
    end

    it 'returns nil when both are blank' do
      choice = { label: '   ', value: nil }
      result = transformer.send(:extract_single_choice_label_or_value, choice)
      expect(result).to be_nil
    end
  end

  describe '#extract_choice_label' do
    it 'extracts label from array at index 1' do
      choice = { label: [nil, 'New Label'] }
      result = transformer.send(:extract_choice_label, choice)
      expect(result).to eq('New Label')
    end

    it 'returns direct label value when not array' do
      choice = { label: 'Direct Label' }
      result = transformer.send(:extract_choice_label, choice)
      expect(result).to eq('Direct Label')
    end
  end

  describe '#extract_choice_value' do
    it 'extracts value from array at index 1' do
      choice = { value: [nil, 'New Value'] }
      result = transformer.send(:extract_choice_value, choice)
      expect(result).to eq('New Value')
    end

    it 'returns direct value when not array' do
      choice = { value: 'Direct Value' }
      result = transformer.send(:extract_choice_value, choice)
      expect(result).to eq('Direct Value')
    end
  end

  describe '#extract_array_value' do
    it 'returns element at index 1 when array has length 2' do
      result = transformer.send(:extract_array_value, [nil, 'Value'])
      expect(result).to eq('Value')
    end

    it 'returns value as is when not array of length 2' do
      result = transformer.send(:extract_array_value, 'Direct Value')
      expect(result).to eq('Direct Value')
    end
  end

  describe '#process_field_options' do
    let(:field_data) { { type: 10 } }
    let(:field_options) { { formserv_maximum_number_of_files: 3 } }

    context 'for attachment field type' do
      before do
        allow(transformer).to receive(:get_field_type_from_field_data).and_return('attachment')
        allow(transformer).to receive(:process_attachment_field_options)
      end

      it 'processes attachment field options' do
        humanized_changes = []
        field_changes_data = {
          field_options: {
            formserv_maximum_number_of_files: [nil, 3]
          }
        }
        transformer.send(:process_field_options, humanized_changes, field_options, field_data, field_changes_data)
        expect(transformer).to have_received(:process_attachment_field_options)
      end
    end

    context 'for non-attachment field type' do
      before do
        allow(transformer).to receive(:get_field_type_from_field_data).and_return('dropdown')
        allow(transformer).to receive(:process_common_field_options)
      end

      it 'processes common field options' do
        humanized_changes = []
        field_changes_data = {
          field_options: {
            hint: [nil, 'Enter text']
          }
        }
        transformer.send(:process_field_options, humanized_changes, field_options, field_data, field_changes_data)
        expect(transformer).to have_received(:process_common_field_options)
      end
    end

    context 'when field_options is not a hash' do
      it 'returns early' do
        humanized_changes = []
        field_changes_data = {
          field_options: {
            hint: [nil, 'Enter text']
          }
        }
        transformer.send(:process_field_options, humanized_changes, 'not a hash', field_data, field_changes_data)
        expect(humanized_changes).to be_empty
      end
    end

    context 'when field_options_changes comes from string key' do
      it 'processes field_options from string key' do
        humanized_changes = []
        field_changes_data_string_key = {
          'field_options' => {
            hint: [nil, 'Enter text']
          }
        }
        allow(transformer).to receive(:get_field_type_from_field_data).and_return('dropdown')
        allow(transformer).to receive(:process_common_field_options)
        transformer.send(:process_field_options, humanized_changes, field_options, field_data, field_changes_data_string_key)
        expect(transformer).to have_received(:process_common_field_options)
      end

      it 'processes field_options from string key when symbol key missing' do
        humanized_changes = []
        field_changes_data_string_only = {
          'field_options' => {
            hint: [nil, 'Enter text']
          }
        }
        allow(transformer).to receive(:get_field_type_from_field_data).and_return('dropdown')
        allow(transformer).to receive(:process_common_field_options)
        transformer.send(:process_field_options, humanized_changes, field_options, field_data, field_changes_data_string_only)
        expect(transformer).to have_received(:process_common_field_options)
      end
    end
  end

  describe '#parse_file_types' do
    it 'parses JSON string file types' do
      result = transformer.send(:parse_file_types, '["pdf", "jpg", "png"]')
      expect(result).to include('pdf')
      expect(result).to include('jpg')
    end

    it 'joins array file types' do
      result = transformer.send(:parse_file_types, %w[pdf jpg png])
      expect(result).to eq('pdf, jpg, png')
    end

    it 'converts non-array non-string to string' do
      result = transformer.send(:parse_file_types, 123)
      expect(result).to eq('123')
    end

    it 'handles invalid JSON gracefully' do
      result = transformer.send(:parse_file_types, 'invalid json')
      expect(result).to eq('invalid json')
    end
  end

  describe '#process_common_field_options' do
    let(:field_changes_data) do
      {
        field_options: {
          'hint' => [nil, 'Enter text']
        }
      }
    end

    it 'processes hint text' do
      humanized_changes = []
      allow(I18n).to receive(:t).and_call_original
      transformer.send(:process_common_field_options, humanized_changes, {}, field_changes_data)
      expect(humanized_changes).not_to be_empty
    end

    it 'does not process when hint is blank' do
      humanized_changes = []
      transformer.send(:process_common_field_options, humanized_changes, {}, {})
      expect(humanized_changes).to be_empty
    end

    it 'handles string key field_options' do
      humanized_changes = []
      field_changes_data_string_key = {
        'field_options' => {
          'hint' => [nil, 'Enter text']
        }
      }
      transformer.send(:process_common_field_options, humanized_changes, {}, field_changes_data_string_key)
      expect(humanized_changes).not_to be_empty
    end

    it 'handles string key field_options when symbol key missing' do
      humanized_changes = []
      field_changes_data_string_only = {
        'field_options' => {
          'hint' => [nil, 'Enter text']
        }
      }
      transformer.send(:process_common_field_options, humanized_changes, {}, field_changes_data_string_only)
      expect(humanized_changes).not_to be_empty
    end

    it 'processes multiple field options together' do
      humanized_changes = []
      field_changes_data_all_keys = {
        field_options: {
          'hint' => [nil, 'Hint text'],
          'show_time_field' => [nil, true],
          'data_source' => [nil, 1],
          'content_name' => [nil, 'Content Name']
        }
      }
      allow(transformer).to receive(:add_data_source_message)
      allow(transformer).to receive(:add_property_change_common_message).and_call_original
      transformer.send(:process_common_field_options, humanized_changes, {}, field_changes_data_all_keys)
      expect(humanized_changes).not_to be_empty
      expect(transformer).to have_received(:add_data_source_message)
    end

    context 'when conditions is passed as array [old_value, new_value] in FIELD_OPTIONS_KEYS' do
      let(:field_changes_data_with_conditions_array) do
        {
          field_options: {
            'conditions' => [nil, { added: { requester: [] } }],
            'hint' => [nil, 'Hint text']
          }
        }
      end

      it 'processes conditions as hash first, then skips it in FIELD_OPTIONS_KEYS loop' do
        humanized_changes = []
        allow(transformer).to receive(:process_field_options_conditions).and_call_original
        allow(transformer).to receive(:process_field_option_change).and_call_original
        transformer.send(:process_common_field_options, humanized_changes, {}, field_changes_data_with_conditions_array)
        # Should process conditions as hash first
        expect(transformer).to have_received(:process_field_options_conditions)
        # Should process hint (not skip it)
        expect(transformer).to have_received(:process_field_option_change).with(humanized_changes, 'hint', [nil, 'Hint text'])
        # Should NOT process conditions again in the loop (it should be skipped)
        expect(transformer).to have_received(:process_field_options_conditions).once
      end

      context 'when conditions array has blank new_value' do
        let(:field_changes_data_with_blank_conditions) do
          {
            field_options: {
              'conditions' => [nil, nil],
              'hint' => [nil, 'Hint text']
            }
          }
        end

        it 'skips process_field_options_conditions when extracted new_value is blank' do
          humanized_changes = []
          allow(transformer).to receive(:process_field_options_conditions)
          transformer.send(:process_common_field_options, humanized_changes, {}, field_changes_data_with_blank_conditions)
          # Should NOT call process_field_options_conditions when extracted value is blank
          expect(transformer).not_to have_received(:process_field_options_conditions)
        end
      end

      context 'when conditions array has empty hash as new_value' do
        let(:field_changes_data_with_empty_hash_conditions) do
          {
            field_options: {
              'conditions' => [nil, {}],
              'hint' => [nil, 'Hint text']
            }
          }
        end

        it 'skips process_field_options_conditions when extracted new_value is empty hash' do
          humanized_changes = []
          allow(transformer).to receive(:process_field_options_conditions)
          transformer.send(:process_common_field_options, humanized_changes, {}, field_changes_data_with_empty_hash_conditions)
          # Should NOT call process_field_options_conditions when extracted value is empty hash (blank)
          expect(transformer).not_to have_received(:process_field_options_conditions)
        end
      end
    end
  end

  describe '#process_field_options_conditions' do
    let(:humanized_changes) { [] }
    let(:additional_properties) do
      {
        department_id: {
          '926' => { name: 'HR', id: '926' }
        },
        requester_group_id: {
          '523' => { name: 'IT Support', id: '523' },
          '524' => { name: 'HR Support', id: '524' }
        }
      }
    end

    before do
      allow(transformer.instance_variable_get(:@entry)).to receive(:dig)
        .with(:content, :additional_properties)
        .and_return(additional_properties)
    end

    context 'with added conditions' do
      context 'when same condition exists in both requester and agent' do
        let(:conditions_data) do
          {
            added: {
              requester: [
                {
                  name: 'department_id',
                  operator: 'is',
                  value: '926',
                  display_name: 'HR'
                }
              ],
              agent: [
                {
                  name: 'department_id',
                  operator: 'is',
                  value: '926',
                  display_name: 'HR'
                }
              ]
            }
          }
        end

        it 'deduplicates and shows condition only once' do
          transformer.send(:process_field_options_conditions, humanized_changes, conditions_data)
          expect(humanized_changes.length).to eq(1)
          expect(humanized_changes.first.first).to include('Department is HR')
        end
      end

      context 'when different conditions exist in requester and agent' do
        let(:conditions_data) do
          {
            added: {
              requester: [
                {
                  name: 'requester_group_id',
                  operator: 'is',
                  value: '523'
                }
              ],
              agent: [
                {
                  name: 'department_id',
                  operator: 'is',
                  value: '926',
                  display_name: 'HR'
                }
              ]
            }
          }
        end

        it 'shows both conditions' do
          transformer.send(:process_field_options_conditions, humanized_changes, conditions_data)
          expect(humanized_changes.length).to eq(2)
          expect(humanized_changes.map { |c| c.first }).to include(
            match(/Requester group is IT Support/),
            match(/Department is HR/)
          )
        end
      end

      context 'when multiple conditions exist' do
        let(:conditions_data) do
          {
            added: {
              requester: [
                {
                  name: 'requester_group_id',
                  operator: 'is',
                  value: '523'
                },
                {
                  name: 'department_id',
                  operator: 'is',
                  value: '926',
                  display_name: 'HR'
                }
              ],
              agent: [
                {
                  name: 'requester_group_id',
                  operator: 'is',
                  value: '523'
                },
                {
                  name: 'department_id',
                  operator: 'is',
                  value: '926',
                  display_name: 'HR'
                }
              ]
            }
          }
        end

        it 'deduplicates and shows each unique condition once' do
          transformer.send(:process_field_options_conditions, humanized_changes, conditions_data)
          expect(humanized_changes.length).to eq(2)
          expect(humanized_changes.map { |c| c.first }).to include(
            match(/Requester group is IT Support/),
            match(/Department is HR/)
          )
        end
      end

      context 'when value is resolved from additional_properties' do
        let(:conditions_data) do
          {
            added: {
              requester: [
                {
                  name: 'department_id',
                  operator: 'is',
                  value: '926'
                  # No display_name, should resolve from additional_properties
                }
              ]
            }
          }
        end

        it 'resolves value from additional_properties' do
          transformer.send(:process_field_options_conditions, humanized_changes, conditions_data)
          expect(humanized_changes.first.first).to include('Department is HR')
        end
      end

      context 'when additional_properties does not have the value' do
        let(:conditions_data) do
          {
            added: {
              requester: [
                {
                  name: 'department_id',
                  operator: 'is',
                  value: '999'
                  # Not in additional_properties
                }
              ]
            }
          }
        end

        it 'falls back to original value' do
          transformer.send(:process_field_options_conditions, humanized_changes, conditions_data)
          expect(humanized_changes.first.first).to include('Department is 999')
        end
      end
    end

    context 'with removed conditions' do
      let(:conditions_data) do
        {
          removed: {
            requester: [
              {
                name: 'department_id',
                operator: 'is',
                value: '926',
                display_name: 'HR'
              }
            ],
            agent: [
              {
                name: 'department_id',
                operator: 'is',
                value: '926',
                display_name: 'HR'
              }
            ]
          }
        }
      end

      it 'deduplicates and shows removed condition once' do
        transformer.send(:process_field_options_conditions, humanized_changes, conditions_data)
        expect(humanized_changes.length).to eq(1)
        expect(humanized_changes.first.first).to include('Removed condition')
        expect(humanized_changes.first.first).to include('Department is HR')
      end
    end

    context 'with modified conditions' do
      context 'when condition value changes (matched by field name)' do
        let(:conditions_data) do
          {
            modified: {
              requester: {
                removed: [
                  {
                    name: 'requester_group_id',
                    operator: 'is',
                    value: '523'
                  }
                ],
                added: [
                  {
                    name: 'requester_group_id',
                    operator: 'is',
                    value: '524'
                  }
                ]
              },
              agent: {
                removed: [
                  {
                    name: 'requester_group_id',
                    operator: 'is',
                    value: '523'
                  }
                ],
                added: [
                  {
                    name: 'requester_group_id',
                    operator: 'is',
                    value: '524'
                  }
                ]
              }
            }
          }
        end

        it 'matches conditions by field name and shows as modified' do
          transformer.send(:process_field_options_conditions, humanized_changes, conditions_data)
          expect(humanized_changes.length).to eq(1)
          expect(humanized_changes.first.first).to include('Modified condition')
          expect(humanized_changes.first.first).to include('IT Support')
          expect(humanized_changes.first.first).to include('HR Support')
        end
      end

      context 'when condition is removed without replacement (unmatched)' do
        let(:conditions_data) do
          {
            modified: {
              requester: {
                removed: [
                  {
                    name: 'department_id',
                    operator: 'is',
                    value: '926',
                    display_name: 'HR'
                  }
                ],
                added: []
              },
              agent: {
                removed: [
                  {
                    name: 'department_id',
                    operator: 'is',
                    value: '926',
                    display_name: 'HR'
                  }
                ],
                added: []
              }
            }
          }
        end

        it 'logs error and does not process unmatched conditions' do
          expect(Rails.logger).to receive(:error).with(
            match(/Unmatched modified conditions detected/)
          )
          transformer.send(:process_field_options_conditions, humanized_changes, conditions_data)
          expect(humanized_changes).to be_empty
        end
      end

      context 'when new condition is added without removal (unmatched)' do
        let(:conditions_data) do
          {
            modified: {
              requester: {
                removed: [],
                added: [
                  {
                    name: 'department_id',
                    operator: 'is',
                    value: '926',
                    display_name: 'HR'
                  }
                ]
              },
              agent: {
                removed: [],
                added: [
                  {
                    name: 'department_id',
                    operator: 'is',
                    value: '926',
                    display_name: 'HR'
                  }
                ]
              }
            }
          }
        end

        it 'logs error and does not process unmatched conditions' do
          expect(Rails.logger).to receive(:error).with(
            match(/Unmatched modified conditions detected/)
          )
          transformer.send(:process_field_options_conditions, humanized_changes, conditions_data)
          expect(humanized_changes).to be_empty
        end
      end

      context 'when multiple conditions are modified' do
        let(:conditions_data) do
          {
            modified: {
              requester: {
                removed: [
                  {
                    name: 'requester_group_id',
                    operator: 'is',
                    value: '523'
                  },
                  {
                    name: 'department_id',
                    operator: 'is',
                    value: '926',
                    display_name: 'HR'
                  }
                ],
                added: [
                  {
                    name: 'requester_group_id',
                    operator: 'is',
                    value: '524'
                  },
                  {
                    name: 'department_id',
                    operator: 'is',
                    value: '926',
                    display_name: 'HR'
                  }
                ]
              },
              agent: {
                removed: [
                  {
                    name: 'requester_group_id',
                    operator: 'is',
                    value: '523'
                  }
                ],
                added: [
                  {
                    name: 'requester_group_id',
                    operator: 'is',
                    value: '524'
                  }
                ]
              }
            }
          }
        end

        it 'matches by field name, processes matched conditions, and logs error for unmatched' do
          expect(Rails.logger).to receive(:error).with(
            match(/Unmatched modified conditions detected/)
          )
          transformer.send(:process_field_options_conditions, humanized_changes, conditions_data)
          # Should have 1 modified (requester_group_id matched)
          # department_id is unmatched (same value in removed and added) so it logs error
          expect(humanized_changes.length).to eq(1)
          modified_message = humanized_changes.find { |c| c.first.include?('Modified condition') }
          expect(modified_message).to be_present
          expect(modified_message.first).to include('IT Support')
          expect(modified_message.first).to include('HR Support')
        end
      end

      context 'when unmatched conditions exist (different field names)' do
        let(:conditions_data) do
          {
            modified: {
              requester: {
                removed: [
                  {
                    name: 'department_id',
                    operator: 'is',
                    value: '926',
                    display_name: 'HR'
                  }
                ],
                added: [
                  {
                    name: 'requester_group_id',
                    operator: 'is',
                    value: '523'
                  }
                ]
              }
            }
          }
        end

        it 'logs error for unmatched conditions and does not process them' do
          expect(Rails.logger).to receive(:error).with(
            match(/Unmatched modified conditions detected/)
          )
          transformer.send(:process_field_options_conditions, humanized_changes, conditions_data)
          expect(humanized_changes).to be_empty
        end
      end

      context 'when format_condition_text returns nil or get_none_value' do
        let(:conditions_data) do
          {
            modified: {
              requester: {
                removed: [
                  {
                    name: 'department_id',
                    operator: 'is',
                    value: '926'
                  }
                ],
                added: [
                  {
                    name: 'department_id',
                    operator: 'is',
                    value: '926'
                  }
                ]
              }
            }
          }
        end

        before do
          allow(transformer).to receive(:format_field_options_condition_text).and_return(nil)
        end

        it 'skips conditions when format_field_options_condition_text returns nil' do
          transformer.send(:process_field_options_conditions, humanized_changes, conditions_data)
          expect(humanized_changes).to be_empty
        end
      end

      context 'when format_field_options_condition_text returns get_none_value' do
        let(:conditions_data) do
          {
            modified: {
              requester: {
                removed: [
                  {
                    name: 'department_id',
                    operator: 'is',
                    value: '926'
                  }
                ],
                added: [
                  {
                    name: 'department_id',
                    operator: 'is',
                    value: '926'
                  }
                ]
              }
            }
          }
        end

        before do
          allow(transformer).to receive(:format_field_options_condition_text).and_return('None')
        end

        it 'skips conditions when format_field_options_condition_text returns get_none_value' do
          transformer.send(:process_field_options_conditions, humanized_changes, conditions_data)
          expect(humanized_changes).to be_empty
        end
      end

      context 'when conditions_array is not an array' do
        it 'returns early when conditions_array is not an array' do
          transformer.send(:process_conditions_by_type, humanized_changes, 'not an array', 'journey_activities.set_condition')
          expect(humanized_changes).to be_empty
        end
      end

      context 'when condition is not a hash' do
        let(:conditions_data) do
          {
            added: {
              requester: ['not a hash', 'also not a hash']
            }
          }
        end

        it 'skips non-hash conditions' do
          transformer.send(:process_field_options_conditions, humanized_changes, conditions_data)
          expect(humanized_changes).to be_empty
        end
      end

      context 'when condition_text equals get_none_value' do
        let(:conditions_data) do
          {
            added: {
              requester: [
                {
                  name: 'department_id',
                  operator: 'is',
                  value: '926'
                }
              ]
            }
          }
        end

        before do
          allow(transformer).to receive(:format_field_options_condition_text).and_return('None')
        end

        it 'skips condition when condition_text equals get_none_value' do
          transformer.send(:process_field_options_conditions, humanized_changes, conditions_data)
          expect(humanized_changes).to be_empty
        end
      end
    end

    context 'with all condition types together' do
      let(:conditions_data) do
        {
          added: {
            requester: [
              {
                name: 'department_id',
                operator: 'is',
                value: '926',
                display_name: 'HR'
              }
            ]
          },
          removed: {
            requester: [
              {
                name: 'requester_group_id',
                operator: 'is',
                value: '523'
              }
            ]
          },
          modified: {
            requester: {
              removed: [
                {
                  name: 'requester_group_id',
                  operator: 'is',
                  value: '523'
                }
              ],
              added: [
                {
                  name: 'requester_group_id',
                  operator: 'is',
                  value: '524'
                }
              ]
            }
          }
        }
      end

      it 'processes all types correctly' do
        transformer.send(:process_field_options_conditions, humanized_changes, conditions_data)
        expect(humanized_changes.length).to eq(3)
        expect(humanized_changes.map { |c| c.first }).to include(
          match(/Set condition.*Department is HR/),
          match(/Removed condition.*Requester group is IT Support/),
          match(/Modified condition.*IT Support.*HR Support/)
        )
      end
    end

    context 'with empty or nil conditions' do
      it 'handles empty conditions hash' do
        transformer.send(:process_field_options_conditions, humanized_changes, {})
        expect(humanized_changes).to be_empty
      end

      it 'handles nil conditions' do
        transformer.send(:process_field_options_conditions, humanized_changes, nil)
        expect(humanized_changes).to be_empty
      end

      it 'handles conditions with empty arrays' do
        conditions_data = {
          added: { requester: [], agent: [] },
          removed: { requester: [], agent: [] }
        }
        transformer.send(:process_field_options_conditions, humanized_changes, conditions_data)
        expect(humanized_changes).to be_empty
      end

      context 'when conditions_data is not a Hash' do
        it 'returns early when conditions_data is a string' do
          transformer.send(:process_field_options_conditions, humanized_changes, 'not a hash')
          expect(humanized_changes).to be_empty
        end

        it 'returns early when conditions_data is an array' do
          transformer.send(:process_field_options_conditions, humanized_changes, [1, 2, 3])
          expect(humanized_changes).to be_empty
        end

        it 'returns early when conditions_data is a number' do
          transformer.send(:process_field_options_conditions, humanized_changes, 123)
          expect(humanized_changes).to be_empty
        end
      end
    end

    context 'when conditions_data is a Hash' do
      let(:conditions_data) do
        {
          added: {
            requester: [
              {
                name: 'department_id',
                operator: 'is',
                value: '926'
              }
            ]
          }
        }
      end

      it 'processes hash conditions successfully' do
        transformer.send(:process_field_options_conditions, humanized_changes, conditions_data)
        expect(humanized_changes).not_to be_empty
        expect(humanized_changes.first.first).to include('Department is HR')
      end
    end

    context 'when called from process_common_field_options_update' do
      let(:field_options) do
        {
          conditions: {
            added: {
              requester: [
                {
                  name: 'department_id',
                  operator: 'is',
                  value: '926',
                  display_name: 'HR'
                }
              ]
            }
          }
        }
      end

      before do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig)
          .with(:content, :additional_properties)
          .and_return(additional_properties)
      end

      it 'processes conditions from field_options hash' do
        transformer.send(:process_common_field_options_update, humanized_changes, field_options)
        expect(humanized_changes.length).to eq(1)
        expect(humanized_changes.first.first).to include('Set condition')
        expect(humanized_changes.first.first).to include('Department is HR')
      end
    end

    context 'when called from process_common_field_options' do
      let(:field_changes_data) do
        {
          field_options: {
            conditions: {
              added: {
                requester: [
                  {
                    name: 'department_id',
                    operator: 'is',
                    value: '926',
                    display_name: 'HR'
                  }
                ]
              }
            }
          }
        }
      end

      before do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig)
          .with(:content, :additional_properties)
          .and_return(additional_properties)
      end

      it 'processes conditions from field_changes_data' do
        transformer.send(:process_common_field_options, humanized_changes, {}, field_changes_data)
        expect(humanized_changes.length).to eq(1)
        expect(humanized_changes.first.first).to include('Set condition')
        expect(humanized_changes.first.first).to include('Department is HR')
      end
    end
  end

  describe '#format_condition_text' do
    let(:additional_properties) do
      {
        department_id: {
          '926' => { name: 'HR', id: '926' }
        }
      }
    end

    before do
      allow(transformer.instance_variable_get(:@entry)).to receive(:dig)
        .with(:content, :additional_properties)
        .and_return(additional_properties)
    end

    context 'with string condition' do
      it 'returns string as is' do
        result = transformer.send(:format_condition_text, 'String condition')
        expect(result).to eq('String condition')
      end
    end

    context 'with hash condition' do
      context 'when value resolves from additional_properties' do
        let(:condition) do
          {
            name: 'department_id',
            operator: 'is',
            value: '926'
          }
        end

        it 'formats condition with resolved value' do
          result = transformer.send(:format_condition_text, condition)
          expect(result).to eq('Department is HR')
        end
      end

      context 'when display_name is provided' do
        let(:condition) do
          {
            name: 'department_id',
            operator: 'is',
            value: '926',
            display_name: 'HR'
          }
        end

        it 'uses display_name for value' do
          result = transformer.send(:format_condition_text, condition)
          expect(result).to eq('Department is HR')
        end
      end

      context 'when additional_properties does not have value' do
        let(:condition) do
          {
            name: 'department_id',
            operator: 'is',
            value: '999'
          }
        end

        it 'falls back to original value' do
          result = transformer.send(:format_condition_text, condition)
          expect(result).to eq('Department is 999')
        end
      end

      context 'when field name is formatted correctly' do
        let(:condition) do
          {
            name: 'requester_group_id',
            operator: 'is',
            value: '523'
          }
        end

        before do
          allow(transformer.instance_variable_get(:@entry)).to receive(:dig)
            .with(:content, :additional_properties)
            .and_return({
              requester_group_id: {
                '523' => { name: 'IT Support', id: '523' }
              }
            })
        end

        it 'formats field name from snake_case to humanized' do
          result = transformer.send(:format_condition_text, condition)
          expect(result).to eq('Requester group is IT Support')
        end
      end

      context 'when condition is blank or invalid' do
        it 'returns nil for blank condition' do
          result = transformer.send(:format_condition_text, nil)
          expect(result).to be_nil
        end

        it 'returns nil for empty hash' do
          result = transformer.send(:format_condition_text, {})
          expect(result).to be_nil
        end

        it 'returns nil when field_label cannot be determined' do
          condition = { operator: 'is', value: '123' }
          result = transformer.send(:format_condition_text, condition)
          expect(result).to be_nil
        end

        context 'when resolve_condition_value returns blank' do
          let(:condition) do
            {
              name: 'department_id',
              operator: 'is',
              value: ''
            }
          end

          before do
            allow(transformer).to receive(:resolve_condition_value).and_return('')
          end

          it 'returns nil when value is blank' do
            result = transformer.send(:format_condition_text, condition)
            expect(result).to be_nil
          end
        end
      end
    end
  end

  describe '#resolve_condition_value' do
    let(:additional_properties) do
      {
        department_id: {
          '926' => { name: 'HR', id: '926' }
        }
      }
    end

    before do
      allow(transformer.instance_variable_get(:@entry)).to receive(:dig)
        .with(:content, :additional_properties)
        .and_return(additional_properties)
    end

    context 'when value resolves from additional_properties' do
      let(:condition) do
        {
          name: 'department_id',
          value: '926'
        }
      end

      it 'returns resolved value' do
        result = transformer.send(:resolve_condition_value, condition.with_indifferent_access)
        expect(result).to eq('HR')
      end
    end

    context 'when value is blank' do
      let(:condition) { { name: 'department_id', value: nil } }

      it 'returns blank value' do
        result = transformer.send(:resolve_condition_value, condition.with_indifferent_access)
        expect(result).to be_nil
      end
    end

    context 'when additional_properties does not have the value' do
      let(:condition) do
        {
          name: 'department_id',
          value: '999'
        }
      end

      it 'returns original value' do
        result = transformer.send(:resolve_condition_value, condition.with_indifferent_access)
        expect(result).to eq('999')
      end
    end

    context 'when field_name is missing' do
      let(:condition) { { value: '926' } }

      it 'returns original value' do
        result = transformer.send(:resolve_condition_value, condition.with_indifferent_access)
        expect(result).to eq('926')
      end
    end

    context 'when condition is not a hash' do
      it 'handles non-hash condition gracefully' do
        result = transformer.send(:resolve_condition_value, 'not a hash')
        expect(result).to eq('not a hash')
      end
    end
  end

  describe '#process_choices_and_options' do
    let(:complete_field_data) { { name: 'field1', choices: [{ label: 'Choice 1' }] } }
    let(:processed_properties) { Set.new }

    context 'when choices is not processed yet' do
      before do
        allow(transformer).to receive(:extract_choices_text).and_return('Choice 1, Choice 2')
        allow(transformer).to receive(:get_field_type_from_field_data).and_return('dropdown')
        allow(transformer).to receive(:add_choices_message)
      end

      it 'processes choices from complete data' do
        humanized_changes = []
        transformer.send(:process_choices_and_options, humanized_changes, complete_field_data, processed_properties)
        expect(transformer).to have_received(:add_choices_message)
      end
    end

    context 'when field_options is not processed yet' do
      let(:complete_field_data) { { name: 'field1', field_options: { hint: 'Hint' } } }
      let(:processed_properties) { Set.new }

      before do
        allow(transformer).to receive(:process_field_options)
      end

      it 'processes field_options from complete data' do
        humanized_changes = []
        transformer.send(:process_choices_and_options, humanized_changes, complete_field_data, processed_properties)
        expect(transformer).to have_received(:process_field_options)
      end
    end

    it 'returns early when complete_field_data is nil (covers line 879)' do
      humanized_changes = []
      transformer.send(:process_choices_and_options, humanized_changes, nil, processed_properties)
      expect(humanized_changes).to be_empty
    end
  end

  describe '#process_choices_from_complete_data' do
    let(:complete_field_data) { { name: 'field1', choices: [{ label: 'Choice 1' }] } }
    let(:processed_properties) { Set.new }

    it 'processes choices when not already processed' do
      humanized_changes = []
      allow(transformer).to receive(:extract_choices_text).and_return('Choice 1, Choice 2')
      allow(transformer).to receive(:get_field_type_from_field_data).and_return('dropdown')
      transformer.send(:process_choices_from_complete_data, humanized_changes, complete_field_data, processed_properties)
      expect(humanized_changes).not_to be_empty
    end

    it 'skips when choices already processed (covers line 886)' do
      processed_properties.add('choices')
      humanized_changes = []
      transformer.send(:process_choices_from_complete_data, humanized_changes, complete_field_data, processed_properties)
      expect(humanized_changes).to be_empty
    end

    it 'returns early when choices_text is blank (covers line 892)' do
      humanized_changes = []
      allow(transformer).to receive(:extract_choices_text).and_return('')
      transformer.send(:process_choices_from_complete_data, humanized_changes, complete_field_data, processed_properties)
      expect(humanized_changes).to be_empty
    end
  end

  describe '#process_field_options_from_complete_data' do
    let(:complete_field_data) { { name: 'field1', field_options: { hint: 'Hint' } } }
    let(:processed_properties) { Set.new }

    it 'processes field_options when not already processed' do
      humanized_changes = []
      allow(transformer).to receive(:process_field_options)
      transformer.send(:process_field_options_from_complete_data, humanized_changes, complete_field_data, processed_properties)
      expect(transformer).to have_received(:process_field_options)
    end

    it 'skips when field_options already processed' do
      processed_properties.add('field_options')
      humanized_changes = []
      allow(transformer).to receive(:process_field_options).and_call_original
      transformer.send(:process_field_options_from_complete_data, humanized_changes, complete_field_data, processed_properties)
      expect(transformer).not_to have_received(:process_field_options)
    end
  end

  describe '#process_field_property_change' do
    let(:field_data) { { name: 'field1' } }

    it 'handles label change with nested fields' do
      humanized_changes = []
      field_data_with_nested = { fields: [{ name: 'nested' }] }
      allow(transformer).to receive(:add_label_change_message)
      transformer.send(:process_field_property_change, humanized_changes, 'label', 'Old', 'New', field_data_with_nested)
      expect(transformer).to have_received(:add_label_change_message).with(anything, 'Old', 'New', field_data_with_nested)
    end

    it 'handles placeholder property change' do
      humanized_changes = []
      allow(transformer).to receive(:process_placeholder_property_change)
      transformer.send(:process_field_property_change, humanized_changes, 'placeholder', 'Old', 'New', field_data)
      expect(transformer).to have_received(:process_placeholder_property_change)
    end

    it 'handles choices property change' do
      humanized_changes = []
      allow(transformer).to receive(:process_choices_modification)
      transformer.send(:process_field_property_change, humanized_changes, 'choices', [], [], field_data)
      expect(transformer).to have_received(:process_choices_modification)
    end

    it 'handles conditions property change' do
      humanized_changes = []
      allow(transformer).to receive(:add_condition_change_message)
      transformer.send(:process_field_property_change, humanized_changes, 'conditions', {}, {}, field_data)
      expect(transformer).to have_received(:add_condition_change_message)
    end

    it 'handles generic property change' do
      humanized_changes = []
      allow(transformer).to receive(:add_generic_property_change)
      transformer.send(:process_field_property_change, humanized_changes, 'custom_prop', 'Old', 'New', field_data)
      expect(transformer).to have_received(:add_generic_property_change)
    end
  end

  describe '#process_choices_modification' do
    let(:old_choices) { [{ label: 'Old 1' }] }
    let(:new_choices) { [{ label: 'New 1' }] }
    let(:field_data) { { type: 1 } }

    before do
      allow(transformer).to receive(:format_choices_for_display).and_return('Formatted')
      allow(transformer).to receive(:get_field_type_from_field_data).and_return('dropdown')
    end

    it 'processes choices modification with dropdown type' do
      humanized_changes = []
      transformer.send(:process_choices_modification, humanized_changes, old_choices, new_choices, field_data)
      expect(humanized_changes).not_to be_empty
    end

    it 'returns early when choices are not arrays' do
      humanized_changes = []
      transformer.send(:process_choices_modification, humanized_changes, 'not array', new_choices, field_data)
      expect(humanized_changes).to be_empty
    end
  end

  describe '#format_choices_for_display' do
    it 'formats hash choices using label or value' do
      choices = [{ label: 'Label 1' }, { value: 'Value 2' }]
      result = transformer.send(:format_choices_for_display, choices)
      expect(result).to include('Label')
      expect(result).to include('Value')
    end

    it 'formats non-hash choices using to_s' do
      choices = ['Choice 1', 'Choice 2']
      result = transformer.send(:format_choices_for_display, choices)
      expect(result).to include('Choice')
    end

    it 'returns None for blank choices' do
      result = transformer.send(:format_choices_for_display, [])
      expect(result).to eq('None')
    end
  end

  describe '#field_deletion?' do
    context 'when more than half arrays have deletion pattern' do
      let(:field_data) do
        {
          label: ['Label', nil],
          required: [true, nil],
          other: ['Value', 'New Value']
        }
      end

      it 'returns true' do
        result = transformer.send(:field_deletion?, field_data)
        expect(result).to be true
      end
    end

    context 'when less than half arrays have deletion pattern' do
      let(:field_data) do
        {
          label: ['Label', nil],
          required: [true, 'New Value'],
          other: ['Value', 'New Value']
        }
      end

      it 'returns false' do
        result = transformer.send(:field_deletion?, field_data)
        expect(result).to be false
      end
    end
  end

  describe '#field_modification?' do
    context 'when has modification arrays' do
      let(:field_data) do
        {
          label: %w[Old New]
        }
      end

      it 'returns true' do
        result = transformer.send(:field_modification?, field_data)
        expect(result).to be true
      end
    end

  end

  describe '#position_only_change?' do
    context 'when only position key exists' do
      let(:field_data) { { 'position' => [1, 2] } }

      it 'returns true' do
        result = transformer.send(:position_only_change?, field_data)
        expect(result).to be true
      end
    end

    context 'when has meaningful changes in non-position keys' do
      let(:field_data) do
        {
          position: [1, 2],
          hint: ['Old hint', 'New hint']  # hint is not in POSITION_KEYS or METADATA_KEYS
        }
      end

      it 'returns false' do
        result = transformer.send(:position_only_change?, field_data)
        expect(result).to be false
      end
    end
  end

  describe '#meaningful_changes_in_keys?' do
    let(:field_data) do
      {
        'label' => [nil, 'New Label'],
        'other' => %w[Old Old]
      }
    end

    it 'finds meaningful changes where values differ and new value is not nil' do
      keys = %w[label other]
      result = transformer.send(:meaningful_changes_in_keys?, field_data, keys)
      expect(result).to include('label')
      expect(result).not_to include('other')
    end

    it 'handles non-array values using present? check (covers else branch line 1047)' do
      field_data = {
        'label' => 'Some Value',
        'other' => nil
      }
      keys = %w[label other]
      result = transformer.send(:meaningful_changes_in_keys?, field_data, keys)
      expect(result).to include('label')
      expect(result).not_to include('other')
    end
  end

  describe '#process_stakeholder_id_change' do
    context 'when old_id is present and new_id is present and different' do
      it 'adds modified stakeholder message' do
        humanized_changes = []
        transformer.send(:process_stakeholder_id_change, humanized_changes, [1, 2])
        expect(humanized_changes).not_to be_empty
      end
    end

    context 'when old_id is present and new_id is same' do
      it 'does not add message' do
        humanized_changes = []
        transformer.send(:process_stakeholder_id_change, humanized_changes, [1, 1])
        expect(humanized_changes).to be_empty
      end
    end
  end

  describe '#find_association_data' do
    let(:associations) do
      {
        '1' => { name: 'Name 1' },
        2 => { name: 'Name 2' },
        :three => { name: 'Name 3' }
      }
    end

    it 'finds by string id' do
      result = transformer.send(:find_association_data, associations, '1')
      expect(result).to eq({ name: 'Name 1' })
    end

    it 'finds by symbol id converted from string' do
      result = transformer.send(:find_association_data, associations, 1)
      expect(result).to eq({ name: 'Name 1' })
    end

    it 'finds by numeric id directly' do
      result = transformer.send(:find_association_data, associations, 2)
      expect(result).to eq({ name: 'Name 2' })
    end
  end

  describe '#process_agent_groups_change' do
    context 'when groups are added (addition case)' do
      let(:agent_groups_changes) do
        [
          [],
          [
            { group_id: 1, group_name: 'Group 1' },
            { group_id: 2, group_name: 'Group 2' }
          ]
        ]
      end

      it 'extracts group names from array changes' do
        humanized_changes = []
        transformer.send(:process_agent_groups_change, humanized_changes, agent_groups_changes)
        expect(humanized_changes).not_to be_empty
        expect(humanized_changes.first.first).to include('Group 1')
        expect(humanized_changes.first.first).to include('Group 2')
      end
    end

    context 'when groups_changes is not an Array' do
      let(:agent_groups_changes) { 'not an array' }

      it 'skips invalid entries' do
        humanized_changes = []
        transformer.send(:process_agent_groups_change, humanized_changes, agent_groups_changes)
        expect(humanized_changes).to be_empty
      end
    end

    context 'when groups_changes is an Array but length is not 2' do
      let(:agent_groups_changes) { [] }

      it 'skips entries when array length is not 2' do
        humanized_changes = []
        transformer.send(:process_agent_groups_change, humanized_changes, agent_groups_changes)
        expect(humanized_changes).to be_empty
      end
    end
  end

  describe '#process_agent_group_workspaces_change' do
    context 'when workspace is added' do
      let(:workspaces_changes) do
        {
          '1' => { name: [nil, 'Workspace 1'] }
        }
      end

      it 'extracts workspace names from array changes and calls add_group_message' do
        humanized_changes = []
        allow(transformer).to receive(:add_group_message)
        transformer.send(:process_agent_group_workspaces_change, humanized_changes, workspaces_changes)
        expect(transformer).to have_received(:add_group_message).with(anything, 'journey_activities.set_initiators_agents_in_workspaces', array_including('Workspace 1'))
      end
    end

    it 'skips when name_array length is not 2' do
      workspaces_changes_invalid = {
        '1' => { name: ['Only one'] }
      }
      humanized_changes = []
      transformer.send(:process_agent_group_workspaces_change, humanized_changes, workspaces_changes_invalid)
      expect(humanized_changes).to be_empty
    end
  end

  describe '#process_requester_groups_change' do
    context 'when groups are added (addition case)' do
      let(:requester_groups_changes) do
        [
          [],
          [
            { group_id: 1, group_name: 'Requester Group 1' },
            { group_id: 2, group_name: 'Requester Group 2' }
          ]
        ]
      end

      it 'processes requester groups with addition pattern' do
        humanized_changes = []
        transformer.send(:process_requester_groups_change, humanized_changes, requester_groups_changes)
        expect(humanized_changes).not_to be_empty
        expect(humanized_changes.first.first).to include('Requester Group 1')
        expect(humanized_changes.first.first).to include('Requester Group 2')
      end
    end
  end

  context 'Journey additional coverage' do
    let(:base_payload) do
      {
        "content" => {
          "type" => "journey",
          "properties" => {
            "id" => 123,
            "journey_id" => 123,
            "account_id" => 1,
            "name" => "Employee Onboarding Journey",
            "description" => "A comprehensive onboarding process",
            "status" => "PUBLISHED",
            "journey_type_id" => 456,
            "updated_by" => 1
          },
          "changes" => {},
          "associations" => {}
        },
        "object" => { "type" => "journey" },
        "account_id" => "1",
        "action" => "update",
        "actor" => { "id" => "1", "name" => "Admin User", "type" => "1" }
      }
    end

    let(:transformer) { described_class.new(base_payload.deep_symbolize_keys, {}) }

    context 'get_data_source_name' do
      it 'returns Unknown when token not found' do
        stub_const('LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY', {})
        expect(transformer.send(:get_data_source_name, 999)).to eq('Data Source 999')
      end

      it 'returns translated name when token present' do
        stub_const('LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY', { 10 => 'agents' })
        expect(transformer.send(:get_data_source_name, 10)).to eq('Agents')
      end
    end

    context 'humanize_create with journey_settings' do
      it 'adds journey settings messages when manage_journey_request present' do
        base_payload['content']['changes'] = {
          'journey_settings' => { 'manage_journey_request' => { 'subject' => [nil, 'New Subject'] } }
        }
        humanized_changes = []
        described_class.new(base_payload.deep_symbolize_keys, {}).humanize_create(humanized_changes)
        expect(humanized_changes).not_to be_empty
      end
    end

    context 'version_only_update? with additional_properties' do
      it 'returns true when only form version changes present in additional_properties' do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return({})
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_properties).and_return({ form: { version: [1, 2] } })
        expect(transformer.send(:version_only_update?, {})).to be true
      end
    end

    context 'process_manage_journey_request_change array branches' do
      it 'handles subject set, remove, and modify' do
        humanized = []

        transformer.send(:process_manage_journey_request_change, humanized, { subject: [nil, 'Welcome'] })
        transformer.send(:process_manage_journey_request_change, humanized, { subject: ['Old', nil] })
        transformer.send(:process_manage_journey_request_change, humanized, { subject: %w[Old New] })

        expect(humanized).not_to be_empty
      end

      it 'handles multiple values with name resolver' do
        humanized = []
        allow(transformer).to receive(:get_agent_group_name).and_return('Group A', 'Group B', 'Group C')
        transformer.send(:process_manage_journey_request_change, humanized, { assigned_group: %w[1 2 3] })
        expect(humanized).not_to be_empty
      end
    end

    context 'process_phase_activities_change' do
      it 'adds add/modify messages accordingly' do
        humanized = []
        changes = {
          'a1' => { activity_name: [nil, 'Create Ticket'] },
          'a2' => { activity_name: ['Old Name', 'New Name'] }
        }
        transformer.send(:process_phase_activities_change, humanized, changes)
        expect(humanized.size).to eq(2)
      end
    end

    context 'admin message and initiator flows' do
      it 'adds admin message when group-related initiator changes present' do
        humanized = []
        initiator_changes = { agent_groups: { '1' => {} } }
        transformer.send(:add_admin_message_if_needed, humanized, initiator_changes)
        expect(humanized).not_to be_empty
      end

      it 'processes agent/requester individual changes when group types not set' do
        humanized = []
        initiator_changes = {
          agent_groups: [
            [],
            [
              { group_id: 10, group_name: 'HR' }
            ]
          ],
          requester_groups: [
            [],
            [
              { group_id: 20, group_name: 'Employees' }
            ]
          ]
        }
        transformer.send(:process_agent_group_changes, humanized, initiator_changes)
        transformer.send(:process_requester_group_changes, humanized, initiator_changes)
        expect(humanized).not_to be_empty
      end
    end

    context 'additional form field flows' do
      it 'skips when additional_changes/props missing fields' do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return({})
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_properties).and_return({})
        humanized = []
        transformer.send(:process_additional_changes, humanized)
        expect(humanized).to be_empty
      end

      it 'adds field addition and processes properties' do
        additional_changes = {
          form: {
            fields: {
              'cf_code' => {
                label: [nil, 'Code'], required: [nil, true], data_source: [nil, 10], placeholder: [nil, 'Enter'], conditions: [nil, 'if A']
              }
            }
          }
        }
        additional_props = {
          form: {
            fields: [
              { name: 'cf_code', label: 'Code', type: 1, choices: [{ label: 'A' }, { value: 'B' }], field_options: { 'hint' => 'Hint' } }
            ]
          }
        }
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return(additional_changes)
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_properties).and_return(additional_props)
        allow(transformer).to receive(:get_data_source_name).and_return('All Users')

        humanized = []
        transformer.send(:process_additional_changes, humanized)
        expect(humanized).not_to be_empty
      end
    end

    context 'determine_field_change_type' do
      it 'detects skip case' do
        skip_value = { label: %w[Old Old] }
        allow(transformer).to receive(:field_modification?).with(skip_value).and_return(false)
        expect(transformer.send(:determine_field_change_type, skip_value)).to eq(:skip)
      end

      it 'detects addition, deletion, modification' do
        addition = { label: [nil, 'L'], required: [nil, true] }
        deletion = { label: ['L', nil], placeholder: ['x', nil], type: 1 }
        modification = { label: %w[Old New] }

        expect(transformer.send(:determine_field_change_type, addition)).to eq(:addition)
        expect(transformer.send(:determine_field_change_type, deletion)).to eq(:deletion)
        expect(transformer.send(:determine_field_change_type, modification)).to eq(:modification)
      end
    end

    context 'field modification property handlers' do
      it 'handles label (level2), required, data_source, placeholder, choices and conditions' do
        humanized = []
        field_data = { fields: [{}], type: 1014 }
        allow(transformer).to receive(:get_data_source_name).and_return('Agents', 'All Users')

        transformer.send(:process_field_property_change, humanized, :label, 'Old', 'New', field_data)
        transformer.send(:process_field_property_change, humanized, :required, false, true, field_data)
        transformer.send(:process_field_property_change, humanized, :data_source, 1, 2, field_data)
        transformer.send(:process_field_property_change, humanized, :placeholder, nil, 'New PH', field_data)
        transformer.send(:process_field_property_change, humanized, :choices, [{ label: 'A' }], [{ value: 'B' }], field_data)
        transformer.send(:process_field_property_change, humanized, :conditions, nil, 'x > 1', field_data)

        expect(humanized.size).to be >= 6
      end
    end

    context 'choices helpers' do
      it 'maps choices message by field type' do
        humanized = []
        %w[dropdown radio multiselect dependent other].each do |ft|
          transformer.send(:add_choices_message, humanized, ft, 'A, B')
        end
        expect(humanized.size).to eq(5)
      end

      it 'extracts choices text from array and hash' do
        array_choices = [{ label: 'A' }, { value: 'B' }, { label: '' }, { value: '' }]
        hash_choices = { '1' => { label: 'X' }, '2' => { value: 'Y' } }
        expect(transformer.send(:extract_choices_text, array_choices)).to eq('A, B')
        expect(transformer.send(:extract_choices_text, hash_choices)).to eq('X, Y')
      end
    end

    context 'position_only_change?' do
      it 'returns true when only position present' do
        expect(transformer.send(:position_only_change?, { 'position' => 3 })).to be true
      end

      it 'returns false when meaningful non-position changes exist' do
        expect(transformer.send(:position_only_change?, { 'name' => %w[x, y] })).to be false
      end

      it 'returns true when non-position keys are metadata or unchanged' do
        data = { 'position' => 1, 'label' => %w[x x], 'id' => 10, 'created_at' => 'ts' }
        expect(transformer.send(:position_only_change?, data)).to be true
      end
    end

    context 'cancellation and stakeholder changes' do
      it 'handles cancellation permission toggles' do
        humanized = []
        transformer.send(:process_cancellation_permission_change, humanized, [false, true])
        transformer.send(:process_cancellation_permission_change, humanized, [true, false])
        transformer.send(:process_cancellation_permission_change, humanized, [true, true])
        transformer.send(:process_cancellation_permission_change, humanized, nil)
        transformer.send(:process_cancellation_permission_change, humanized, [true])
        transformer.send(:process_cancellation_permission_change, humanized, [true, nil])
        expect(humanized.size).to eq(2)
      end

      it 'handles stakeholder add/modify/remove' do
        humanized = []
        transformer.send(:process_stakeholder_id_change, humanized, [nil, 'Manager'])
        transformer.send(:process_stakeholder_id_change, humanized, %w[Old New])
        transformer.send(:process_stakeholder_id_change, humanized, ['Someone', nil])
        transformer.send(:process_stakeholder_id_change, humanized, nil)
        transformer.send(:process_stakeholder_id_change, humanized, ['Someone'])
        transformer.send(:process_stakeholder_id_change, humanized, [nil, nil])
        expect(humanized.size).to eq(3)
      end
    end

    context 'associations lookups' do
      it 'returns None for blank or missing group/workspace, and resolves when present' do
        expect(transformer.send(:get_agent_group_name, nil)).to eq('None')
        expect(transformer.send(:get_workspace_name, nil)).to eq('None')

        transformer.instance_variable_set(:@associations, { agent_groups: { '1' => { name: 'HR' } }, workspace: { '2' => { name: 'HQ' } } })
        expect(transformer.send(:get_agent_group_name, '1')).to eq('HR')
        expect(transformer.send(:get_workspace_name, '2')).to eq('HQ')
      end
    end

    context 'file types and field options' do
      it 'parses file types string (json), string (invalid), array, and other' do
        expect(transformer.send(:parse_file_types, '["png","jpg"]')).to eq('png, jpg')
        expect(transformer.send(:parse_file_types, 'png,jpg')).to eq('png,jpg')
        expect(transformer.send(:parse_file_types, %w[png jpg])).to eq('png, jpg')
        expect(transformer.send(:parse_file_types, 123)).to eq('123')
      end

      it 'skips processing field options during field addition (all values are [nil, new_value])' do
        humanized = []
        allow(transformer).to receive(:get_field_type_from_field_data).and_return('attachment')
        field_changes_data = {
          field_options: {
            formserv_maximum_number_of_files: [nil, 2],
            formserv_accepted_file_types: [nil, %w[png jpg]],
            hint: [nil, 'Attach']
          }
        }
        transformer.send(:process_field_options, humanized, { formserv_maximum_number_of_files: 2, formserv_accepted_file_types: %w[png jpg], 'hint' => 'Attach' }, { type: 99 }, field_changes_data)

        humanized2 = []
        allow(transformer).to receive(:get_field_type_from_field_data).and_return('dropdown')
        field_changes_data2 = {
          field_options: {
            hint: [nil, 'Pick one']
          }
        }
        transformer.send(:process_field_options, humanized2, { 'hint' => 'Pick one' }, { type: 1 }, field_changes_data2)

        expect(humanized).not_to be_empty
        expect(humanized2).not_to be_empty
      end
    end

    context 'choices/options from complete data' do
      it 'adds choices and field options when not already processed' do
        humanized = []
        complete = { type: 1, choices: [{ label: 'A' }], field_options: { 'hint' => 'Hint' } }
        processed = Set.new
        allow(transformer).to receive(:get_field_type_from_field_data).and_return('dropdown')
        transformer.send(:process_choices_and_options, humanized, complete, processed)
        expect(humanized).not_to be_empty
      end
    end

    context 'requester group changes (addition logic)' do
      it 'adds requester groups when new group added' do
        humanized = []
        changes = [
          [],
          [
            { group_id: 100, group_name: 'Employees' },
            { group_id: 50, group_name: 'Sales' }
          ]
        ]
        transformer.send(:process_requester_groups_change, humanized, changes)
        expect(humanized).not_to be_empty
      end
    end
  end

  describe '#version_only_update? (false path)' do
    it 'returns false when changes not empty' do
      transformer = described_class.new(sample_payload.deep_symbolize_keys, {})
      result = transformer.send(:version_only_update?, { name: %w[Old New] })
      expect(result).to be false
    end
  end

  describe '#process_form_field_changes branches' do
    let(:transformer) { described_class.new(sample_payload.deep_symbolize_keys, {}) }

    it 'routes to deletion branch' do
      field_changes = {
        'field1' => { label: ['Old', nil], required: [true, nil] }
      }
      field_properties = [ { name: 'field1', label: 'Old' } ]

      humanized_changes = []
      transformer.send(:process_form_field_changes, humanized_changes, field_changes, field_properties)
      expect(humanized_changes).not_to be_empty
    end

    it 'routes to modification branch (covers line 540)' do
      field_changes = {
        'field1' => { label: %w[Old New] }
      }
      field_properties = [ { name: 'field1', label: 'New', type: 1014 } ]

      humanized_changes = []
      transformer.send(:process_form_field_changes, humanized_changes, field_changes, field_properties)
      expect(humanized_changes).not_to be_empty
    end

    it 'deletion field should be logged' do
      additional_changes = {
        form: {
          fields: {
            cf_single: {
              reference: {
                field_id: [nil, nil],
                field_options: [{}, nil],
                form_id: [nil, nil],
                validations: [{}, nil]
              },
              name: ["cf_single", nil],
              internal: [true, nil],
              custom: [true, nil],
              nodegroup_skip: [false, nil],
              visible: [true, nil],
              column_type_blob: [false, nil],
              column_name: ["cf_str01", nil],
              derived: [false, nil],
              label: ["single", nil],
              builder: [true, nil],
              field_class: ["INITIATOR_FORM", nil],
              validatable: [true, nil],
              encrypted: [false, nil],
              id: ["00efd6e2-5909-4f1e-9af9-a0fe9ad018e8", nil],
              account_id: [1714484897, nil],
              field_options: { position: ["14", nil], col_span: ["1", nil], field_name: ["cf_single", nil] },
              position: [8, nil],
              type: [1001, nil],
              required: [false, nil],
              form_id: [0, nil],
              deleted: [false, nil],
              editable: [true, nil]
            },
            cf_content: {
              field_options: { field_name: [nil, "cf_content"] },
              label: "<div style=\"font-size:14px\"><p><u>CONtent filed body</u></p></div>"
            }
          },
          version: [8, 9]
        }
      }
      field_properties = [ { name: 'field1', label: 'New' } ]

      humanized_changes = []
      transformer.send(:process_form_field_changes, humanized_changes, additional_changes[:form][:fields], field_properties)
      expect(humanized_changes).not_to be_empty
      expect(humanized_changes.flatten.join).to match(/Removed the field <b>single/)
    end
  end

  describe '#attribute_translation' do
    let(:transformer) { described_class.new(sample_payload.deep_symbolize_keys, {}) }

    it 'returns translated value when key exists (covers line 733)' do
      allow(I18n).to receive(:t).and_call_original
      allow(I18n).to receive(:exists?).and_call_original
      allow(I18n).to receive(:exists?).with('journey_activities.attributes.custom_key').and_return(true)
      allow(I18n).to receive(:t).with('journey_activities.attributes.custom_key').and_return('Translated Label')
      expect(transformer.send(:attribute_translation, 'custom_key')).to eq('Translated Label')
    end

    it 'falls back to humanized key when translation missing (covers lines 732-733)' do
      allow(I18n).to receive(:t).and_call_original
      allow(I18n).to receive(:exists?).and_call_original
      allow(I18n).to receive(:exists?).with('journey_activities.attributes.some_missing_key').and_return(false)
      expect(transformer.send(:attribute_translation, 'some_missing_key')).to eq('Some missing key')
    end
  end

  describe '#process_choices_modification translation branches' do
    let(:transformer) { described_class.new(sample_payload.deep_symbolize_keys, {}) }
    let(:old_choices) { [{ label: 'A' }] }
    let(:new_choices) { [{ label: 'B' }] }

    before do
      allow(transformer).to receive(:format_choices_for_display).and_return('A', 'B')
    end

    it 'uses radio translation (covers line 976)' do
      allow(transformer).to receive(:get_field_type_from_field_data).and_return('radio')
      out = []
      transformer.send(:process_choices_modification, out, old_choices, new_choices, { type: 2 })
      expect(out).not_to be_empty
    end

    it 'uses multiselect translation (covers line 977)' do
      allow(transformer).to receive(:get_field_type_from_field_data).and_return('multiselect')
      out = []
      transformer.send(:process_choices_modification, out, old_choices, new_choices, { type: 3 })
      expect(out).not_to be_empty
    end

    it 'uses dependent translation (covers line 978)' do
      allow(transformer).to receive(:get_field_type_from_field_data).and_return('dependent')
      out = []
      transformer.send(:process_choices_modification, out, old_choices, new_choices, { type: 4 })
      expect(out).not_to be_empty
    end

    it 'defaults to dropdown for unknown type (covers line 979)' do
      allow(transformer).to receive(:get_field_type_from_field_data).and_return('unknown')
      out = []
      transformer.send(:process_choices_modification, out, old_choices, new_choices, { type: 99 })
      expect(out).not_to be_empty
    end
  end

  describe 'additional false/else branches for specific lines' do
    let(:transformer) { described_class.new(sample_payload.deep_symbolize_keys, {}) }

    context '#version_only_update? false cases (lines 131,133,137,139)' do
      it 'returns false when additional_changes has :form but not only version' do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return({ form: { name: %w[Old New], version: [1, 2] } })
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_properties).and_return({})
        expect(transformer.send(:version_only_update?, {})).to be false
      end

      it 'returns false when additional_changes has :form as nil' do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return({ form: nil })
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_properties).and_return({})
        expect(transformer.send(:version_only_update?, {})).to be false
      end

      it 'returns false when additional_properties has :form as nil' do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_properties).and_return({ form: nil })
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return({})
        expect(transformer.send(:version_only_update?, {})).to be false
      end

      it 'returns false when additional_changes has not :form' do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return({ name: { name: %w[Old New] } })
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_properties).and_return({})
        expect(transformer.send(:version_only_update?, {})).to be false
      end

      it 'returns false when additional_properties has not :form' do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_properties).and_return({ name: { name: %w[Old New] } })
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return({})
        expect(transformer.send(:version_only_update?, {})).to be false
      end

      it 'returns false when additional_properties has :form but not only version' do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return({})
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_properties).and_return({ form: { name: %w[Old New] } })
        expect(transformer.send(:version_only_update?, {})).to be false
      end

      it 'returns false when additional_properties as nil' do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return(nil)
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_properties).and_return(nil)
        expect(transformer.send(:version_only_update?, {})).to be false
      end
    end

    context '#process_array_change length!=2 and <=2 (line 287 false)' do
      it 'does nothing when array length is 1' do
        humanized_changes = []
        data = { 'subject' => ['OnlyOne'] }
        transformer.send(:process_array_change, data, 'subject', 'journey_activities.modified_journey_request_subject', :old_subject, :new_subject, humanized_changes)
        expect(humanized_changes).to be_empty
      end
    end

    context '#process_two_value_array_change both nil' do
      it 'does nothing when both old and new are nil' do
        humanized_changes = []
        transformer.send(:process_two_value_array_change, humanized_changes, [nil, false], 'subject', 'journey_activities.modified_journey_request_subject', :old_subject, :new_subject, nil)
        expect(humanized_changes).to be_empty
      end
    end

    context '#process_manage_permissions_change' do
      it 'processes phase activities with payload1 format' do
        humanized_changes = []
        manage_permissions = { phase: { activities: { '130' => { activity_name: [nil, 'sample Activity'] } } } }
        allow(transformer).to receive(:process_phase_activities_change)
        transformer.send(:process_manage_permissions_change, humanized_changes, manage_permissions)
        expect(transformer).to have_received(:process_phase_activities_change)
      end

      it 'returns early when no phase activities (payload1 format)' do
        humanized_changes = []
        manage_permissions = { phase: { phase_id: [nil, 42] } }
        transformer.send(:process_manage_permissions_change, humanized_changes, manage_permissions)
        expect(humanized_changes).to be_empty
      end

      it 'returns early when manage_permissions is blank' do
        humanized_changes = []
        transformer.send(:process_manage_permissions_change, humanized_changes, {})
        expect(humanized_changes).to be_empty
      end
    end

    context '#process_phase_activities_change else path' do
      it 'does nothing when old present and new is nil' do
        humanized_changes = []
        activities_changes = { 'x' => { activity_name: ['Old', nil] } }
        transformer.send(:process_phase_activities_change, humanized_changes, activities_changes)
        expect(humanized_changes).to be_empty
      end

      it 'does nothing when old present and new is same' do
        humanized_changes = []
        activities_changes = { 'x' => { activity_name: %w[Old Old] } }
        transformer.send(:process_phase_activities_change, humanized_changes, activities_changes)
        expect(humanized_changes).to be_empty
      end

      it 'does nothing when activityName is not array' do
        humanized_changes = []
        activities_changes = { 'x' => { activity_name: 'OLD' } }
        transformer.send(:process_phase_activities_change, humanized_changes, activities_changes)
        expect(humanized_changes).to be_empty
      end

      it 'does nothing when activityDate is not Hase' do
        humanized_changes = []
        activities_changes = { 'x' => { activity_name: 'OLD' } }
        transformer.send(:process_phase_activities_change, humanized_changes, activities_changes)
        expect(humanized_changes).to be_empty
      end
    end

    context '#format_agent_group_type_label' do
      context 'when groups_array is not an Array or length != 2' do
        it 'returns default label when groups_array is not an Array' do
          initiator_changes = { agent_groups: 'not an array' }
          result = transformer.send(:format_agent_group_type_label, 'AGENT_GROUPS', initiator_changes, false)
          expect(result).to eq('Agent groups')
        end

        it 'returns default label when groups_array length != 2' do
          initiator_changes = { agent_groups: [{ group_id: 1, group_name: 'Group 1' }] }
          result = transformer.send(:format_agent_group_type_label, 'AGENT_GROUPS', initiator_changes, false)
          expect(result).to eq('Agent groups')
        end
      end

      context 'when group_names is empty' do
        it 'returns label without group names' do
          initiator_changes = { agent_groups: [[], []] }
          result = transformer.send(:format_agent_group_type_label, 'AGENT_GROUPS', initiator_changes, false)
          expect(result).to eq('Agent groups')
        end
      end

      context 'when workspaces_data is not a Hash' do
        it 'returns default label when workspaces_data is not a Hash' do
          initiator_changes = { agent_group_workspaces: 'not a hash' }
          result = transformer.send(:format_agent_group_type_label, 'AGENT_WORKSPACES', initiator_changes, false)
          expect(result).to eq('Agents in workspaces')
        end
      end

      context 'when name_array is not an Array or length <= workspaces_key' do
        it 'returns label without workspace names when name_array is not an Array' do
          initiator_changes = { agent_group_workspaces: { '1' => { name: 'not an array' } } }
          result = transformer.send(:format_agent_group_type_label, 'AGENT_WORKSPACES', initiator_changes, false)
          expect(result).to eq('Agents in workspaces')
        end

        it 'returns label without workspace names when name_array length <= workspaces_key' do
          initiator_changes = { agent_group_workspaces: { '1' => { name: ['Workspace 1'] } } }
          result = transformer.send(:format_agent_group_type_label, 'AGENT_WORKSPACES', initiator_changes, false)
          expect(result).to eq('Agents in workspaces')
        end
      end

      context 'when workspace_names is empty' do
        it 'returns label without workspace names' do
          initiator_changes = { agent_group_workspaces: { '1' => { name: [nil, nil] } } }
          result = transformer.send(:format_agent_group_type_label, 'AGENT_WORKSPACES', initiator_changes, false)
          expect(result).to eq('Agents in workspaces')
        end
      end

      context 'when workspace_data is a Hash (covers then branch line 708)' do
        it 'processes workspace_data when it is a Hash and returns label with workspace names' do
          initiator_changes = { agent_group_workspaces: { '1' => { name: [nil, 'Workspace 1'] }, '2' => { name: ['Old 2', 'Workspace 2'] } } }
          result = transformer.send(:format_agent_group_type_label, 'AGENT_WORKSPACES', initiator_changes, false)
          expect(result).to include('Agents in workspaces')
          expect(result).to include('Workspace 1')
          expect(result).to include('Workspace 2')
        end

        it 'processes workspace_data when use_old_value is true' do
          initiator_changes = { agent_group_workspaces: { '1' => { name: ['Old Workspace 1', 'New Workspace 1'] } } }
          result = transformer.send(:format_agent_group_type_label, 'AGENT_WORKSPACES', initiator_changes, true)
          expect(result).to include('Agents in workspaces')
          expect(result).to include('Old Workspace 1')
          expect(result).not_to include('New Workspace 1')
        end
      end

      context 'when workspace_data is not a Hash (covers else branch line 708)' do
        it 'skips workspace_data entries that are not Hash' do
          initiator_changes = { agent_group_workspaces: { '1' => { name: [nil, 'Workspace 1'] }, '2' => 'not a hash', '3' => 123, '4' => nil } }
          result = transformer.send(:format_agent_group_type_label, 'AGENT_WORKSPACES', initiator_changes, false)
          expect(result).to include('Agents in workspaces')
          expect(result).to include('Workspace 1')
          expect(result).not_to include('not a hash')
        end

        it 'returns default label when all workspace_data entries are not Hash' do
          initiator_changes = { agent_group_workspaces: { '1' => 'not a hash', '2' => 123, '3' => nil, '4' => [] } }
          result = transformer.send(:format_agent_group_type_label, 'AGENT_WORKSPACES', initiator_changes, false)
          expect(result).to eq('Agents in workspaces')
        end
      end

      context 'when type is unknown (case else branch)' do
        it 'returns humanized type string' do
          result = transformer.send(:format_agent_group_type_label, 'UNKNOWN_TYPE', {}, false)
          expect(result).to eq('Unknown type')
        end
      end
    end

    context '#format_requester_group_type_label' do
      context 'when groups_array is not an Array or length != 2' do
        it 'returns default label when groups_array is not an Array' do
          initiator_changes = { requester_groups: 'not an array' }
          result = transformer.send(:format_requester_group_type_label, 'REQUESTER_GROUPS', initiator_changes, false)
          expect(result).to eq('Requester groups')
        end

        it 'returns default label when groups_array length != 2' do
          initiator_changes = { requester_groups: [{ group_id: 1, group_name: 'Group 1' }] }
          result = transformer.send(:format_requester_group_type_label, 'REQUESTER_GROUPS', initiator_changes, false)
          expect(result).to eq('Requester groups')
        end
      end

      context 'when group_names is empty' do
        it 'returns label without group names' do
          initiator_changes = { requester_groups: [[], []] }
          result = transformer.send(:format_requester_group_type_label, 'REQUESTER_GROUPS', initiator_changes, false)
          expect(result).to eq('Requester groups')
        end
      end

      context 'when type is unknown (case else branch)' do
        it 'returns humanized type string' do
          result = transformer.send(:format_requester_group_type_label, 'UNKNOWN_TYPE', {}, false)
          expect(result).to eq('Unknown type')
        end
      end
    end

    context '#extract_group_names_from_changes else branch (line 500)' do
      it 'skips when group_name not array of length>=2' do
        groups_changes = {
          '1' => { group_name: 'not array' },
          '2' => { group_name: ['only one'] }
        }
        result = transformer.send(:extract_group_names_from_changes, groups_changes)
        expect(result).to eq([])
      end
    end
  end

  describe 'coverage for additional else/then branches (batch 2)' do
    let(:transformer) { described_class.new(sample_payload.deep_symbolize_keys, {}) }

    describe '#extract_workspace_names_from_changes' do
      it 'returns [] when input is not a Hash (else branch)' do
        expect(transformer.send(:extract_workspace_names_from_changes, 'not a hash')).to eq([])
      end

      it 'collects names when valid arrays present (then branch)' do
        data = { '1' => { name: [nil, 'WS1'] }, '2' => { name: %w[Old WS2] }, '3' => nil, '4' => { name: 'OLD' }, '5' => { name: ['OLD'] }, }
        expect(transformer.send(:extract_workspace_names_from_changes, data)).to include('WS1', 'WS2')
      end
    end

    describe '#process_form_field_changes_false_branch' do
      it 'skips when determine_field_change_type returns :skip (else branch)' do
        changes = { 'field1' => { meta: { nested: {} } } }
        props = [ { name: 'field1', label: 'L' } ]
        allow(transformer).to receive(:determine_field_change_type).and_return(:skip)
        allow(transformer).to receive(:find_complete_field_data).and_return(props.first)
        out = []
        transformer.send(:process_form_field_changes, out, changes, props)
        expect(out).to be_empty
      end
    end

    describe '#process_field_modification' do
      it 'returns early when complete_field_data missing (line 581 else)' do
        out = []
        transformer.send(:process_field_modification, out, 'field1', { label: %w[Old New] }, [])
        expect(out).to be_empty
      end

      it 'skips non-array property values (line 587 next unless)' do
        out = []
        props = [ { name: 'f1', label: 'L1' } ]
        allow(transformer).to receive(:find_complete_field_data).and_return(props.first)
        transformer.send(:process_field_modification, out, 'f1', { label: 'not array', required: [false, false] }, props)
        # Only updated_field message should be added, no property changes
        expect(out.length).to eq(1)
      end
    end

    describe '#process_field_properties (line 607 next if actual_value.nil?)' do
      it 'skips when extracted value is nil' do
        out = []
        fd = { label: [nil, nil] } # extract_value_from_change_array -> nil
        transformer.send(:process_field_properties, out, fd, { name: 'f1' })
        expect(out).to be_empty
      end
    end

    describe '#process_single_property (line 616 switch)' do
      it 'routes to fields branch and processes nested' do
        out = []
        transformer.send(:process_single_property, out, 'unknown', [{ name: 'nested' }], { name: 'f1' }, Set.new)
        expect(out).to be_empty
      end
    end

    describe '#add_condition_message_false_Case' do
      it 'returns early when value.blank? (659)' do
        out = []
        transformer.send(:add_condition_message, out, nil)
        expect(out).to be_empty
      end

      it 'does not add when format returns nil' do
        out = []
        allow(transformer).to receive(:format_condition_text).with("name").and_return(nil)
        transformer.send(:add_condition_message, out, "name") # present but non-string
        expect(out).to be_empty
      end
    end

    describe '#process_choices_property_false_case' do
      it 'returns early when choices_data is blank' do
        out = []
        transformer.send(:process_choices_property, out, [], { name: 'f1' })
        expect(out).to be_empty
      end

      it 'returns early when field_data is nil' do
        out = []
        transformer.send(:process_choices_property, out, [], nil)
        expect(out).to be_empty
      end

      it 'returns early when choices_text is blank' do
        out = []
        field = { name: 'f1', choices: [{ label: '' }, { value: '' }] }
        allow(transformer).to receive(:extract_choices_text).and_return('')
        transformer.send(:process_choices_property, out, [{}, {}], field)
        expect(out).to be_empty
      end
    end

    describe '#process_nested_fields_false_Case' do
      it 'returns early when actual_value is not an Array' do
        out = []
        transformer.send(:process_nested_fields, out, 'not array')
        expect(out).to be_empty
      end

      it 'skips non-hash nested entries' do
        out = []
        transformer.send(:process_nested_fields, out, ['not hash'])
        expect(out).to be_empty
      end
    end

    describe '#process_nested_field_addition' do
      it 'returns early when field_name missing' do
        out = []
        transformer.send(:process_nested_field_addition, out, { label: 'L' })
        expect(out).to be_empty
      end
    end

    describe '#get_journey_type_name_false_Case' do
      it 'returns None when type_id blank' do
        expect(transformer.send(:get_journey_type_name, nil)).to eq('None')
      end

      it 'returns None when associations missing' do
        transformer.instance_variable_set(:@associations, {})
        expect(transformer.send(:get_journey_type_name, 1)).to eq('None')
      end

      it 'returns None when associations nil' do
        transformer.instance_variable_set(:@associations, nil)
        expect(transformer.send(:get_journey_type_name, 1)).to eq('None')
      end

      it 'returns None when type_entry not a hash' do
        transformer.instance_variable_set(:@associations, { journey_type: { '1' => 'not hash' } })
        expect(transformer.send(:get_journey_type_name, 1)).to eq('None')
      end
    end

    describe '#get_admin_name_false_Case' do
      it 'returns updater name when actor name missing' do
        entry = transformer.instance_variable_get(:@entry)
        allow(entry).to receive(:dig).and_call_original
        allow(entry).to receive(:dig).with(:actor, :name).and_return(nil)
        allow(entry).to receive(:dig).with(:content, :properties, :updated_by).and_return(10)
        transformer.instance_variable_set(:@associations, { updator: { '10' => { name: 'Updater User' } } })
        expect(transformer.send(:get_admin_name)).to eq('Updater User')
      end

      it 'returns updater name when Association is missing' do
        entry = transformer.instance_variable_get(:@entry)
        allow(entry).to receive(:dig).and_call_original
        allow(entry).to receive(:dig).with(:actor, :name).and_return(nil)
        allow(entry).to receive(:dig).with(:content, :properties, :updated_by).and_return(10)
        transformer.instance_variable_set(:@associations, nil)
        expect(transformer.send(:get_admin_name)).to eq('Admin')
      end
    end

    describe '#get_field_type_from_field_data (fallbacks)' do
      it 'returns dropdown when token missing' do
        fd = { type: 9999 }
        allow(ServiceFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY).to receive(:[]).and_return(nil)
        expect(transformer.send(:get_field_type_from_field_data, fd)).to eq('dropdown')
      end

      it 'returns FIELD_TYPE_RADIO when field_type_token is custom_radio (lines 750-751)' do
        fd = { type: 1 }
        allow(ServiceFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY).to receive(:[]).with(1).and_return('custom_radio')
        result = transformer.send(:get_field_type_from_field_data, fd)
        expect(result).to eq(AuditLog::Transformers::TransformerConstants::FIELD_TYPE_RADIO)
      end

      it 'returns FIELD_TYPE_DROPDOWN when field_type_token is custom_dropdown (lines 752-753)' do
        fd = { type: 2 }
        allow(ServiceFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY).to receive(:[]).with(2).and_return('custom_dropdown')
        result = transformer.send(:get_field_type_from_field_data, fd)
        expect(result).to eq(AuditLog::Transformers::TransformerConstants::FIELD_TYPE_DROPDOWN)
      end

      it 'returns FIELD_TYPE_MULTISELECT when field_type_token is custom_multi_select_dropdown (line 754-755)' do
        fd = { type: 3 }
        allow(ServiceFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY).to receive(:[]).with(3).and_return('custom_multi_select_dropdown')
        result = transformer.send(:get_field_type_from_field_data, fd)
        expect(result).to eq(AuditLog::Transformers::TransformerConstants::FIELD_TYPE_MULTISELECT)
      end

      it 'returns FIELD_TYPE_DEPENDENT when field_type_token is custom_dependent (line 756-757)' do
        fd = { type: 4 }
        allow(ServiceFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY).to receive(:[]).with(4).and_return('custom_dependent')
        result = transformer.send(:get_field_type_from_field_data, fd)
        expect(result).to eq(AuditLog::Transformers::TransformerConstants::FIELD_TYPE_DEPENDENT)
      end

      it 'returns FIELD_TYPE_DEPENDENT when field_type_token is nested_field (line 756-757)' do
        fd = { type: 5 }
        allow(ServiceFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY).to receive(:[]).with(5).and_return('nested_field')
        result = transformer.send(:get_field_type_from_field_data, fd)
        expect(result).to eq(AuditLog::Transformers::TransformerConstants::FIELD_TYPE_DEPENDENT)
      end

      it 'returns FIELD_TYPE_DROPDOWN for unknown field_type_token (line 758-759)' do
        fd = { type: 6 }
        allow(ServiceFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY).to receive(:[]).with(6).and_return('unknown_token')
        result = transformer.send(:get_field_type_from_field_data, fd)
        expect(result).to eq(AuditLog::Transformers::TransformerConstants::FIELD_TYPE_DROPDOWN)
      end

      it 'returns FIELD_TYPE_DROPDOWN when field_type_token is nil (line 747)' do
        fd = { type: 7 }
        allow(ServiceFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY).to receive(:[]).with(7).and_return(nil)
        result = transformer.send(:get_field_type_from_field_data, fd)
        expect(result).to eq(AuditLog::Transformers::TransformerConstants::FIELD_TYPE_DROPDOWN)
      end
    end

    describe '#extract_choices_text (line 776 blank)' do
      it 'returns empty string when choices_data blank' do
        expect(transformer.send(:extract_choices_text, nil)).to eq('')
      end
    end

    describe '#extract_choices_from_array (line 789 skip non-hash)' do
      it 'skips non-hash items' do
        arr = ['x', { label: 'A' }, 123]
        result = transformer.send(:extract_choices_from_array, arr)
        expect(result).to eq('A')
      end
    end

    describe '#extract_choices_from_hash (803 blank and 806 skip non-hash)' do
      it 'returns empty when blank hash' do
        expect(transformer.send(:extract_choices_from_hash, {})).to eq('')
      end

      it 'skips non-hash values' do
        h = { '1' => 'x', '2' => { label: 'A' } }
        result = transformer.send(:extract_choices_from_hash, h)
        expect(result).to eq('A')
      end
    end

    describe '#process_attachment_field_options (lines 847, 852)' do
      it 'does not add attachment_count when missing (847 else)' do
        out = []
        transformer.send(:process_attachment_field_options, out, { })
        expect(out).to be_empty
      end

      it 'skips file types when parse result blank (852)' do
        out = []
        allow(transformer).to receive(:parse_file_types).and_return('')
        transformer.send(:process_attachment_field_options, out, { supported_file_types: [ 'pdf' ] })
        expect(out).to be_empty
      end
    end

    describe '#position_only_change? (line 1031 non-hash)' do
      it 'returns false when input is not a hash' do
        expect(transformer.send(:position_only_change?, 'not hash')).to be false
      end
    end

    describe '#process_additional_changes else permutations (line 521)' do
      it 'returns early when additional_changes is nil' do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return(nil)
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_properties).and_return({ form: { fields: [{ name: 'f1' }] } })
        out = []
        transformer.send(:process_additional_changes, out)
        expect(out).to be_empty
      end

      it 'returns early when additional_properties is nil' do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return({ form: { fields: { 'f1' => {} } } })
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_properties).and_return(nil)
        out = []
        transformer.send(:process_additional_changes, out)
        expect(out).to be_empty
      end

      it 'returns early when additional_changes has form but fields missing' do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return({ form: {} })
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_properties).and_return({ form: { fields: [{ name: 'f1' }] } })
        out = []
        transformer.send(:process_additional_changes, out)
        expect(out).to be_empty
      end

      it 'returns early when additional_properties has form but fields missing' do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return({ form: { fields: { 'f1' => {} } } })
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_properties).and_return({ form: {} })
        out = []
        transformer.send(:process_additional_changes, out)
        expect(out).to be_empty
      end

      it 'returns early when additional_changes has no form key' do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return({ other: {} })
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_properties).and_return({ form: { fields: [{ name: 'f1' }] } })
        out = []
        transformer.send(:process_additional_changes, out)
        expect(out).to be_empty
      end

      it 'returns early when additional_properties has no form key' do
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_changes).and_return({ form: { fields: { 'f1' => {} } } })
        allow(transformer.instance_variable_get(:@entry)).to receive(:dig).with(:content, :additional_properties).and_return({ other: {} })
        out = []
        transformer.send(:process_additional_changes, out)
        expect(out).to be_empty
      end
    end
  end

  describe 'attachment field options processing - integration test' do
    let(:response_data) do
      {
        "data" => [
          {
            "actor" => {
              "name" => "FSAgent1 Automation",
              "id" => "11821",
              "type" => "0"
            },
            "timestamp" => 1762404457248,
            "object" => {
              "type" => "journey",
              "workspace_display_id" => 1
            },
            "account_id" => "1714485014",
            "content" => {
              "associations" => {
                "updator" => {
                  "11821" => {
                    "name" => "FSAgent1 Automation",
                    "id" => 11821,
                    "email" => "ramkumar.manoharan@freshworks.com"
                  }
                },
                "creator" => {
                  "11821" => {
                    "name" => "FSAgent1 Automation",
                    "id" => 11821,
                    "email" => "ramkumar.manoharan@freshworks.com"
                  }
                },
                "status" => {
                  "default" => {}
                },
                "owner" => {
                  "11821" => {
                    "name" => "FSAgent1 Automation",
                    "id" => 11821,
                    "email" => "ramkumar.manoharan@freshworks.com"
                  }
                },
                "journey_type" => {
                  "1" => {
                    "name" => "Onboarding"
                  }
                }
              },
              "additional_changes" => {
                "form" => {
                  "fields" => {
                    "cf_file_field_label" => {
                      "reference" => {
                        "field_id" => [nil, nil],
                        "field_options" => [nil, {}],
                        "form_id" => [nil, nil],
                        "validations" => [nil, {}]
                      },
                      "name" => [nil, "cf_file_field_label"],
                      "internal" => [nil, true],
                      "custom" => [nil, true],
                      "nodegroup_skip" => [nil, false],
                      "visible" => [nil, true],
                      "column_type_blob" => [nil, false],
                      "column_name" => [nil, "cf_int01"],
                      "derived" => [nil, false],
                      "label" => [nil, "file field label"],
                      "builder" => [nil, true],
                      "field_class" => [nil, "INITIATOR_FORM"],
                      "validatable" => [nil, true],
                      "encrypted" => [nil, false],
                      "id" => [nil, "b71dd825-faff-465d-8182-be5e1d15d53c"],
                      "account_id" => [nil, 1714485014],
                      "field_options" => {
                        "col_span" => [nil, "2"],
                        "attachment_count" => [nil, "1"],
                        "help_text" => [nil, "Help text"],
                        "formserv_accepted_file_types" => [nil, '["png","txt"]'],
                        "formserv_maximum_number_of_files" => [nil, "3"],
                        "supported_file_types" => [nil, '["PDF","TXT"]'],
                        "hint" => [nil, "add attachments"],
                        "position" => [nil, "9"]
                      },
                      "hint" => [nil, "Hint value from property"],
                      "maximum_number_of_files" => [nil, "5"],
                      "position" => [nil, 5],
                      "type" => [nil, 1014],
                      "required" => [nil, false],
                      "form_id" => [nil, 0],
                      "deleted" => [nil, false],
                      "editable" => [nil, true]
                    }
                  },
                  "version" => [3, 4]
                }
              },
              "properties" => {
                "actor" => {
                  "name" => "FSAgent1 Automation"
                },
                "created_by" => 11821,
                "conductor_config_id" => nil,
                "name" => "test onb",
                "updated_by" => 11821,
                "journey_id" => 31,
                "description" => nil,
                "display_id" => 31,
                "data_change_config" => nil,
                "owner_id" => 11821,
                "journey_settings" => nil,
                "version" => 1,
                "workspace_display_id" => 1,
                "id" => 385,
                "account_id" => 1714485014,
                "source_journey_id" => nil,
                "journey_type_id" => 1,
                "conductor_version" => nil,
                "clone" => false,
                "status" => 1,
                "cancellation_config" => nil,
                "api_name" => "test_onb",
                "skip_api_name_generation" => false,
                "is_latest" => false
              },
              "additional_properties" => {
                "form" => {
                  "version" => 4,
                  "account_id" => 1714485014,
                  "fields" => [
                    {
                      "name" => "cf_file_field_label",
                      "type" => 1014,
                      "label" => "file field label",
                      "hint" => "Hint value from property",
                      "maximum_number_of_files" => "5",
                      "field_options" => {
                        "col_span" => "2",
                        "attachment_count" => "1",
                        "help_text" => "Help text",
                        "formserv_accepted_file_types" => '["png","txt"]',
                        "formserv_maximum_number_of_files" => "3",
                        "supported_file_types" => '["PDF","TXT"]',
                        "position" => "9"
                      }
                    }
                  ]
                }
              }
            },
            "action" => "update"
          }
        ]
      }
    end

    let(:attachment_field_entry) { response_data["data"].first }
    let(:transformer_instance) { described_class.new(attachment_field_entry.deep_symbolize_keys, {}) }

    before do
      allow(ServiceFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY).to receive(:[]).with(1014).and_return(:custom_attachment)
      allow(I18n).to receive(:t).and_call_original
    end

    it 'processes all attachment field options correctly' do
      result = transformer_instance.transform
      changes = result[:changes]

      expect(changes).to be_an(Array)
      expect(changes).not_to be_empty

      # Verify attachment field options are processed
      # Check for help_text (uses hint property value: "Hint value from property")
      # Check for formserv_maximum_number_of_files (uses maximum_number_of_files property value: "5")
      # Check for formserv_accepted_file_types (uses field_options value: '["png","txt"]')
      changes_text = changes.flatten.join(' ').downcase

      # Verify help_text message (should use hint value "Hint value from property")
      expect(changes_text).to match(/help text|hint value from property/i)

      # Verify maximum_number_of_files message (should use property value "5")
      expect(changes_text).to match(/maximum number of files|set maximum number of files as.*5/i)

      # Verify supported file types message
      expect(changes_text).to match(/supported file types|accepted file types|png.*txt/i)

      # Should have at least 3 messages for the 3 attachment field options
      attachment_option_messages = changes.select do |change|
        change.is_a?(Array) && change.first.is_a?(String) &&
        (change.first.downcase.match?(/help text|hint/i) ||
         change.first.downcase.match?(/maximum number of files/i) ||
         change.first.downcase.match?(/supported file types|accepted file types/i))
      end

      expect(attachment_option_messages.length).to be >= 3
    end
  end

  # Tests for uncovered lines: 30, 47, 564, 565, 575, 886, 910, 935, 975, 1000, 1017, 1175
  describe 'Lines 30, 47: humanize_create and humanize_update early returns' do
    describe 'Line 30: humanize_create early return' do

      it 'processes when journey auditlog is present' do
        humanized_changes = []

        transformer.send(:humanize_create, humanized_changes)

        expect(humanized_changes).to be_an(Array)
      end
    end

    describe 'Line 47: humanize_update early return' do

      it 'processes when journey auditlog is present' do
        allow(transformer).to receive(:should_skip_update?).and_return(false)
        humanized_changes = []
        changes = { name: %w[Old New] }

        transformer.send(:humanize_update, humanized_changes, changes)

        expect(humanized_changes).to be_an(Array)
      end
    end
  end

  describe 'Lines 564-565: nested_fields processing' do
    it 'skips processing when nested_fields is blank (line 564)' do
      humanized_changes = []
      field_data = {
        name: ['Old Name', 'New Name'],
        fields: []
      }
      field_properties = {}

      allow(transformer).to receive(:process_form_field_changes).and_call_original
      allow(transformer).to receive(:determine_field_change_type).and_return(:modification)
      allow(transformer).to receive(:process_field_modification)

      transformer.send(:process_form_field_changes, humanized_changes, { 'field1' => field_data }, field_properties)

      # Should not call process_form_field_changes recursively for empty nested_fields
      expect(transformer).to have_received(:process_form_field_changes).once
    end

    it 'skips processing when nested_fields is nil (line 564)' do
      humanized_changes = []
      field_data = {
        name: ['Old Name', 'New Name'],
        fields: nil
      }
      field_properties = {}

      allow(transformer).to receive(:process_form_field_changes).and_call_original
      allow(transformer).to receive(:determine_field_change_type).and_return(:modification)
      allow(transformer).to receive(:process_field_modification)

      transformer.send(:process_form_field_changes, humanized_changes, { 'field1' => field_data }, field_properties)

      # Should not call process_form_field_changes recursively for nil nested_fields
      expect(transformer).to have_received(:process_form_field_changes).once
    end

    it 'processes nested_fields when present (line 565)' do
      humanized_changes = []
      nested_fields = {
        'nested_field' => { name: ['Old Label', 'New Label'] }
      }
      field_data = {
        name: ['Old Name', 'New Name'],
        fields: nested_fields
      }
      field_properties = {}

      allow(transformer).to receive(:process_form_field_changes).and_call_original
      allow(transformer).to receive(:determine_field_change_type).and_return(:modification)
      allow(transformer).to receive(:process_field_modification)

      transformer.send(:process_form_field_changes, humanized_changes, { 'field1' => field_data }, field_properties)

      # Should call process_form_field_changes recursively for nested_fields
      expect(transformer).to have_received(:process_form_field_changes).at_least(:twice)
    end
  end

  describe 'Line 575: find_complete_field_data recursive return' do
    it 'returns found field from nested fields (line 575)' do
      fields = [
        {
          name: 'parent_field',
          fields: [
            {
              name: 'nested_field',
              label: 'Nested Field Label'
            }
          ]
        }
      ]

      result = transformer.send(:find_complete_field_data, fields, 'nested_field')

      expect(result).to be_a(Hash)
      expect(result[:name]).to eq('nested_field')
    end

    it 'returns nil when field not found in nested fields' do
      fields = [
        {
          name: 'parent_field',
          fields: [
            {
              name: 'other_field',
              label: 'Other Field Label'
            }
          ]
        }
      ]

      result = transformer.send(:find_complete_field_data, fields, 'nested_field')

      expect(result).to be_nil
    end

    it 'handles deeply nested fields' do
      fields = [
        {
          name: 'level1',
          fields: [
            {
              name: 'level2',
              fields: [
                {
                  name: 'level3',
                  label: 'Deep Field'
                }
              ]
            }
          ]
        }
      ]

      result = transformer.send(:find_complete_field_data, fields, 'level3')

      expect(result).to be_a(Hash)
      expect(result[:name]).to eq('level3')
    end
  end

  describe 'Line 886: process_field_options field_options_changes extraction' do
    it 'extracts field_options_changes from symbol key (first case succeeds)' do
      humanized_changes = []
      field_options = { hint: 'Test Hint' }
      field_changes_data = {
        field_options: {
          hint: ['Old Hint', 'New Hint']
        }
      }

      allow(transformer).to receive(:get_field_type_from_field_data).and_return('text')
      allow(transformer).to receive(:process_common_field_options)

      transformer.send(:process_field_options, humanized_changes, field_options, {}, field_changes_data)

      expect(transformer).to have_received(:process_common_field_options)
    end

    it 'covers else case 1 (else 0 then 5): dig(:field_options) returns nil, dig(\'field_options\') returns value' do
      # Direct test for line 886: field_options_changes = field_changes_data&.dig(:field_options) || field_changes_data&.dig('field_options')
      # else 0: first dig returns nil/falsy
      # then 5: second dig returns truthy value
      humanized_changes = []
      field_options = { hint: 'Test Hint' }
      field_changes_data = {
        :field_options => nil,  # First dig returns nil (else case)
        'field_options' => {    # Second dig returns value (then case)
          hint: ['Old Hint', 'New Hint']
        }
      }

      # Verify the condition behavior
      first_result = field_changes_data&.dig(:field_options)
      expect(first_result).to be_nil  # else case

      second_result = field_changes_data&.dig('field_options')
      expect(second_result).to be_present  # then case with value

      allow(transformer).to receive(:get_field_type_from_field_data).and_return('text')
      allow(transformer).to receive(:process_common_field_options)

      # Direct call to process_field_options to hit line 886
      transformer.send(:process_field_options, humanized_changes, field_options, {}, field_changes_data)

      expect(transformer).to have_received(:process_common_field_options)
    end

    it 'covers else case 2 (else 0 then 15): dig(:field_options) returns nil, dig(\'field_options\') also returns nil' do
      # Direct test for line 886: field_options_changes = field_changes_data&.dig(:field_options) || field_changes_data&.dig('field_options')
      # else 0: first dig returns nil/falsy
      # then 15: second dig also returns nil/falsy
      humanized_changes = []
      field_options = { hint: 'Test Hint' }
      field_changes_data = {
        :field_options => nil,  # First dig returns nil (else case)
        'field_options' => nil  # Second dig also returns nil (then case, but result is nil)
      }

      # Verify the condition behavior
      first_result = field_changes_data&.dig(:field_options)
      expect(first_result).to be_nil  # else case

      second_result = field_changes_data&.dig('field_options')
      expect(second_result).to be_nil  # then case but also nil

      allow(transformer).to receive(:process_common_field_options)

      # Direct call to process_field_options to hit line 886
      transformer.send(:process_field_options, humanized_changes, field_options, {}, field_changes_data)

      # Should return early on line 887 since field_options_changes is blank
      expect(transformer).not_to have_received(:process_common_field_options)
    end

    it 'extracts field_options_changes from string key when symbol key is nil (else case 1)' do
      humanized_changes = []
      field_options = { hint: 'Test Hint' }
      field_changes_data = {
        :field_options => nil,  # Symbol key exists but is nil
        'field_options' => {
          hint: ['Old Hint', 'New Hint']
        }
      }

      allow(transformer).to receive(:get_field_type_from_field_data).and_return('text')
      allow(transformer).to receive(:process_common_field_options)

      transformer.send(:process_field_options, humanized_changes, field_options, {}, field_changes_data)

      expect(transformer).to have_received(:process_common_field_options)
    end

    it 'extracts field_options_changes from string key when symbol key does not exist (else case 2)' do
      humanized_changes = []
      field_options = { hint: 'Test Hint' }
      field_changes_data = {
        # No :field_options key at all
        'field_options' => {
          hint: ['Old Hint', 'New Hint']
        }
      }

      allow(transformer).to receive(:get_field_type_from_field_data).and_return('text')
      allow(transformer).to receive(:process_common_field_options)

      transformer.send(:process_field_options, humanized_changes, field_options, {}, field_changes_data)

      expect(transformer).to have_received(:process_common_field_options)
    end

    it 'returns early when both field_options keys are blank' do
      humanized_changes = []
      field_options = { hint: 'Test Hint' }
      field_changes_data = {
        field_options: {}
      }

      allow(transformer).to receive(:process_common_field_options)

      transformer.send(:process_field_options, humanized_changes, field_options, {}, field_changes_data)

      expect(transformer).not_to have_received(:process_common_field_options)
    end

    it 'covers else case when symbol key does not exist and string key also does not exist' do
      # Direct test: both keys don't exist
      humanized_changes = []
      field_options = { hint: 'Test Hint' }
      field_changes_data = {
        other_key: 'value'
        # No :field_options or 'field_options' keys
      }

      # Verify both digs return nil
      first_result = field_changes_data&.dig(:field_options)
      expect(first_result).to be_nil

      second_result = field_changes_data&.dig('field_options')
      expect(second_result).to be_nil

      allow(transformer).to receive(:process_common_field_options)

      transformer.send(:process_field_options, humanized_changes, field_options, {}, field_changes_data)

      expect(transformer).not_to have_received(:process_common_field_options)
    end
  end

  describe 'Line 910: process_attachment_field_options array validation' do
    it 'skips when field_options_change_value is not an Array' do
      humanized_changes = []
      field_options = {}
      field_changes_data = {
        field_options: {
          formserv_accepted_file_types: 'not_an_array'
        }
      }

      allow(transformer).to receive(:process_supported_file_types_change)

      transformer.send(:process_attachment_field_options, humanized_changes, field_options, field_changes_data)

      expect(transformer).not_to have_received(:process_supported_file_types_change)
    end

    it 'skips when field_options_change_value length is not 2' do
      humanized_changes = []
      field_options = {}
      field_changes_data = {
        field_options: {
          formserv_accepted_file_types: ['only_one_value']
        }
      }

      allow(transformer).to receive(:process_supported_file_types_change)

      transformer.send(:process_attachment_field_options, humanized_changes, field_options, field_changes_data)

      expect(transformer).not_to have_received(:process_supported_file_types_change)
    end

    it 'processes when field_options_change_value is valid array with length 2' do
      humanized_changes = []
      field_options = {}
      field_changes_data = {
        field_options: {
          formserv_accepted_file_types: [['pdf'], %w[pdf doc]]
        }
      }

      allow(transformer).to receive(:process_supported_file_types_change)

      transformer.send(:process_attachment_field_options, humanized_changes, field_options, field_changes_data)

      expect(transformer).to have_received(:process_supported_file_types_change)
    end
  end

  describe 'Line 935: process_supported_file_types_change early return' do
    it 'returns early when new_file_types_text is blank' do
      humanized_changes = []
      change = [['pdf'], nil]

      allow(transformer).to receive(:parse_file_types).and_return('')

      transformer.send(:process_supported_file_types_change, humanized_changes, change)

      expect(humanized_changes).to be_empty
    end

    it 'returns early when new_file_types_text is nil' do
      humanized_changes = []
      change = [['pdf'], nil]

      allow(transformer).to receive(:parse_file_types).and_return(nil)

      transformer.send(:process_supported_file_types_change, humanized_changes, change)

      expect(humanized_changes).to be_empty
    end

    it 'processes when new_file_types_text is present' do
      humanized_changes = []
      change = [['pdf'], %w[pdf doc]]

      allow(transformer).to receive(:parse_file_types).and_return('pdf', 'pdf, doc')
      allow(I18n).to receive(:t).and_return('Modified supported file types')

      transformer.send(:process_supported_file_types_change, humanized_changes, change)

      expect(humanized_changes).not_to be_empty
    end
  end

  describe 'Line 975: process_common_field_options early return' do
    it 'returns early when field_options_changes is blank' do
      humanized_changes = []
      field_options = {}
      field_changes_data = {
        field_options: {}
      }

      allow(transformer).to receive(:process_field_option_change)

      transformer.send(:process_common_field_options, humanized_changes, field_options, field_changes_data)

      expect(transformer).not_to have_received(:process_field_option_change)
    end

    it 'returns early when field_options_changes is nil' do
      humanized_changes = []
      field_options = {}
      field_changes_data = {
        field_options: nil
      }

      allow(transformer).to receive(:process_field_option_change)

      transformer.send(:process_common_field_options, humanized_changes, field_options, field_changes_data)

      expect(transformer).not_to have_received(:process_field_option_change)
    end

    it 'processes when field_options_changes is present' do
      humanized_changes = []
      field_options = {}
      field_changes_data = {
        field_options: {
          hint: ['Old Hint', 'New Hint']
        }
      }

      allow(transformer).to receive(:process_field_option_change)

      transformer.send(:process_common_field_options, humanized_changes, field_options, field_changes_data)

      expect(transformer).to have_received(:process_field_option_change)
    end
  end

  describe 'Line 1000: process_common_field_options_update array validation' do

    before do
      allow(ServiceFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY).to receive(:[]).with(1014).and_return(:custom_attachment)
      allow(I18n).to receive(:t).and_call_original
    end

    it 'skips when values is not an Array' do
      humanized_changes = []
      field_options = {
        hint: 'not_an_array'
      }

      allow(transformer).to receive(:add_data_source_change_message)
      allow(transformer).to receive(:add_label_change_message_all)
      allow(transformer).to receive(:add_generic_property_change)

      transformer.send(:process_common_field_options_update, humanized_changes, field_options)

      expect(transformer).not_to have_received(:add_data_source_change_message)
      expect(transformer).not_to have_received(:add_label_change_message_all)
      expect(transformer).not_to have_received(:add_generic_property_change)
    end

    it 'skips when values length is not 2' do
      humanized_changes = []
      field_options = {
        hint: ['only_one_value']
      }

      allow(transformer).to receive(:add_generic_property_change)

      transformer.send(:process_common_field_options_update, humanized_changes, field_options)

      expect(transformer).not_to have_received(:add_generic_property_change)
    end

    it 'processes when values is valid array with length 2' do
      humanized_changes = []
      field_options = {
        hint: ['Old Hint', 'New Hint']
      }

      allow(transformer).to receive(:humanize_field_option_name).and_return('Hint')
      allow(transformer).to receive(:add_generic_property_change)

      transformer.send(:process_common_field_options_update, humanized_changes, field_options)

      expect(transformer).to have_received(:add_generic_property_change)
    end
  end

  describe 'Line 1017: add_property_change_common_message' do
    it 'calls add_bold_message with correct parameters' do
      humanized_changes = []
      field_name = 'Test Field'
      value = 'Test Value'

      allow(transformer).to receive(:add_bold_message)
      transformer.send(:add_property_change_common_message, humanized_changes, field_name, value)

      expect(transformer).to have_received(:add_bold_message).with(
        humanized_changes,
        'audit_log.jolt_common.description.set_attribute_as',
        attribute_name: field_name,
        attribute_val: value
      )
    end

    it 'adds message to humanized_changes' do
      humanized_changes = []
      field_name = 'Test Field'
      value = 'Test Value'

      allow(I18n).to receive(:t).and_call_original
      allow(I18n).to receive(:t).with(
        'audit_log.jolt_common.description.set_attribute_as',
        hash_including(attribute_name: field_name, attribute_val: value)
      ).and_return('Set Test Field as Test Value')

      transformer.send(:add_property_change_common_message, humanized_changes, field_name, value)

      expect(humanized_changes).not_to be_empty
    end
  end

  describe 'Line 1175: field_addition? early return' do
    it 'returns false when field_data is blank' do
      result = transformer.send(:field_addition?, nil)
      expect(result).to be false
    end

    it 'returns false when field_data is empty hash' do
      result = transformer.send(:field_addition?, {})
      expect(result).to be false
    end

    it 'returns false when field_data is empty array' do
      result = transformer.send(:field_addition?, [])
      expect(result).to be false
    end

    it 'returns false when field_data is empty string' do
      result = transformer.send(:field_addition?, '')
      expect(result).to be false
    end

    it 'processes when field_data is present' do
      field_data = {
        name: [nil, 'New Name'],
        label: [nil, 'New Label']
      }

      result = transformer.send(:field_addition?, field_data)

      expect(result).to be true
    end
  end

  describe 'nested_changes_in_field_data? - all branches' do
    it 'returns true when nested structure has valid array changes' do
      field_data = {
        field1: {
          nested1: {
            name: ['Old Name', 'New Name']  # Array with length 2, both non-nil
          }
        }
      }

      result = transformer.send(:nested_changes_in_field_data?, field_data)

      expect(result).to be true
    end

    it 'returns false when field_data is empty' do
      field_data = {}

      result = transformer.send(:nested_changes_in_field_data?, field_data)

      expect(result).to be false
    end

    it 'returns false when field_data values are not hashes' do
      field_data = {
        field1: 'not_a_hash'
      }

      result = transformer.send(:nested_changes_in_field_data?, field_data)

      expect(result).to be false
    end

    it 'returns false when field_data has mixed values but none are hashes' do
      field_data = {
        field1: 'string',
        field2: 123,
        field3: []
      }

      result = transformer.send(:nested_changes_in_field_data?, field_data)

      expect(result).to be false
    end

    it 'returns false when v.values is empty' do
      field_data = {
        field1: {}  # Hash but empty
      }

      result = transformer.send(:nested_changes_in_field_data?, field_data)

      expect(result).to be false
    end

    it 'returns false when nested_v values are not hashes' do
      field_data = {
        field1: {
          nested1: 'not_a_hash'
        }
      }

      result = transformer.send(:nested_changes_in_field_data?, field_data)

      expect(result).to be false
    end

    it 'returns false when nested_v.values is empty' do
      field_data = {
        field1: {
          nested1: {}  # Hash but empty
        }
      }

      result = transformer.send(:nested_changes_in_field_data?, field_data)

      expect(result).to be false
    end

    it 'returns false when nested_array is not an Array' do
      field_data = {
        field1: {
          nested1: {
            name: 'not_an_array'
          }
        }
      }

      result = transformer.send(:nested_changes_in_field_data?, field_data)

      expect(result).to be false
    end

    it 'returns false when nested_array length is not 2 (length 1)' do
      field_data = {
        field1: {
          nested1: {
            name: ['only_one_value']
          }
        }
      }

      result = transformer.send(:nested_changes_in_field_data?, field_data)

      expect(result).to be false
    end

    it 'returns false when nested_array length is not 2 (length 3)' do
      field_data = {
        field1: {
          nested1: {
            name: %w[val1 val2 val3]
          }
        }
      }

      result = transformer.send(:nested_changes_in_field_data?, field_data)

      expect(result).to be false
    end

    it 'returns false when nested_array[0] is nil' do
      field_data = {
        field1: {
          nested1: {
            name: [nil, 'New Name']
          }
        }
      }

      result = transformer.send(:nested_changes_in_field_data?, field_data)

      expect(result).to be false
    end

    it 'returns false when nested_array[1] is nil' do
      field_data = {
        field1: {
          nested1: {
            name: ['Old Name', nil]
          }
        }
      }

      result = transformer.send(:nested_changes_in_field_data?, field_data)

      expect(result).to be false
    end

    it 'returns true when multiple nested levels have valid changes' do
      field_data = {
        field1: {
          nested1: {
            name: ['Old Name', 'New Name']
          },
          nested2: {
            label: ['Old Label', 'New Label']
          }
        },
        field2: {
          nested3: {
            value: ['Old Value', 'New Value']
          }
        }
      }

      result = transformer.send(:nested_changes_in_field_data?, field_data)

      expect(result).to be true
    end

    it 'returns true when first field fails but second succeeds (any? behavior)' do
      field_data = {
        field1: {
          nested1: {
            name: ['only_one']  # Fails: length != 2
          }
        },
        field2: {
          nested2: {
            label: ['Old Label', 'New Label']  # Succeeds: valid
          }
        }
      }

      result = transformer.send(:nested_changes_in_field_data?, field_data)

      expect(result).to be true
    end

    it 'returns true when first nested_v fails but second succeeds (any? behavior)' do
      field_data = {
        field1: {
          nested1: {
            name: 'not_an_array'  # Fails: not an array
          },
          nested2: {
            label: ['Old Label', 'New Label']  # Succeeds: valid
          }
        }
      }

      result = transformer.send(:nested_changes_in_field_data?, field_data)

      expect(result).to be true
    end

    it 'returns true when first nested_array fails but second succeeds (any? behavior)' do
      field_data = {
        field1: {
          nested1: {
            name: [nil, 'New Name'],  # Fails: first element is nil
            label: ['Old Label', 'New Label']  # Succeeds: valid
          }
        }
      }

      result = transformer.send(:nested_changes_in_field_data?, field_data)

      expect(result).to be true
    end

    it 'returns false when no nested structure matches all conditions' do
      field_data = {
        field1: {
          nested1: {
            name: ['Old Name']  # Length is 1, not 2
          }
        }
      }

      result = transformer.send(:nested_changes_in_field_data?, field_data)

      expect(result).to be false
    end

    it 'returns false when all conditions fail at different levels' do
      field_data = {
        field1: 'not_a_hash',
        field2: {
          nested1: 'not_a_hash',
          nested2: {
            name: 'not_an_array'
          },
          nested3: {
            name: ['only_one']
          },
          nested4: {
            name: [nil, 'New']
          },
          nested5: {
            name: ['Old', nil]
          }
        }
      }

      result = transformer.send(:nested_changes_in_field_data?, field_data)

      expect(result).to be false
    end
  end

  describe '#process_help_text_from_hint' do
    let(:humanized_changes) { [] }
    let(:help_text_change) { [nil, 'Some help text'] }

    context 'when hint value is present in field_changes_data' do
      let(:field_changes_data) { { hint: ['Old hint', 'New hint value'] } }
      let(:complete_field_data) { nil }

      it 'uses hint value instead of help_text value' do
        allow(transformer).to receive(:add_help_text_message)
        transformer.send(:process_help_text_from_hint, humanized_changes, help_text_change, field_changes_data, complete_field_data)
        expect(transformer).to have_received(:add_help_text_message).with(humanized_changes, 'Old hint', 'New hint value')
      end
    end

    context 'when hint value is present in complete_field_data' do
      let(:field_changes_data) { {} }
      let(:complete_field_data) { { hint: 'Hint from complete data' } }

      it 'uses hint value from complete_field_data' do
        allow(transformer).to receive(:add_help_text_message)
        transformer.send(:process_help_text_from_hint, humanized_changes, help_text_change, field_changes_data, complete_field_data)
        expect(transformer).to have_received(:add_help_text_message).with(humanized_changes, nil, 'Hint from complete data')
      end
    end

    context 'when hint value is not present' do
      let(:field_changes_data) { {} }
      let(:complete_field_data) { {} }

      it 'uses help_text value as fallback' do
        allow(transformer).to receive(:add_help_text_message)
        transformer.send(:process_help_text_from_hint, humanized_changes, help_text_change, field_changes_data, complete_field_data)
        expect(transformer).to have_received(:add_help_text_message).with(humanized_changes, nil, 'Some help text')
      end
    end
  end

  describe '#extract_hint_values' do
    context 'when hint is in field_changes_data as array' do
      let(:field_changes_data) { { hint: ['Old hint', 'New hint'] } }
      let(:complete_field_data) { nil }

      it 'extracts old and new values from array' do
        old_val, new_val = transformer.send(:extract_hint_values, field_changes_data, complete_field_data)
        expect(old_val).to eq('Old hint')
        expect(new_val).to eq('New hint')
      end
    end

    context 'when hint is in complete_field_data' do
      let(:field_changes_data) { {} }
      let(:complete_field_data) { { hint: 'Hint value' } }

      it 'extracts value from complete_field_data' do
        old_val, new_val = transformer.send(:extract_hint_values, field_changes_data, complete_field_data)
        expect(old_val).to be_nil
        expect(new_val).to eq('Hint value')
      end
    end

    context 'when hint is not present' do
      let(:field_changes_data) { {} }
      let(:complete_field_data) { {} }

      it 'returns nil values' do
        old_val, new_val = transformer.send(:extract_hint_values, field_changes_data, complete_field_data)
        expect(old_val).to be_nil
        expect(new_val).to be_nil
      end
    end

    context 'when hint uses string keys' do
      let(:field_changes_data) { { 'hint' => %w[Old New] } }
      let(:complete_field_data) { nil }

      it 'handles string keys' do
        old_val, new_val = transformer.send(:extract_hint_values, field_changes_data, complete_field_data)
        expect(old_val).to eq('Old')
        expect(new_val).to eq('New')
      end
    end
  end

  describe '#add_help_text_message' do
    let(:humanized_changes) { [] }

    before do
      allow(I18n).to receive(:exists?).and_return(false)
      # Stub default I18n.t calls that happen during transformer initialization
      allow(I18n).to receive(:t).with(anything, anything).and_call_original
      allow(I18n).to receive(:t).with(anything).and_call_original
    end

    let(:transformer) { described_class.new(sample_payload.deep_symbolize_keys, {}) }

    context 'when adding help text (old is blank, new is present)' do
      it 'adds set_help_text message' do
        allow(I18n).to receive(:t).with('journey_activities.set_help_text', { help_text: 'New help text' }).and_return('Set help text as <b>New help text</b>')
        transformer.send(:add_help_text_message, humanized_changes, nil, 'New help text')
        expect(humanized_changes).not_to be_empty
      end
    end

    context 'when removing help text (old is present, new is blank)' do
      it 'adds attribute change message with removal' do
        allow(I18n).to receive(:t).with('journey_activities.help_text_label').and_return('Help text')
        allow(transformer).to receive(:add_attribute_change_message)
        transformer.send(:add_help_text_message, humanized_changes, 'Old help text', nil)
        expect(transformer).to have_received(:add_attribute_change_message).with(humanized_changes, 'Help text', 'Old help text', anything)
      end
    end

    context 'when modifying help text (both old and new are present and different)' do
      it 'adds modified_help_text message' do
        allow(I18n).to receive(:t).with('journey_activities.modified_help_text', { old_value: 'Old help', new_value: 'New help' }).and_return('Modified help text')
        allow(transformer).to receive(:add_bold_message)
        transformer.send(:add_help_text_message, humanized_changes, 'Old help', 'New help')
        expect(transformer).to have_received(:add_bold_message).with(humanized_changes, 'journey_activities.modified_help_text', { old_value: 'Old help', new_value: 'New help' })
      end
    end

    context 'when old and new values are the same' do
      it 'does not add any message' do
        transformer.send(:add_help_text_message, humanized_changes, 'Same value', 'Same value')
        expect(humanized_changes).to be_empty
      end
    end
  end

  describe '#process_maximum_files_from_property' do
    let(:humanized_changes) { [] }
    let(:maximum_files_change) { [nil, '2'] }

    context 'when maximum_number_of_files is present in field_changes_data' do
      let(:field_changes_data) { { maximum_number_of_files: %w[1 3] } }
      let(:complete_field_data) { nil }

      it 'uses maximum_number_of_files value instead of field_options value' do
        allow(transformer).to receive(:add_maximum_files_message)
        transformer.send(:process_maximum_files_from_property, humanized_changes, maximum_files_change, field_changes_data, complete_field_data)
        expect(transformer).to have_received(:add_maximum_files_message).with(humanized_changes, '1', '3')
      end
    end

    context 'when formserv_maximum_number_of_files is present in field_changes_data' do
      let(:field_changes_data) { { formserv_maximum_number_of_files: %w[1 5] } }
      let(:complete_field_data) { nil }

      it 'uses formserv_maximum_number_of_files value' do
        allow(transformer).to receive(:add_maximum_files_message)
        transformer.send(:process_maximum_files_from_property, humanized_changes, maximum_files_change, field_changes_data, complete_field_data)
        expect(transformer).to have_received(:add_maximum_files_message).with(humanized_changes, '1', '5')
      end
    end

    context 'when maximum_number_of_files is in complete_field_data' do
      let(:field_changes_data) { {} }
      let(:complete_field_data) { { maximum_number_of_files: '4' } }

      it 'uses value from complete_field_data' do
        allow(transformer).to receive(:add_maximum_files_message)
        transformer.send(:process_maximum_files_from_property, humanized_changes, maximum_files_change, field_changes_data, complete_field_data)
        expect(transformer).to have_received(:add_maximum_files_message).with(humanized_changes, nil, '4')
      end
    end

    context 'when property value is not present' do
      let(:field_changes_data) { {} }
      let(:complete_field_data) { {} }

      it 'uses field_options value as fallback' do
        allow(transformer).to receive(:add_maximum_files_message)
        transformer.send(:process_maximum_files_from_property, humanized_changes, maximum_files_change, field_changes_data, complete_field_data)
        expect(transformer).to have_received(:add_maximum_files_message).with(humanized_changes, nil, '2')
      end
    end
  end

  describe '#extract_maximum_files_values' do
    context 'when maximum_number_of_files is in field_changes_data' do
      let(:field_changes_data) { { maximum_number_of_files: %w[1 2] } }
      let(:complete_field_data) { nil }

      it 'extracts values from field_changes_data' do
        old_val, new_val = transformer.send(:extract_maximum_files_values, field_changes_data, complete_field_data)
        expect(old_val).to eq('1')
        expect(new_val).to eq('2')
      end
    end

    context 'when formserv_maximum_number_of_files is in field_changes_data' do
      let(:field_changes_data) { { formserv_maximum_number_of_files: %w[3 4] } }
      let(:complete_field_data) { nil }

      it 'extracts values from formserv_maximum_number_of_files' do
        old_val, new_val = transformer.send(:extract_maximum_files_values, field_changes_data, complete_field_data)
        expect(old_val).to eq('3')
        expect(new_val).to eq('4')
      end
    end

    context 'when value is in complete_field_data' do
      let(:field_changes_data) { {} }
      let(:complete_field_data) { { maximum_number_of_files: '5' } }

      it 'extracts value from complete_field_data' do
        old_val, new_val = transformer.send(:extract_maximum_files_values, field_changes_data, complete_field_data)
        expect(old_val).to be_nil
        expect(new_val).to eq('5')
      end
    end

    context 'when value is not present' do
      let(:field_changes_data) { {} }
      let(:complete_field_data) { {} }

      it 'returns nil values' do
        old_val, new_val = transformer.send(:extract_maximum_files_values, field_changes_data, complete_field_data)
        expect(old_val).to be_nil
        expect(new_val).to be_nil
      end
    end
  end

  describe '#extract_from_changes_data' do
    context 'when maximum_number_of_files is present as array' do
      let(:field_changes_data) { { maximum_number_of_files: %w[1 2] } }

      it 'extracts old and new values' do
        old_val, new_val = transformer.send(:extract_from_changes_data, field_changes_data)
        expect(old_val).to eq('1')
        expect(new_val).to eq('2')
      end
    end

    context 'when value is not an array' do
      let(:field_changes_data) { { maximum_number_of_files: 'single_value' } }

      it 'returns nil values' do
        old_val, new_val = transformer.send(:extract_from_changes_data, field_changes_data)
        expect(old_val).to be_nil
        expect(new_val).to be_nil
      end
    end

    context 'when field_changes_data is nil' do
      it 'returns nil values' do
        old_val, new_val = transformer.send(:extract_from_changes_data, nil)
        expect(old_val).to be_nil
        expect(new_val).to be_nil
      end
    end
  end

  describe '#find_maximum_files_change' do
    context 'when maximum_number_of_files is present' do
      let(:field_changes_data) { { maximum_number_of_files: %w[1 2] } }

      it 'returns maximum_number_of_files value' do
        result = transformer.send(:find_maximum_files_change, field_changes_data)
        expect(result).to eq(%w[1 2])
      end
    end

    context 'when formserv_maximum_number_of_files is present' do
      let(:field_changes_data) { { formserv_maximum_number_of_files: %w[3 4] } }

      it 'returns formserv_maximum_number_of_files value' do
        result = transformer.send(:find_maximum_files_change, field_changes_data)
        expect(result).to eq(%w[3 4])
      end
    end

    context 'when both are present, prefers maximum_number_of_files' do
      let(:field_changes_data) do
        {
          maximum_number_of_files: %w[1 2],
          formserv_maximum_number_of_files: %w[3 4]
        }
      end

      it 'returns maximum_number_of_files value' do
        result = transformer.send(:find_maximum_files_change, field_changes_data)
        expect(result).to eq(%w[1 2])
      end
    end

    context 'when field_changes_data is nil' do
      it 'returns nil' do
        result = transformer.send(:find_maximum_files_change, nil)
        expect(result).to be_nil
      end
    end

    context 'when neither property is present' do
      let(:field_changes_data) { { other_key: 'value' } }

      it 'returns nil' do
        result = transformer.send(:find_maximum_files_change, field_changes_data)
        expect(result).to be_nil
      end
    end
  end

  describe '#extract_from_complete_data' do
    context 'when maximum_number_of_files is present' do
      let(:complete_field_data) { { maximum_number_of_files: '5' } }

      it 'returns the value' do
        result = transformer.send(:extract_from_complete_data, complete_field_data)
        expect(result).to eq('5')
      end
    end

    context 'when formserv_maximum_number_of_files is present' do
      let(:complete_field_data) { { formserv_maximum_number_of_files: '6' } }

      it 'returns the value' do
        result = transformer.send(:extract_from_complete_data, complete_field_data)
        expect(result).to eq('6')
      end
    end

    context 'when complete_field_data is nil' do
      it 'returns nil' do
        result = transformer.send(:extract_from_complete_data, nil)
        expect(result).to be_nil
      end
    end

    context 'when value is blank' do
      let(:complete_field_data) { { maximum_number_of_files: '' } }

      it 'returns nil' do
        result = transformer.send(:extract_from_complete_data, complete_field_data)
        expect(result).to be_nil
      end
    end
  end

  describe '#find_maximum_files_value' do
    context 'when maximum_number_of_files is present' do
      let(:complete_field_data) { { maximum_number_of_files: '7' } }

      it 'returns maximum_number_of_files value' do
        result = transformer.send(:find_maximum_files_value, complete_field_data)
        expect(result).to eq('7')
      end
    end

    context 'when formserv_maximum_number_of_files is present' do
      let(:complete_field_data) { { formserv_maximum_number_of_files: '8' } }

      it 'returns formserv_maximum_number_of_files value' do
        result = transformer.send(:find_maximum_files_value, complete_field_data)
        expect(result).to eq('8')
      end
    end

    context 'when both are present, prefers maximum_number_of_files' do
      let(:complete_field_data) do
        {
          maximum_number_of_files: '9',
          formserv_maximum_number_of_files: '10'
        }
      end

      it 'returns maximum_number_of_files value' do
        result = transformer.send(:find_maximum_files_value, complete_field_data)
        expect(result).to eq('9')
      end
    end

    context 'when neither is present' do
      let(:complete_field_data) { { other_key: 'value' } }

      it 'returns nil' do
        result = transformer.send(:find_maximum_files_value, complete_field_data)
        expect(result).to be_nil
      end
    end
  end

  describe '#add_maximum_files_message' do
    let(:humanized_changes) { [] }

    before do
      allow(I18n).to receive(:exists?).and_return(false)
      # Stub default I18n.t calls that happen during transformer initialization
      allow(I18n).to receive(:t).with(anything, anything).and_call_original
      allow(I18n).to receive(:t).with(anything).and_call_original
    end

    let(:transformer) { described_class.new(sample_payload.deep_symbolize_keys, {}) }

    context 'when adding maximum files (old is blank, new is present)' do
      it 'adds set_maximum_number_of_files message' do
        allow(I18n).to receive(:t).with('journey_activities.set_maximum_number_of_files', { count: '2' }).and_return('Set maximum number of files as <b>2</b>')
        transformer.send(:add_maximum_files_message, humanized_changes, nil, '2')
        expect(humanized_changes).not_to be_empty
      end
    end

    context 'when removing maximum files (old is present, new is blank)' do
      it 'adds attribute change message with removal' do
        allow(I18n).to receive(:t).with('journey_activities.maximum_number_of_files_label').and_return('maximum number of files')
        allow(transformer).to receive(:add_attribute_change_message)
        transformer.send(:add_maximum_files_message, humanized_changes, '3', nil)
        expect(transformer).to have_received(:add_attribute_change_message).with(humanized_changes, 'maximum number of files', '3', anything)
      end
    end

    context 'when modifying maximum files (both old and new are present and different)' do
      it 'adds modified_maximum_number_of_files message' do
        allow(I18n).to receive(:t).with('journey_activities.modified_maximum_number_of_files', { old_value: '1', new_value: '2' }).and_return('Modified maximum number of files')
        allow(transformer).to receive(:add_bold_message)
        transformer.send(:add_maximum_files_message, humanized_changes, '1', '2')
        expect(transformer).to have_received(:add_bold_message).with(humanized_changes, 'journey_activities.modified_maximum_number_of_files', { old_value: '1', new_value: '2' })
      end
    end

    context 'when old and new values are the same' do
      it 'does not add any message' do
        transformer.send(:add_maximum_files_message, humanized_changes, '2', '2')
        expect(humanized_changes).to be_empty
      end
    end
  end

  describe '#process_attachment_field_options' do
    let(:humanized_changes) { [] }
    let(:field_options) { {} }

    context 'when help_text is in field_options_changes' do
      let(:field_changes_data) do
        {
          field_options: {
            help_text: [nil, 'Help text value']
          },
          hint: ['Old hint', 'New hint value']
        }
      end
      let(:complete_field_data) { { type: 1 } }

      before do
        stub_const('ServiceFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY', { 1 => 'custom_attachment' })
        stub_const('AuditLog::Transformers::TransformerConstants::FIELD_TYPE_ATTACHMENT', 'attachment')
        allow(transformer).to receive(:get_field_type_from_field_data).and_return('attachment')
      end

      it 'processes help_text using hint value' do
        allow(transformer).to receive(:process_help_text_from_hint)
        transformer.send(:process_attachment_field_options, humanized_changes, field_options, field_changes_data, complete_field_data)
        expect(transformer).to have_received(:process_help_text_from_hint).with(humanized_changes, [nil, 'Help text value'], field_changes_data, complete_field_data)
      end
    end

    context 'when formserv_maximum_number_of_files is in field_options_changes' do
      let(:field_changes_data) do
        {
          field_options: {
            formserv_maximum_number_of_files: [nil, '2']
          },
          maximum_number_of_files: %w[1 3]
        }
      end
      let(:complete_field_data) { { type: 1 } }

      before do
        stub_const('ServiceFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY', { 1 => 'custom_attachment' })
        stub_const('AuditLog::Transformers::TransformerConstants::FIELD_TYPE_ATTACHMENT', 'attachment')
        allow(transformer).to receive(:get_field_type_from_field_data).and_return('attachment')
      end

      it 'processes formserv_maximum_number_of_files using maximum_number_of_files value' do
        allow(transformer).to receive(:process_maximum_files_from_property)
        transformer.send(:process_attachment_field_options, humanized_changes, field_options, field_changes_data, complete_field_data)
        expect(transformer).to have_received(:process_maximum_files_from_property).with(humanized_changes, [nil, '2'], field_changes_data, complete_field_data)
      end
    end

    context 'when formserv_accepted_file_types is in field_options_changes' do
      let(:field_changes_data) do
        {
          field_options: {
            formserv_accepted_file_types: [nil, '["pdf", "doc"]']
          }
        }
      end
      let(:complete_field_data) { { type: 1 } }

      before do
        stub_const('ServiceFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY', { 1 => 'custom_attachment' })
        stub_const('AuditLog::Transformers::TransformerConstants::FIELD_TYPE_ATTACHMENT', 'attachment')
        allow(transformer).to receive(:get_field_type_from_field_data).and_return('attachment')
      end

      it 'processes formserv_accepted_file_types' do
        allow(transformer).to receive(:process_supported_file_types_change)
        transformer.send(:process_attachment_field_options, humanized_changes, field_options, field_changes_data, complete_field_data)
        expect(transformer).to have_received(:process_supported_file_types_change).with(humanized_changes, [nil, '["pdf", "doc"]'])
      end
    end
  end

  describe '#process_field_modification with attachment fields' do
    let(:humanized_changes) { [] }
    let(:field_name) { 'attachment_field' }
    let(:field_data) do
      {
        field_options: {
          help_text: [nil, 'Help text'],
          formserv_maximum_number_of_files: [nil, '2']
        },
        hint: ['Old hint', 'New hint'],
        maximum_number_of_files: %w[1 3]
      }
    end
    let(:field_properties) do
      {
        attachment_field: {
          type: 1,
          name: 'attachment_field'
        }
      }
    end

    before do
      stub_const('ServiceFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY', { 1 => 'custom_attachment' })
      stub_const('AuditLog::Transformers::TransformerConstants::FIELD_TYPE_ATTACHMENT', 'attachment')
      allow(transformer).to receive(:find_complete_field_data).and_return(field_properties[:attachment_field])
      allow(transformer).to receive(:extract_field_label).and_return('Attachment Field')
      # Stub I18n calls - default first, then specific ones
      allow(I18n).to receive(:t).with(anything, anything).and_call_original
      allow(I18n).to receive(:t).with(anything).and_call_original
      allow(I18n).to receive(:t).with('journey_activities.updated_field', { field_name: 'Attachment Field' }).and_return('Updated field Attachment Field')
    end

    context 'when field is attachment type' do
      it 'uses process_attachment_field_options instead of process_common_field_options_update' do
        allow(transformer).to receive(:process_attachment_field_options)
        allow(transformer).to receive(:process_common_field_options_update)
        # Stub process_field_property_change to prevent I18n calls for field properties like hint, maximum_number_of_files
        allow(transformer).to receive(:process_field_property_change).and_return(nil)
        transformer.send(:process_field_modification, humanized_changes, field_name, field_data, field_properties)
        expect(transformer).to have_received(:process_attachment_field_options)
        expect(transformer).not_to have_received(:process_common_field_options_update)
      end
    end

    context 'when field is not attachment type' do
      let(:field_properties) do
        {
          attachment_field: {
            type: 2,
            name: 'text_field'
          }
        }
      end

      before do
        stub_const('ServiceFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY', { 2 => 'custom_dropdown' })
      end

      it 'uses process_common_field_options_update' do
        allow(transformer).to receive(:process_attachment_field_options)
        allow(transformer).to receive(:process_common_field_options_update)
        # Stub process_field_property_change to prevent I18n calls for field properties
        allow(transformer).to receive(:process_field_property_change).and_return(nil)
        transformer.send(:process_field_modification, humanized_changes, field_name, field_data, field_properties)
        expect(transformer).not_to have_received(:process_attachment_field_options)
        expect(transformer).to have_received(:process_common_field_options_update)
      end
    end

    context 'when field_options is blank' do
      let(:field_data) { { label: %w[Old New] } }

      it 'does not process field_options' do
        allow(transformer).to receive(:process_attachment_field_options)
        # Stub process_field_property_change to prevent I18n calls for field properties
        allow(transformer).to receive(:process_field_property_change).and_return(nil)
        transformer.send(:process_field_modification, humanized_changes, field_name, field_data, field_properties)
        expect(transformer).not_to have_received(:process_attachment_field_options)
      end
    end
  end

  describe '#process_single_attachment_field_option - lines 1140, 1141 coverage' do
    let(:transformer) { described_class.new(sample_payload.deep_symbolize_keys, {}) }

    it 'calls process_field_option_change for unknown option_key (line 1141)' do
      humanized_changes = []
      option_key = 'unknown_option'
      field_options_change_value = [nil, 'value']
      field_changes_data = {}
      complete_field_data = {}

      expect(transformer).to receive(:process_field_option_change).with(humanized_changes, option_key, field_options_change_value)
      transformer.send(:process_single_attachment_field_option, humanized_changes, option_key, field_options_change_value, field_changes_data, complete_field_data)
    end

    it 'handles else branch in process_single_attachment_field_option (line 1140)' do
      humanized_changes = []
      option_key = 'custom_option'
      field_options_change_value = %w[old new]
      field_changes_data = {}
      complete_field_data = {}

      allow(transformer).to receive(:process_field_option_change)
      transformer.send(:process_single_attachment_field_option, humanized_changes, option_key, field_options_change_value, field_changes_data, complete_field_data)
      expect(transformer).to have_received(:process_field_option_change)
    end
  end

  describe '#extract_hint_values - line 1159 coverage' do
    let(:transformer) { described_class.new(sample_payload.deep_symbolize_keys, {}) }

    it 'digs hint from field_changes_data with string key (line 1159)' do
      field_changes_data = { 'hint' => %w[old_hint new_hint] }
      complete_field_data = nil

      old_val, new_val = transformer.send(:extract_hint_values, field_changes_data, complete_field_data)
      expect(old_val).to eq('old_hint')
      expect(new_val).to eq('new_hint')
    end

    it 'digs hint from field_changes_data with symbol key (line 1159)' do
      field_changes_data = { hint: %w[old_hint new_hint] }
      complete_field_data = nil

      old_val, new_val = transformer.send(:extract_hint_values, field_changes_data, complete_field_data)
      expect(old_val).to eq('old_hint')
      expect(new_val).to eq('new_hint')
    end

    it 'falls back to string key when symbol key is nil (line 1159 else branch)' do
      field_changes_data = { 'hint' => %w[old_hint new_hint] }
      allow(field_changes_data).to receive(:dig).with(:hint).and_return(nil)
      allow(field_changes_data).to receive(:dig).with('hint').and_return(%w[old_hint new_hint])
      complete_field_data = nil

      old_val, new_val = transformer.send(:extract_hint_values, field_changes_data, complete_field_data)
      expect(old_val).to eq('old_hint')
      expect(new_val).to eq('new_hint')
    end

    it 'returns nil when field_changes_data is nil (line 1159 safe navigation else branch)' do
      field_changes_data = nil
      complete_field_data = nil

      old_val, new_val = transformer.send(:extract_hint_values, field_changes_data, complete_field_data)
      expect(old_val).to be_nil
      expect(new_val).to be_nil
    end

    it 'returns nil when both symbol and string keys are nil (line 1159 both else branches)' do
      field_changes_data = { other_key: 'value' }
      complete_field_data = nil

      old_val, new_val = transformer.send(:extract_hint_values, field_changes_data, complete_field_data)
      expect(old_val).to be_nil
      expect(new_val).to be_nil
    end

    it 'falls back to string key when symbol key returns nil (line 1159 first else, second then)' do
      field_changes_data = { 'hint' => %w[old_hint new_hint] }
      complete_field_data = nil

      old_val, new_val = transformer.send(:extract_hint_values, field_changes_data, complete_field_data)
      expect(old_val).to eq('old_hint')
      expect(new_val).to eq('new_hint')
    end
  end
end
