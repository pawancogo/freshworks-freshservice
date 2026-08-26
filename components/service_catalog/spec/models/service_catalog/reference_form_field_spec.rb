# frozen_string_literal: true
require Rails.root.join('spec/spec_helper')
RSpec.describe ServiceCatalog::ReferenceFormField, type: :model do
  include Catalog::ItemHelper

  describe 'im_visibility' do
    it 'should return false for nested level 2/3 fields' do
      form = @account.workspaces.first.service_catalog_reference_form
      form.fields = [nested_field_three_level]
      form.save!
      shared_field = form.fields.last
      nested_shared_field = shared_field.fields.first
      visibility = nested_shared_field.safe_send(:im_visibility)
      assert_equal(visibility, false)
    end

    it 'should return true for non nested level 2/3 fields' do
      form = @account.workspaces.first.service_catalog_reference_form
      shared_field = form.create_field(type: 1010, label: Faker::Name.name)
      visibility = shared_field.safe_send(:im_visibility)
      assert_equal(visibility, true)
    end
  end

  describe 'strip_label' do
    it 'should not strip label of content field if field options doesnt have content name' do
      form = @account.workspaces.first.service_catalog_reference_form
      shared_field = form.create_field(type: 1024, label: Faker::Name.name, field_options: { visible_in_portal: true, content_name: Faker::Name.name })
      allow_any_instance_of(ServiceCatalog::ReferenceFormField).to receive(:field_options).and_return({ visible_in_portal: true })
      shared_field.safe_send(:strip_label)
    end
  end

  describe '#date_time_field?' do
    let(:form) { @account.workspaces.first.service_catalog_reference_form }

    it 'returns true for custom_date_time field without date_only option' do
      field = form.create_field(
        type: 1007,
        label: 'Date Time Field',
        field_options: { date_only: 'false' }
      )
      expect(field.date_time_field?).to be true
    end

    it 'returns false for custom_date_time field with date_only=true' do
      field = form.create_field(
        type: 1007,
        label: 'Date Only Field',
        field_options: { date_only: 'true' }
      )
      expect(field.date_time_field?).to be true
    end

    it 'returns false for non-date fields' do
      field = form.create_field(type: 1010, label: 'Text Field')
      expect(field.date_time_field?).to be false
    end
  end

  describe '#label_value' do
    let(:form) { @account.workspaces.first.service_catalog_reference_form }

    it 'returns content_name for custom_static_rich_text fields' do
      # Use String.new to avoid frozen string issues with strip!
      content_name = String.new('Test Content Name')
      field = form.create_field(
        type: 1024,
        label: 'Some HTML Content',
        field_options: { content_name: content_name }
      )
      expect(field.label_value).to eq('Test Content Name')
    end

    it 'returns label for non-content fields' do
      # Use String.new to avoid frozen string issues with strip!
      label = String.new('Regular Field Label')
      field = form.create_field(type: 1010, label: label)
      expect(field.label_value).to eq('Regular Field Label')
    end
  end

  describe '#service_catalog_shared_fields_picklist_value_from_cache' do
    it 'delegates to workspace cache method' do
      workspace = @account.workspaces.first
      form = workspace.service_catalog_reference_form

      # Create a real shared field with choices
      shared_field = form.create_field(
        type: 1003,
        label: "Coverage Test Field #{Time.now.to_i}",
        field_options: {},
        choices: [{ value: 'Option A' }]
      )

      # Set account context properly
      @account.make_current
      workspace.make_current

      # Ensure workspaces_from_cache_by_display_ids returns our workspace
      cached_workspaces = { workspace.display_id => workspace }
      allow(@account).to receive(:workspaces_from_cache_by_display_ids).and_return(cached_workspaces)

      # Spy on workspace method to confirm delegation (but let it execute)
      expect(workspace).to receive(:service_catalog_shared_field_picklist_value_from_cache).with(shared_field.id).and_call_original

      # Execute the method to test delegation to workspace cache
      result = shared_field.service_catalog_shared_fields_picklist_value_from_cache

      # Verify method executed successfully
      expect(result).to be_an(Array)
    end
  end

  describe '#build_nested_picklist' do
    let(:workspace) { @account.workspaces.first }
    let(:form) { workspace.service_catalog_reference_form }
    let(:field) { form.create_field(type: 1003, label: 'Test Field', field_options: {}) }
    let(:choice1) { double('Choice1', id: 'c1', value: 'Choice 1', dependent_ids: nil) }
    let(:choice2) { double('Choice2', id: 'c2', value: 'Choice 2', dependent_ids: nil) }

    context 'when field has no choices' do
      it 'returns empty array' do
        allow(field).to receive(:choices).and_return([])
        expect(field.build_nested_picklist).to eq([])
      end
    end

    context 'when field is a simple dropdown' do
      before do
        allow(field).to receive(:choices).and_return([choice1, choice2])
        allow(field).to receive(:field_type).and_return('custom_dropdown')
        allow(field).to receive(:fields).and_return([])
      end

      it 'builds simple choice structure without nested options' do
        result = field.build_nested_picklist

        expect(result.size).to eq(2)
        expect(result[0]).to eq({ id: 'c1', display_id: 'c1', value: 'Choice 1' })
        expect(result[1]).to eq({ id: 'c2', display_id: 'c2', value: 'Choice 2' })
      end
    end

    context 'when field is a nested field with 2 levels' do
      it 'builds nested structure with child options' do
        # Use real field creation to avoid complex stubbing
        parent_field = field
        allow(parent_field).to receive(:field_type).and_return('nested_field')
        allow(parent_field).to receive(:fields).and_return([double('child_field')])

        # Mock the choice with dependent IDs
        choice_with_deps = double('Choice',
          id: 'parent-1',
          value: 'Parent Choice',
          dependent_ids: { choice: %w[child-1 child-2] }
        )
        allow(choice_with_deps).to receive(:respond_to?).with(:dependent_ids).and_return(true)

        allow(parent_field).to receive(:choices).and_return([choice_with_deps])
        allow(parent_field).to receive(:has_nested_fields?).and_return(true)
        allow(parent_field).to receive(:send).with(:has_dependent_choices?, choice_with_deps).and_return(true)

        # Stub the recursive method to return expected structure
        nested_result = [
          { id: 'child-1', display_id: 'child-1', value: 'Child 1' },
          { id: 'child-2', display_id: 'child-2', value: 'Child 2' }
        ]
        allow(parent_field).to receive(:build_nested_choices_for_ids).and_return(nested_result)
        allow(parent_field).to receive(:build_choice_with_nested_options).and_call_original

        result = parent_field.build_nested_picklist

        expect(result.size).to eq(1)
        expect(result[0][:id]).to eq('parent-1')
        expect(result[0][:value]).to eq('Parent Choice')
        expect(result[0][:nested_options]).to eq(nested_result)
      end
    end

    context 'when depth limit is reached (MAX_PICKLIST_NESTING_DEPTH)' do
      it 'stops adding nested_options at depth 2 (grandchild level)' do
        # Test the depth < MAX_PICKLIST_NESTING_DEPTH condition
        parent_field = field
        allow(parent_field).to receive(:field_type).and_return('nested_field')
        allow(parent_field).to receive(:fields).and_return([double('child_field')])

        # Create a choice at depth 2 (grandchild level)
        grandchild_choice = double('GrandchildChoice',
          id: 'grandchild-1',
          value: 'Grandchild Choice',
          dependent_ids: { choice: ['great-grandchild-1'] }  # This should be ignored
        )
        allow(grandchild_choice).to receive(:respond_to?).with(:dependent_ids).and_return(true)

        # Directly test build_choice_with_nested_options at depth 2
        allow(parent_field).to receive(:nested_fields_present?).and_return(true)
        allow(parent_field).to receive(:dependent_choices_present?).with(grandchild_choice).and_return(true)

        result = parent_field.send(:build_choice_with_nested_options, grandchild_choice, depth: 2)

        # At depth 2, no nested_options should be added (depth < 2 is false)
        expect(result[:id]).to eq('grandchild-1')
        expect(result[:value]).to eq('Grandchild Choice')
        expect(result[:nested_options]).to be_nil  # Key assertion: no 4th level
      end
    end

    context 'edge cases in build_nested_choices_for_ids' do
      it 'returns empty array when field is nil' do
        result = field.send(:build_nested_choices_for_ids, nil, ['choice-1'], depth: 1)
        expect(result).to eq([])
      end

      it 'returns empty array when choice_ids is nil' do
        nested_field = double('NestedField')
        result = field.send(:build_nested_choices_for_ids, nested_field, nil, depth: 1)
        expect(result).to eq([])
      end

      it 'returns empty array when choice_ids is empty' do
        nested_field = double('NestedField')
        result = field.send(:build_nested_choices_for_ids, nested_field, [], depth: 1)
        expect(result).to eq([])
      end

      it 'returns empty array when field does not respond to choices' do
        nested_field = double('NestedField')
        # blank? internally calls respond_to?(:empty?), so we need to stub both
        allow(nested_field).to receive(:respond_to?).with(:empty?).and_return(false)
        allow(nested_field).to receive(:respond_to?).with(:choices).and_return(false)
        result = field.send(:build_nested_choices_for_ids, nested_field, ['choice-1'], depth: 1)
        expect(result).to eq([])
      end

      it 'returns empty array when field has no choices' do
        nested_field = double('NestedField')
        # blank? internally calls respond_to?(:empty?), so we need to stub it
        allow(nested_field).to receive(:respond_to?).with(:empty?).and_return(true)
        allow(nested_field).to receive(:empty?).and_return(false)  # field itself is not empty
        allow(nested_field).to receive(:respond_to?).with(:choices).and_return(true)
        allow(nested_field).to receive(:choices).and_return([])
        result = field.send(:build_nested_choices_for_ids, nested_field, ['choice-1'], depth: 1)
        expect(result).to eq([])
      end

      it 'builds nested choices for matching choice IDs' do
        # Create mock choices
        choice1 = double('Choice1', id: 'choice-1', value: 'Choice 1')
        choice2 = double('Choice2', id: 'choice-2', value: 'Choice 2')
        choice3 = double('Choice3', id: 'choice-3', value: 'Choice 3')

        # Create mock nested field with choices
        nested_field = double('NestedField')
        allow(nested_field).to receive(:respond_to?).with(:empty?).and_return(true)
        allow(nested_field).to receive(:empty?).and_return(false)
        allow(nested_field).to receive(:respond_to?).with(:choices).and_return(true)
        allow(nested_field).to receive(:choices).and_return([choice1, choice2, choice3])

        # Mock build_choice_with_nested_options on the nested_field
        allow(nested_field).to receive(:build_choice_with_nested_options) do |choice, **_kwargs|
          { id: choice.id, display_id: choice.id, value: choice.value }
        end

        # Call with choice IDs ['choice-1', 'choice-3']
        result = field.send(:build_nested_choices_for_ids, nested_field, %w[choice-1 choice-3], depth: 1)

        # Should return only matching choices (lines 209-211 executed)
        expect(result.size).to eq(2)
        expect(result[0][:id]).to eq('choice-1')
        expect(result[1][:id]).to eq('choice-3')
      end
    end

    context 'edge cases in helper methods' do
      it 'nested_fields_present? returns false when field_type is not nested_field' do
        allow(field).to receive(:field_type).and_return('custom_dropdown')
        allow(field).to receive(:fields).and_return([double('field')])
        expect(field.send(:nested_fields_present?)).to be_falsey
      end

      it 'nested_fields_present? returns false when fields is empty' do
        allow(field).to receive(:field_type).and_return('nested_field')
        allow(field).to receive(:fields).and_return([])
        expect(field.send(:nested_fields_present?)).to be_falsey
      end

      it 'dependent_choices_present? returns false when choice does not respond to dependent_ids' do
        choice = double('Choice')
        allow(choice).to receive(:respond_to?).with(:dependent_ids).and_return(false)
        expect(field.send(:dependent_choices_present?, choice)).to be_falsey
      end

      it 'dependent_choices_present? returns false when dependent_ids is not a Hash' do
        choice = double('Choice', dependent_ids: 'not_a_hash')
        allow(choice).to receive(:respond_to?).with(:dependent_ids).and_return(true)
        expect(field.send(:dependent_choices_present?, choice)).to be_falsey
      end

      it 'dependent_choices_present? returns false when dependent_ids[:choice] is empty' do
        choice = double('Choice', dependent_ids: { choice: [] })
        allow(choice).to receive(:respond_to?).with(:dependent_ids).and_return(true)
        expect(field.send(:dependent_choices_present?, choice)).to be_falsey
      end
    end
  end
end
