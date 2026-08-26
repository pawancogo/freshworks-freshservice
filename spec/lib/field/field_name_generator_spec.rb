# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../lib/field/field_name_generator'

RSpec.describe Field::FieldNameGenerator, type: :unit do
  let(:existing_names) { %w(test_123 example_123 test_1_123 demo_2_123) }
  let(:options) { { prefix: '', suffix: '_123', unique_name: true } }
  let(:generator) { described_class.new(existing_names, options) }

  describe '#generate' do
    context 'when generated name is not taken' do
      it 'returns formatted field name with cf_ prefix and account ID' do
        result = generator.generate('Unique Name')
        expect(result).to eq('unique_name_123')
      end
    end

    context 'when generated name is taken' do
      it 'generates name with counter before account ID' do
        result = generator.generate('Example')
        expect(result).to eq('example_1_123') # example_123 exists
      end
    end

    context 'when multiple variations are taken' do
      it 'finds next available counter' do
        result = generator.generate('Test')
        expect(result).to eq('test_2_123') # test_123 and test_1_123 exist
      end
    end

    context 'field name formatting' do
      let(:cf_prefix_options) { { prefix: 'cf_', suffix: '_123', unique_name: true } }
      let(:generator_with_cf_prefix) { described_class.new([], cf_prefix_options) }

      it 'handles special characters' do
        result = generator.generate('Field With @#$ Special')
        expect(result).to eq('field_with_special_123')
      end

      it 'handles names starting with numbers' do
        result = generator_with_cf_prefix.generate('123 Field')
        expect(result).to eq('cf_123_field_123')
      end

      it 'handles blank labels' do
        allow(generator_with_cf_prefix).to receive(:rand).and_return(12345678)
        result = generator_with_cf_prefix.generate('')
        expect(result).to match(/cf_rand\d+_123/)
      end

      it 'handles names starting with underscore' do
        result = generator_with_cf_prefix.generate('_field')
        expect(result).to eq('cf_field_123')
      end
    end

    context 'with empty existing names' do
      let(:empty_generator) { described_class.new([], options) }

      it 'returns formatted field name' do
        result = empty_generator.generate('Any Name')
        expect(result).to eq('any_name_123')
      end
    end

    context 'uniqueness handling' do
      it 'handles complex scenarios with multiple conflicts' do
        complex_existing = %w(field_123 field_1_123 field_2_123 field_5_123)
        complex_generator = described_class.new(complex_existing, options)

        result = complex_generator.generate('Field')
        expect(result).to eq('field_3_123') # Should find first available gap
      end
    end

    context 'with different options' do
      it 'works without unique_name option' do
        non_unique_generator = described_class.new([], { prefix: '', suffix: '_123' })
        result = non_unique_generator.generate('Test')
        expect(result).to eq('test_123')
      end

      it 'works with different prefix and suffix' do
        custom_generator = described_class.new([], { prefix: 'custom_', suffix: '_456', unique_name: true })
        result = custom_generator.generate('Field')
        expect(result).to eq('custom_field_456')
      end

      it 'works with no options' do
        basic_generator = described_class.new([])
        result = basic_generator.generate('Simple')
        expect(result).to eq('simple')
      end
    end

    context 'automatic cf_ prefix for invalid start characters' do
      # When prefix is not explicitly set, the code should automatically add cf_ if needed

      it 'automatically adds cf_ prefix when label starts with digit' do
        generator_no_prefix = described_class.new([], { suffix: '_123', unique_name: true })
        result = generator_no_prefix.generate('123field')
        expect(result).to eq('cf_123field_123')
      end

      it 'automatically adds cf_ prefix when label starts with underscore' do
        generator_no_prefix = described_class.new([], { suffix: '_123', unique_name: true })
        result = generator_no_prefix.generate('_field')
        expect(result).to eq('cf_field_123')
      end

      it 'automatically adds cf_ prefix when label starts with space' do
        generator_no_prefix = described_class.new([], { suffix: '_123', unique_name: true })
        result = generator_no_prefix.generate(' field')
        expect(result).to eq('cf_field_123')
      end

      it 'does not add cf_ prefix when label starts with letter' do
        generator_no_prefix = described_class.new([], { suffix: '_123', unique_name: true })
        result = generator_no_prefix.generate('field')
        expect(result).to eq('field_123')
      end

      it 'does not add cf_ prefix when label starts with uppercase letter' do
        generator_no_prefix = described_class.new([], { suffix: '_123', unique_name: true })
        result = generator_no_prefix.generate('Field Name')
        expect(result).to eq('field_name_123')
      end
    end
  end

  describe 'edge cases' do
    it 'handles labels with extreme cases' do
      generator_with_cf_prefix = described_class.new([], { prefix: 'cf_', suffix: '_123' })
      result = generator_with_cf_prefix.generate('123@#$%Field!@#Name___')
      expect(result).to eq('cf_123fieldname_123')
    end

    # Scenario: Label ending with underscore after format_field_name processing
    # Impact: Ensures trailing underscores are properly removed (line 20 coverage)
    context 'trailing underscore handling (line 20)' do
      it 'removes trailing underscore when base_name ends with underscore' do
        # Create a generator that might produce trailing underscores
        generator_no_unique = described_class.new([], { prefix: '', suffix: '_123', unique_name: false })
        result = generator_no_unique.generate('Field_')
        expect(result).to eq('field_123')
        expect(result).not_to end_with('__123')
      end

      it 'removes trailing underscore with unique_name enabled' do
        generator_with_unique = described_class.new([], { prefix: 'cf_', suffix: '_123', unique_name: true })
        result = generator_with_unique.generate('Test Field_')
        expect(result).to eq('cf_test_field_123')
        expect(result).not_to match(/__\d+$/)
      end

      it 'handles multiple trailing underscores' do
        generator_no_unique = described_class.new([], { prefix: '', suffix: '_456', unique_name: false })
        result = generator_no_unique.generate('Name___')
        expect(result).to eq('name_456')
        expect(result).not_to end_with('__456')
      end
    end
  end

  describe '#generate_unique_name - default field collision prevention' do
    context 'when base_name collides with default field' do
      let(:existing_with_defaults) { %w(status priority custom_123) }
      let(:generator_with_defaults) { described_class.new(existing_with_defaults, options) }

      # Scenario: Custom field name base collides with default field name (e.g., 'status')
      # Impact: Prevents naming conflicts between default and custom fields
      it 'generates name with counter when base_name matches default field' do
        result = generator_with_defaults.generate('Status')
        # base_name would be 'status', which exists in the list
        # Line 44 checks: name_taken?(name_with_suffix='status_123') || name_taken?(base_name='status')
        # Since 'cf_status' exists, should generate 'cf_status_1_123'
        expect(result).to eq('status_1_123')
      end

      # Scenario: Custom field name base collides with default field 'priority'
      # Impact: Prevents naming conflicts between default and custom fields
      it 'generates name with counter when base_name matches priority field' do
        result = generator_with_defaults.generate('Priority')
        expect(result).to eq('priority_1_123')
      end
    end

    context 'when candidate_name_without_suffix collides during counter increment' do
      let(:existing_with_numbered_defaults) { %w(status status_1 status_2 other_123) }
      let(:generator_with_numbered) { described_class.new(existing_with_numbered_defaults, options) }

      # Scenario: Both base_name and numbered variations collide with default fields
      # Impact: Ensures numbered suffixes don't create conflicts with existing default field names
      it 'skips counters that collide with default fields' do
        result = generator_with_numbered.generate('Status')
        # Line 50 checks: name_taken?('status_1_123') || name_taken?('status_1')
        # 'status', 'status_1', 'status_2' all exist
        # Should generate 'status_3_123'
        expect(result).to eq('status_3_123')
      end

      it 'skips counters that collide with default fields' do
        result = generator_with_numbered.generate('Status @#')
        expect(result).to eq('status_3_123')
      end
    end

    context 'when both custom and default field collisions exist' do
      let(:complex_collisions) do
        %w(
          description
          description_1
          description_123
          description_1_123
          description_2_123
        )
      end
      let(:complex_generator) { described_class.new(complex_collisions, options) }

      # Scenario: Complex collision scenario with both default and custom fields
      # Impact: Ensures correct counter selection when multiple types of collisions exist
      it 'finds first available counter checking both suffixed and non-suffixed names' do
        result = complex_generator.generate('Description')
        # 'description' (default) exists
        # 'description_1' (default numbered) exists
        # 'description_123' (custom) exists
        # 'description_1_123' (custom) exists
        # 'description_2_123' (custom) exists
        # Should generate 'description_3_123'
        expect(result).to eq('description_3_123')
      end
    end

    context 'when only name_with_suffix collides but not base_name' do
      let(:suffix_only_collision) { %w(subject_123) }
      let(:suffix_generator) { described_class.new(suffix_only_collision, options) }

      # Scenario: Only the suffixed custom field exists, no default field collision
      # Impact: Verifies correct counter increment when only custom field collides
      it 'generates name with counter when only suffixed version collides' do
        result = suffix_generator.generate('Subject')
        # 'subject_123' exists but 'subject' doesn't exist
        # Before the change: would return 'subject_123' (incorrect)
        # After the change: checks both, generates 'subject_1_123'
        expect(result).to eq('subject_1_123')
      end
    end
  end
end
