# frozen_string_literal: true
require 'spec_helper'
RSpec.describe InstanceManagement::Modules::Helpers::FieldsHelper do
  def ticket_field_importer
    model_hash = {
      field_options: {
        'bo_id' => 111111,
        'bo_api_name' => 'co-lookup-field'
      },
      type: 'lookup',
      name: 'lf_one',
      workspace_api_name: 'it:it'
    }
    instance_configuration = InstanceManagement::Modules::TicketFieldConfiguration.new
    @module_handler = InstanceManagement::Modules::Utils::TicketFieldImporter.new(model_hash, instance_configuration)
  end

  before_all do
    ticket_field_importer
  end

  it 'should remove resolver_meta, name_module_type and name_api_name' do
    rules = [{ 'name_module_type' => 'LegoFieldConfiguration',
               'name_api_name' => 'cf_name',
               'resolver_meta' => { 'value' => 'cf_name' },
               'field_type' => 'custom_text',
               'name' => 'cf_name',
               'parent_value' => 'reader'
             }
    ]
    field = double('Lego::LegoEntityField')
    business_object = Itil::BusinessObject.new
    business_object.api_name = 'co-lookup-field'

    bos = [business_object]
    allow_any_instance_of(Workspace).to(receive(:business_objects)).and_return(bos)
    allow(bos).to(receive(:find_by)).and_return(business_object)
    allow(::Itil::BusinessObject::ImLegoFieldsHelper).to(receive(:resolve_filter_value)).and_return(rules[0])
    allow_any_instance_of(Itil::BusinessObject).to(receive(:lego_fields)).and_return([field])
    allow(field).to(receive(:name)).and_return('cf_name')
    allow(field).to(receive(:type)).and_return(Itil::BusinessObject::BoConstants::FIELD_TYPES[:auto_complete])

    @module_handler.safe_send(:transform_conditions, rules)
    rules.each do |rule|
      expect(rule[:name_module_type]).to be_nil
      expect(rule[:name_api_name]).to be_nil
      expect(rule[:resolver_meta]).to be_nil
      expect(rule.keys - %w[field_type name parent_value]).to be_empty
    end
  end

  let(:helper) { Class.new { include InstanceManagement::Modules::Helpers::FieldsHelper }.new }
  let(:custom_field) { FactoryBot.build(:ticket_field) }
  let(:field_details) { {} }

  before do
    helper.instance_variable_set(:@custom_field, custom_field)
    allow(helper).to receive(:custom_field).and_return(custom_field)
    helper.instance_variable_set(:@field_details, field_details)
    allow(helper).to receive(:field_details).and_return(field_details)
    helper.instance_variable_set(:@partially_completed, false)
  end

  describe '#update_field' do
    before do
      allow(helper).to receive(:validate_field_type)
      allow(helper).to receive(:preprocess_field_details)
      allow(helper).to receive(:extract_choice_ws_mappings)
    end

    context 'when handling nested fields' do
      before do
        stub_const('Helpdesk::TicketField::ALL_NESTED_FIELDS', ['nested_field_type'])
        allow(custom_field).to receive(:field_type).and_return('nested_field_type')
      end

      it 'processes nested fields and returns system_failed if not saved' do
        allow(helper).to receive(:process_nested_fields).and_return(false)

        status, result = helper.update_field
        expect(status).to eq(:system_failed)
        expect(result).to eq(custom_field)
      end

      it 'continues processing if nested fields are saved successfully' do
        allow(helper).to receive(:process_nested_fields).and_return(true)
        allow(custom_field).to receive(:is_a?).with(Helpdesk::TicketField).and_return(false)
        allow(custom_field).to receive(:update!).with(field_details).and_return(true)

        status, result = helper.update_field
        expect(status).to eq(:completed)
        expect(result).to eq(custom_field)
      end
    end

    context 'when handling ticket field options' do
      let(:field_details) do
        {
          field_options: {
            'agent_choices' => [{ 'label' => 'Choice 1' }],
            'requester_choices' => [{ 'label' => 'Choice 2' }]
          }
        }
      end

      before do
        allow(custom_field).to receive(:is_a?).with(Helpdesk::TicketField).and_return(true)
        allow(custom_field).to receive(:field_type).and_return('regular_field')
      end

      it 'transforms string keys to symbols in field options' do
        allow(custom_field).to receive(:update!).with({
          field_options: {
            agent_choices: [{ label: 'Choice 1' }],
            requester_choices: [{ label: 'Choice 2' }]
          }}
        ).and_return(true)

        status, result = helper.update_field

        expect(status).to eq(:completed)
        expect(result).to eq(custom_field)
      end
    end

    context 'when update is partially completed' do
      before do
        helper.instance_variable_set(:@partially_completed, true)
        allow(custom_field).to receive(:is_a?).with(Helpdesk::TicketField).and_return(false)
        allow(custom_field).to receive(:field_type).and_return('regular_field')
        allow(custom_field).to receive(:update!).with(field_details).and_return(true)
      end

      it 'returns partially_completed status' do
        status, result = helper.update_field

        expect(status).to eq(:partially_completed)
        expect(result).to eq(custom_field)
      end
    end
  end

  describe '#execute_in_workspace' do
    let(:current_workspace) { instance_double('Workspace', api_name: 'current_ws') }
    let(:target_workspace) { instance_double('Workspace', api_name: 'target_ws') }
    let(:block_result) { 'block executed' }

    before do
      allow(Workspace).to receive(:current).and_return(current_workspace)
      allow(helper).to receive(:fetch_workspace).with('target_ws').and_return(target_workspace)
      allow(current_workspace).to receive(:make_current)
      allow(target_workspace).to receive(:make_current)
    end

    context 'when current workspace matches target workspace' do
      it 'executes the block without switching workspaces' do
        result = helper.send(:execute_in_workspace, 'current_ws') { block_result }

        expect(result).to eq(block_result)
        expect(target_workspace).not_to have_received(:make_current)
        expect(current_workspace).not_to have_received(:make_current)
      end
    end

    context 'when workspaces are different' do
      it 'switches workspace, executes block, and switches back' do
        result = helper.send(:execute_in_workspace, 'target_ws') { block_result }

        expect(result).to eq(block_result)
        expect(target_workspace).to have_received(:make_current)
        expect(current_workspace).to have_received(:make_current)
      end

      it 'switches back to original workspace even if block raises error' do
        expect do
          helper.send(:execute_in_workspace, 'target_ws') { raise StandardError }
        end.to raise_error(StandardError)

        expect(target_workspace).to have_received(:make_current)
        expect(current_workspace).to have_received(:make_current)
      end
    end
  end

  describe '#process_ticket_related_details' do
    before do
      helper.instance_variable_set(:@custom_field, custom_field)
      helper.instance_variable_set(:@field_details, field_details)
    end

    context 'when field is not a TicketField' do
      before do
        allow(custom_field).to receive(:is_a?).with(Helpdesk::TicketField).and_return(false)
      end

      it 'returns without processing' do
        expect(helper).not_to receive(:process_source_choices)
        expect(helper).not_to receive(:process_workspace_choice_mappings)
        expect(helper).not_to receive(:process_ticket_sections)

        helper.send(:process_ticket_related_details)
      end
    end

    context 'when field is a TicketField' do
      before do
        allow(custom_field).to receive(:is_a?).with(Helpdesk::TicketField).and_return(true)
      end

      context 'when field is a source field' do
        before do
          allow(custom_field).to receive(:try).with(:source_field?).and_return(true)
          allow(custom_field).to receive(:ticket_type_field?).and_return(false)
          allow(custom_field).to receive(:section_dropdown?).and_return(false)
        end

        it 'processes source choices' do
          expect(helper).to receive(:process_source_choices)
          expect(helper).not_to receive(:process_workspace_choice_mappings)
          expect(helper).not_to receive(:process_ticket_sections)

          helper.send(:process_ticket_related_details)
        end
      end

      context 'when field is a ticket type field' do
        before do
          allow(custom_field).to receive(:try).with(:source_field?).and_return(false)
          allow(custom_field).to receive(:ticket_type_field?).and_return(true)
          allow(custom_field).to receive(:section_dropdown?).and_return(false)
        end

        it 'processes workspace choice mappings' do
          expect(helper).not_to receive(:process_source_choices)
          expect(helper).to receive(:process_workspace_choice_mappings)
          expect(helper).not_to receive(:process_ticket_sections)

          helper.send(:process_ticket_related_details)
        end
      end

      context 'when field is a section dropdown' do
        let(:field_details) { { sections: %w[section1 section2] } }

        before do
          allow(custom_field).to receive(:try).with(:source_field?).and_return(false)
          allow(custom_field).to receive(:ticket_type_field?).and_return(false)
          allow(custom_field).to receive(:section_dropdown?).and_return(true)
        end

        it 'processes ticket sections and removes sections from field_details' do
          expect(helper).not_to receive(:process_source_choices)
          expect(helper).not_to receive(:process_workspace_choice_mappings)
          expect(helper).to receive(:process_ticket_sections).with(custom_field, %w[section1 section2])

          helper.send(:process_ticket_related_details)
          expect(field_details).not_to have_key(:sections)
        end
      end

      context 'when field has multiple types' do
        before do
          allow(custom_field).to receive(:try).with(:source_field?).and_return(true)
          allow(custom_field).to receive(:ticket_type_field?).and_return(true)
          allow(custom_field).to receive(:section_dropdown?).and_return(true)
        end

        it 'processes all relevant methods' do
          expect(helper).to receive(:process_source_choices)
          expect(helper).to receive(:process_workspace_choice_mappings)
          expect(helper).to receive(:process_ticket_sections)

          helper.send(:process_ticket_related_details)
        end
      end

      context 'when field has no special types' do
        before do
          allow(custom_field).to receive(:try).with(:source_field?).and_return(false)
          allow(custom_field).to receive(:ticket_type_field?).and_return(false)
          allow(custom_field).to receive(:section_dropdown?).and_return(false)
        end

        it 'does not process any special methods' do
          expect(helper).not_to receive(:process_source_choices)
          expect(helper).not_to receive(:process_workspace_choice_mappings)
          expect(helper).not_to receive(:process_ticket_sections)

          helper.send(:process_ticket_related_details)
        end
      end

      context 'when section_dropdown? returns nil' do
        before do
          allow(custom_field).to receive(:try).with(:source_field?).and_return(false)
          allow(custom_field).to receive(:ticket_type_field?).and_return(false)
          allow(custom_field).to receive(:section_dropdown?).and_return(nil)
        end

        it 'skips processing ticket sections' do
          expect(helper).not_to receive(:process_ticket_sections)
          helper.send(:process_ticket_related_details)
        end
      end
    end
  end

  describe '#process_workspace_choice_mappings' do
    let(:custom_field) { FactoryBot.build(:ticket_field) }
    let(:test_workspace) { FactoryBot.build(:workspace, api_name: 'test_ws', display_id: 100) }
    let(:choice_ws_mappings) do
      [
        {
          workspace_api_name: 'test_ws',
          enabled_choices: %w[choice1 choice2]
        }
      ]
    end
    let(:field_details) { { field_choice_ws_mappings: choice_ws_mappings } }

    before do
      helper.instance_variable_set(:@custom_field, custom_field)
      helper.instance_variable_set(:@field_details, field_details)
      allow(Account.current).to receive(:workspaces_from_cache).and_return([test_workspace])
    end

    it 'processes choice mappings for valid workspaces' do
      picklist_values = [
        double('PicklistValue', display_id: 1),
        double('PicklistValue', display_id: 2)
      ]
      allow(custom_field).to receive(:picklist_values).and_return(double('PicklistValues', where: picklist_values))
      allow(picklist_values).to receive(:pluck).and_return([1, 2])

      helper.send(:process_workspace_choice_mappings)

      expect(field_details[:field_choice_ws_mappings_attributes]).to be_present
      expect(field_details[:field_choice_ws_mappings_attributes].first[:workspace_id]).to eq(100)
    end

    it 'skips processing when no choice mappings exist' do
      field_details[:field_choice_ws_mappings] = nil
      helper.send(:process_workspace_choice_mappings)
      expect(field_details[:field_choice_ws_mappings_attributes]).to be_nil
    end

    it 'handles empty enabled choices' do
      choice_ws_mappings.first[:enabled_choices] = []
      allow(custom_field).to receive(:picklist_values).and_return(double('PicklistValues', where: [], pluck: []))

      helper.send(:process_workspace_choice_mappings)

      expect(field_details[:field_choice_ws_mappings_attributes]).to be_present
      expect(field_details[:field_choice_ws_mappings_attributes].first[:choice_options]).to eq({ enabled_choices: [] }.to_json)
    end
  end

  describe '#process_choice_mapping' do
    let(:custom_field) { FactoryBot.build(:ticket_field) }
    let(:test_workspace) { FactoryBot.build(:workspace, api_name: 'test_ws', display_id: 100) }
    let(:choice_mapping) do
      {
        workspace_api_name: 'test_ws',
        enabled_choices: %w[choice1 choice2]
      }
    end
    let(:current_choice_mappings) { {} }
    let(:field_details) { {} }

    before do
      helper.instance_variable_set(:@custom_field, custom_field)
      helper.instance_variable_set(:@field_details, field_details)
      allow(helper).to receive(:fetch_workspace_id).with('test_ws').and_return(100)
    end

    it 'creates new choice mapping when none exists' do
      picklist_values = [double('PicklistValue', display_id: 1), double('PicklistValue', display_id: 2)]
      allow(custom_field).to receive(:picklist_values).and_return(double('PicklistValues', where: picklist_values))
      allow(picklist_values).to receive(:pluck).and_return([1, 2])

      helper.send(:process_choice_mapping, choice_mapping, current_choice_mappings)

      expect(field_details[:field_choice_ws_mappings_attributes]).to be_present
      expect(field_details[:field_choice_ws_mappings_attributes].first[:workspace_id]).to eq(100)
      expect(field_details[:field_choice_ws_mappings_attributes].first[:choice_options]).to eq({ enabled_choices: [1, 2] }.to_json)
    end

    it 'skips processing when workspace_id is not found' do
      allow(helper).to receive(:fetch_workspace_id).with('test_ws').and_return(nil)

      helper.send(:process_choice_mapping, choice_mapping, current_choice_mappings)

      expect(field_details[:field_choice_ws_mappings_attributes]).to be_nil
    end
  end

  describe '#update_or_create_nested_field' do
    let(:custom_field) { FactoryBot.build(:ticket_field) }
    let(:field_details) { { field_type: 'nested_field_type' } }
    let(:current_nested_data) { {} }
    let(:nested_data) { { api_name: 'test_nested', name: 'Test Nested Field', level: 2 } }

    before do
      helper.instance_variable_set(:@custom_field, custom_field)
      helper.instance_variable_set(:@field_details, field_details)
      allow(helper).to receive(:build_dependent_field)
    end

    context 'when nested field exists' do
      let(:existing_nested_field) { double('NestedField') }
      let(:current_nested_data) { { 'test_nested' => existing_nested_field } }

      it 'updates existing nested field' do
        fields_to_update = { api_name: 'test_nested', level: 2 }
        expect(existing_nested_field).to receive(:update).with(fields_to_update)

        helper.send(:update_or_create_nested_field, current_nested_data, nested_data)
      end

      it 'filters out empty string values and nil values during update' do
        nested_data_with_empty = { api_name: 'test_nested', name: 'Test Field', level: 2, empty_field: '', nil_field: nil }
        fields_to_update = { api_name: 'test_nested', level: 2 }

        expect(existing_nested_field).to receive(:update).with(fields_to_update)

        helper.send(:update_or_create_nested_field, current_nested_data, nested_data_with_empty)
      end
    end

    context 'when nested field does not exist' do
      let(:nested_fields_relation) { double('NestedFieldsRelation') }

      before do
        allow(custom_field).to receive(:nested_fields).and_return(nested_fields_relation)
      end

      it 'creates new nested field when level 3 is empty' do
        allow(nested_fields_relation).to receive(:where).with(level: 3).and_return(double('Relation', empty?: true))
        expect(helper).to receive(:build_dependent_field).with(custom_field, { api_name: 'test_nested', level: 2 })

        helper.send(:update_or_create_nested_field, current_nested_data, nested_data)
      end

      it 'raises exception when level 3 exists' do
        allow(nested_fields_relation).to receive(:where).with(level: 3).and_return(double('Relation', empty?: false))
        allow(custom_field).to receive(:field_type).and_return('different_field_type')
        allow(custom_field).to receive(:label).and_return('Test Field Label')

        expect { helper.send(:update_or_create_nested_field, current_nested_data, nested_data) }.to raise_error(InstanceManagement::Exceptions::NestedLevelConflictException,
          I18n.t('instance_management.config_validations.ticket_field.nested_field_validation'))
      end
    end
  end

  describe '#update_choice_mapping' do
    let(:custom_field) { FactoryBot.build(:ticket_field) }
    let(:field_details) { {} }
    let(:workspace_id) { 100 }
    let(:enabled_choices) { [1, 2] }

    before do
      helper.instance_variable_set(:@custom_field, custom_field)
      helper.instance_variable_set(:@field_details, field_details)
    end

    context 'when choice mapping exists' do
      let(:ws_choice_map) { double('ChoiceMapping', enabled_choices: [2, 3]) }

      it 'updates existing mapping when choices differ' do
        expect(ws_choice_map).to receive(:update).with(choice_options: { enabled_choices: enabled_choices }.to_json)
        helper.send(:update_choice_mapping, ws_choice_map, workspace_id, enabled_choices)
      end

      it 'skips update when choices are same' do
        allow(ws_choice_map).to receive(:enabled_choices).and_return(enabled_choices)
        expect(ws_choice_map).not_to receive(:update)
        helper.send(:update_choice_mapping, ws_choice_map, workspace_id, enabled_choices)
      end
    end

    context 'when choice mapping does not exist' do
      let(:ws_choice_map) { nil }

      it 'creates new mapping with enabled choices' do
        helper.send(:update_choice_mapping, ws_choice_map, workspace_id, enabled_choices)

        expect(field_details[:field_choice_ws_mappings_attributes]).to be_present
        expect(field_details[:field_choice_ws_mappings_attributes].first).to eq({
          workspace_id: workspace_id,
          choice_options: { enabled_choices: enabled_choices }.to_json
        })
      end

      it 'skips creation when enabled choices is nil' do
        helper.send(:update_choice_mapping, ws_choice_map, workspace_id, nil)
        expect(field_details[:field_choice_ws_mappings_attributes]).to be_nil
      end
    end
  end
end
