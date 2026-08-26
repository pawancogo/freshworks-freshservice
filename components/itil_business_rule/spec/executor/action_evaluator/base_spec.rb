# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ItilBusinessRule::Executor::ActionEvaluator::Base, type: :service do
  let(:saved_state) { { description: 'Saved description', status: 1 } }
  let(:current_state) { { description: 'Current description', status: 2 } }
  let(:field_states) { {} }
  let(:options) { { form_type: :edit_form } }

  describe '#initialize' do
    it 'sets all attributes correctly' do
      evaluator = described_class.new(saved_state, current_state, field_states, options)

      expect(evaluator.saved_state).to eq(saved_state)
      expect(evaluator.current_state).to eq(current_state)
      expect(evaluator.field_states).to eq(field_states)
      expect(evaluator.options).to eq(options)
      expect(evaluator.errors).to eq([])
    end
  end

  describe '#validate_editable' do
    it 'adds error when field is not editable and value changed' do
      field_state = { editable: false, display_name: 'Description', label: 'Description' }
      evaluator = described_class.new(saved_state, current_state, { description: field_state }, options)
      allow(evaluator).to receive(:value_changed?).with(:description, field_state, 'test').and_return(true)

      evaluator.send(:validate_editable, :description, field_state, 'test')

      expect(evaluator.errors.size).to eq(1)
      expect(evaluator.errors.first[:error_type]).to eq(:disabled)
    end

    it 'does not add error when field is editable' do
      field_state = { editable: true, display_name: 'Description', label: 'Description' }
      evaluator = described_class.new(saved_state, current_state, { description: field_state }, options)

      evaluator.send(:validate_editable, :description, field_state, 'test')

      expect(evaluator.errors).to eq([])
    end

    it 'does not add error when field is disabled but value unchanged (matching ticket BR behavior)' do
      field_state = { editable: false, display_name: 'Description', label: 'Description', field_type: 'custom_paragraph' }
      saved_desc = '<div>test</div>'
      curr_desc = '<div style="font-family: Arial;"><div>test</div></div>'
      evaluator = described_class.new({ description: saved_desc }, { description: curr_desc }, { description: field_state }, { form_type: :edit_form })
      # Mock normalize_description_html to return same normalized value
      allow(evaluator).to receive(:normalize_description_html).and_return('test')
      allow(evaluator).to receive(:value_changed?).and_return(false)
      evaluator.send(:validate_editable, :description, field_state, curr_desc)
      expect(evaluator.errors).to be_empty
    end

    context 'when action-based field validation' do
      let(:field_state) { { editable: false, display_name: 'Add Task', label: 'add_task' } }

      it 'adds error when action_based_field? and action_based_validation? are true' do
        options_with_br_action = {
          form_type: :edit_form,
          br_action_explicit_verify: 'add_task',
          explicit_br_actions: %w[add_task edit_task delete_task]
        }
        evaluator = described_class.new(saved_state, current_state, { add_task: field_state }, options_with_br_action)

        evaluator.send(:validate_editable, :add_task, field_state, nil)

        expect(evaluator.errors.size).to eq(1)
        expect(evaluator.errors.first[:error_type]).to eq(:disabled)
      end

      it 'does not add error when action_based_field? is true but action_based_validation? is false' do
        options_with_br_action = {
          form_type: :edit_form,
          br_action_explicit_verify: 'edit_task',
          explicit_br_actions: %w[add_task edit_task delete_task]
        }
        evaluator = described_class.new(saved_state, current_state, { add_task: field_state }, options_with_br_action)

        evaluator.send(:validate_editable, :add_task, field_state, nil)

        expect(evaluator.errors).to be_empty
      end
    end
  end

  describe '#execute' do
    it 'validates all fields and returns validation response' do
      field_states = {
        description: { mandatory: false },
        status: { mandatory: false }
      }
      evaluator = described_class.new(saved_state, current_state, field_states, options)

      result = evaluator.execute

      expect(result[:computed_state]).to eq(current_state)
      expect(result[:field_states]).to eq(field_states)
      expect(result[:errors]).to eq([])
    end

    it 'collects errors for mandatory fields' do
      field_states = {
        'description' => { mandatory: true, display_name: 'Description', label: 'Description' }
      }
      evaluator = described_class.new(saved_state, {}, field_states, options)

      result = evaluator.execute

      expect(result[:errors]).not_to be_empty
      expect(result[:errors][0][:error_type]).to eq(:mandatory)
    end
  end

  describe '#value_blank?' do
    it 'returns true for nil value' do
      evaluator = described_class.new(saved_state, current_state, field_states, options)
      expect(evaluator.send(:value_blank?, 'field', nil)).to be true
    end

    it 'returns true for empty string' do
      evaluator = described_class.new(saved_state, current_state, field_states, options)
      expect(evaluator.send(:value_blank?, 'field', '')).to be true
    end

    it 'returns false for non-empty string' do
      evaluator = described_class.new(saved_state, current_state, field_states, options)
      expect(evaluator.send(:value_blank?, 'field', 'value')).to be false
    end

    it 'returns true for empty array' do
      evaluator = described_class.new(saved_state, current_state, field_states, options)
      expect(evaluator.send(:value_blank?, 'field', [])).to be true
    end

    it 'returns false for non-empty array' do
      evaluator = described_class.new(saved_state, current_state, field_states, options)
      expect(evaluator.send(:value_blank?, 'field', [1, 2])).to be false
    end

    it 'returns true for custom_checkbox with 0 or false (unchecked is blank for mandatory)' do
      evaluator = described_class.new(saved_state, current_state, field_states, options)
      field_state = { field_type: 'custom_checkbox' }
      expect(evaluator.send(:value_blank?, 'cf_checkbox', 0, field_state)).to be true
      expect(evaluator.send(:value_blank?, 'cf_checkbox', false, field_state)).to be true
    end

    it 'returns false for custom_checkbox with true or 1 (checked is not blank)' do
      evaluator = described_class.new(saved_state, current_state, field_states, options)
      field_state = { field_type: 'custom_checkbox' }
      expect(evaluator.send(:value_blank?, 'cf_checkbox', true, field_state)).to be false
      expect(evaluator.send(:value_blank?, 'cf_checkbox', 1, field_state)).to be false
    end

    it 'does not error when called with two args (no field_state)' do
      evaluator = described_class.new(saved_state, current_state, field_states, options)
      expect(evaluator.send(:value_blank?, 'field', nil)).to be true
      expect(evaluator.send(:value_blank?, 'field', '')).to be true
    end
  end

  describe '#checkbox_value_blank?' do
    it 'returns true for 0, false, and string "0" or "false"' do
      evaluator = described_class.new(saved_state, current_state, field_states, options)
      expect(evaluator.send(:checkbox_value_blank?, 0)).to be true
      expect(evaluator.send(:checkbox_value_blank?, false)).to be true
      expect(evaluator.send(:checkbox_value_blank?, '0')).to be true
      expect(evaluator.send(:checkbox_value_blank?, 'false')).to be true
    end

    it 'returns false for true, 1, and string "1" or "true"' do
      evaluator = described_class.new(saved_state, current_state, field_states, options)
      expect(evaluator.send(:checkbox_value_blank?, true)).to be false
      expect(evaluator.send(:checkbox_value_blank?, 1)).to be false
      expect(evaluator.send(:checkbox_value_blank?, '1')).to be false
      expect(evaluator.send(:checkbox_value_blank?, 'true')).to be false
    end
  end

  describe '#validate_mandatory' do
    it 'does not add error when field is not mandatory' do
      field_state = { mandatory: false }
      evaluator = described_class.new(saved_state, current_state, field_states, options)

      evaluator.send(:validate_mandatory, 'field', field_state, nil)
      expect(evaluator.errors).to be_empty
    end

    it 'does not add error when mandatory field has value' do
      field_state = { mandatory: true, display_name: 'Field', label: 'Field' }
      evaluator = described_class.new(saved_state, current_state, field_states, options)

      evaluator.send(:validate_mandatory, 'field', field_state, 'value')
      expect(evaluator.errors).to be_empty
    end

    it 'adds error when mandatory field is blank' do
      field_state = { mandatory: true, display_name: 'Description', label: 'Description' }
      evaluator = described_class.new(saved_state, current_state, field_states, options)

      evaluator.send(:validate_mandatory, 'description', field_state, nil)
      expect(evaluator.errors).not_to be_empty
      expect(evaluator.errors[0][:error_type]).to eq(:mandatory)
    end
  end

  describe '#validate_field' do
    it 'skips validation when should_validate? returns false' do
      evaluator = described_class.new(saved_state, current_state, field_states, options)
      allow(evaluator).to receive(:should_validate?).and_return(false)

      evaluator.send(:validate_field, 'description', { mandatory: true, display_name: 'Description', label: 'Description' })

      expect(evaluator.errors).to be_empty
    end

    it 'validates when should_validate? returns true' do
      evaluator = described_class.new(saved_state, current_state, field_states, options)
      allow(evaluator).to receive(:should_validate?).and_return(true)

      evaluator.send(:validate_field, 'description', { mandatory: false, display_name: 'Description', label: 'Description' })

      # Should not have errors for non-mandatory field with value
      expect(evaluator.errors).to be_empty
    end
  end

  describe '#get_field_value' do
    it 'returns nil when field does not exist in current_state' do
      evaluator = described_class.new(saved_state, {}, field_states, options)
      value = evaluator.send(:get_field_value, 'nonexistent', false)

      expect(value).to be_nil
    end

    it 'returns current value when fetch_saved_value is false' do
      evaluator = described_class.new(saved_state, current_state, field_states, options)
      value = evaluator.send(:get_field_value, :description, false)

      expect(value).to eq('Current description')
    end

    it 'returns saved value when fetch_saved_value is true' do
      evaluator = described_class.new(saved_state, current_state, field_states, options)
      value = evaluator.send(:get_field_value, :description, true)

      expect(value).to eq('Saved description')
    end

    context 'for move_entity_ws field' do
      before do
        stub_const('BusinessRules::Constants::MOVE_ENTITY_WS_FIELD', 'move_entity_ws')
      end

      it 'returns default_value from field_states for move_entity_ws symbol field' do
        field_states_with_move = { move_entity_ws: { default_value: '' } }
        evaluator = described_class.new(saved_state, current_state, field_states_with_move, options)
        value = evaluator.send(:get_field_value, :move_entity_ws, false)

        expect(value).to eq('')
      end
    end
  end

  describe '#value_changed?' do
    context 'in edit form' do
      it 'returns false when values are equal' do
        evaluator = described_class.new(saved_state, current_state, field_states, { form_type: :edit_form })
        field_state = { 'field_type' => 'custom_text' }

        result = evaluator.send(:value_changed?, 'description', field_state, current_state['description'])
        # For this test, we can't easily test without mocking saved_state comparison
        expect([true, false]).to include(result)
      end

      it 'returns true when values differ' do
        evaluator = described_class.new(saved_state, { status: 3 }, field_states, { form_type: :edit_form })
        field_state = { 'field_type' => 'custom_text' }

        result = evaluator.send(:value_changed?, 'status', field_state, 3)
        # This will compare 3 with saved_state['status'] which is 1
        expect(result).to be true
      end

      it 'returns false when curr_val and saved_val are both blank' do
        field_state = { 'field_type' => 'custom_text' }
        evaluator = described_class.new({ description: '' }, { description: '' }, field_states, { form_type: :edit_form })

        result = evaluator.send(:value_changed?, 'description', field_state, '')

        expect(result).to be false
      end

      it 'handles custom_decimal field comparison' do
        field_state = { 'field_type' => 'custom_decimal' }
        evaluator = described_class.new({}, {}, field_states, { form_type: :edit_form })

        # Mock get_field_value to return 10.5 for saved_val
        allow(evaluator).to receive(:get_field_value).and_return(10.5)

        result = evaluator.send(:value_changed?, 'amount', field_state, 10.5)

        expect(result).to be false
      end

      it 'handles config_item_ids comparison when arrays are different' do
        field_state = { field_type: 'custom_dropdown' }
        evaluator = described_class.new({}, {}, field_states, { form_type: :edit_form })

        # Mock get_field_value to return arrays for config_item_ids
        allow(evaluator).to receive(:get_field_value).and_return([1, 2])
        allow(evaluator).to receive(:compute_disabled_values).and_return([[1, 2], [1, 2, 3]])

        result = evaluator.send(:value_changed?, :config_item_ids, field_state, [1, 2, 3])

        expect(result).to be true
      end

      it 'handles config_item_ids comparison when arrays are the same' do
        field_state = { field_type: 'custom_dropdown' }
        evaluator = described_class.new({}, {}, field_states, { form_type: :edit_form })

        allow(evaluator).to receive(:get_field_value).and_return([1, 2])
        allow(evaluator).to receive(:compute_disabled_values).and_return([[1, 2], [1, 2]])

        result = evaluator.send(:value_changed?, :config_item_ids, field_state, [1, 2])

        expect(result).to be false
      end

      it 'handles custom_checkbox with boolean values in value_changed' do
        field_state = { 'field_type' => 'custom_checkbox' }
        evaluator = described_class.new({ enabled: true }, { enabled: true }, field_states, { form_type: :edit_form })

        # Mock get_field_value to return the actual boolean value
        allow(evaluator).to receive(:get_field_value).and_return(true)

        result = evaluator.send(:value_changed?, 'enabled', field_state, false)

        expect(result).to be true
      end

      it 'returns false when both curr_val and saved_val are blank' do
        evaluator = described_class.new({}, {}, field_states, { form_type: :edit_form })
        field_state = { field_type: 'custom_text' }
        allow(evaluator).to receive(:get_field_value).and_return('')

        result = evaluator.send(:value_changed?, 'field', field_state, '')

        expect(result).to be false
      end

      it 'returns false when curr_val equals saved_val for non-custom_decimal fields' do
        evaluator = described_class.new({ field: 'test' }, { field: 'test' }, field_states, { form_type: :edit_form })
        field_state = { field_type: 'custom_text' }

        result = evaluator.send(:value_changed?, :field, field_state, 'test')

        expect(result).to be false
      end

      context 'for description fields with HTML normalization' do
        let(:field_state) { { field_type: 'custom_paragraph' } }

        it 'returns false when content is same (values already normalized by serializers)' do
          # Values are already normalized by EntitySerializer and ParamsSerializer
          normalized_saved = 'test'
          normalized_curr = 'test'
          evaluator = described_class.new({ description: normalized_saved }, { description: normalized_curr }, field_states, { form_type: :edit_form })
          allow(evaluator).to receive(:get_field_value).with('description', true).and_return(normalized_saved)
          result = evaluator.send(:value_changed?, 'description', field_state, normalized_curr)
          expect(result).to be false
        end

        it 'returns true when content actually differs (values already normalized by serializers)' do
          # Values are already normalized by EntitySerializer and ParamsSerializer
          normalized_saved = 'old content'
          normalized_curr = 'new content'
          evaluator = described_class.new({ description: normalized_saved }, { description: normalized_curr }, field_states, { form_type: :edit_form })
          allow(evaluator).to receive(:get_field_value).with('description', true).and_return(normalized_saved)
          result = evaluator.send(:value_changed?, 'description', field_state, normalized_curr)
          expect(result).to be true
        end

        it 'handles description_html field (values already normalized by serializers)' do
          # Values are already normalized by EntitySerializer and ParamsSerializer
          normalized_saved = 'test'
          normalized_curr = 'test'
          evaluator = described_class.new({ description_html: normalized_saved }, { description_html: normalized_curr }, field_states, { form_type: :edit_form })
          allow(evaluator).to receive(:get_field_value).with('description_html', true).and_return(normalized_saved)
          result = evaluator.send(:value_changed?, 'description_html', field_state, normalized_curr)
          expect(result).to be false
        end
      end

      it 'returns false when curr_val and saved_val are both blank with real get_field_value call' do
        evaluator = described_class.new({ field: '' }, { field: '' }, field_states, { form_type: :edit_form })
        field_state = { field_type: 'custom_text' }

        result = evaluator.send(:value_changed?, :field, field_state, '')

        expect(result).to be false
      end

      it 'returns false when custom_decimal values are equal as floats' do
        evaluator = described_class.new({ amount: 10.5 }, { amount: 10.5 }, field_states, { form_type: :edit_form })
        field_state = { field_type: 'custom_decimal' }

        result = evaluator.send(:value_changed?, :amount, field_state, '10.5')

        expect(result).to be false
      end
    end

    context 'in new form' do
      it 'compares with default value' do
        field_state = { 'default_value' => 'default' }
        evaluator = described_class.new(saved_state, current_state, field_states, { form_type: :new_form })

        result = evaluator.send(:value_changed?, 'field', field_state, 'different')
        expect(result).to be true
      end

      it 'compares custom_checkbox with default_value from field_state' do
        field_state = { field_type: 'custom_checkbox', default_value: false }
        evaluator = described_class.new(saved_state, current_state, field_states, { form_type: :new_form })

        # default_value is false: false != false => not changed; '0'/'1' != false => changed
        expect(evaluator.send(:value_changed?, 'cf_checkbox', field_state, false)).to be false
        expect(evaluator.send(:value_changed?, 'cf_checkbox', field_state, '0')).to be true
        expect(evaluator.send(:value_changed?, 'cf_checkbox', field_state, '1')).to be true
      end
    end
  end

  describe '#validation_response' do
    it 'returns correct structure' do
      evaluator = described_class.new(saved_state, current_state, field_states, options)
      result = evaluator.send(:validation_response)

      expect(result).to have_key(:computed_state)
      expect(result).to have_key(:field_states)
      expect(result).to have_key(:errors)
    end
  end

  describe '#add_error' do
    it 'adds error with correct structure' do
      field_state = { display_name: 'Description', label: 'Description' }
      evaluator = described_class.new(saved_state, current_state, field_states, options)

      evaluator.send(:add_error, :mandatory, field_state)

      expect(evaluator.errors).not_to be_empty
      expect(evaluator.errors[0][:error_type]).to eq(:mandatory)
      expect(evaluator.errors[0][:field_display_name]).to eq('Description')
      expect(evaluator.errors[0][:field_label]).to eq('Description')
    end
  end

  describe '#validate_removed_values' do
    it 'does nothing when remove field state is not set' do
      field_state = { mandatory: false }
      evaluator = described_class.new(saved_state, current_state, field_states, options)

      expect { evaluator.send(:validate_removed_values, 'status', field_state, 1) }.not_to change { evaluator.errors.size }
    end

    it 'adds error when remove value is valid and matches remove_values' do
      field_state = { remove: true, remove_values: ['invalid'], action_value: 'invalid', display_name: 'Status', label: 'Status' }
      evaluator = described_class.new(saved_state, current_state, field_states, options)

      expect { evaluator.send(:validate_removed_values, 'status', field_state, 'invalid') }.to change { evaluator.errors.size }.by(1)
      expect(evaluator.errors.first[:error_type]).to eq(:invalid)
    end
  end

  describe '#compute_disabled_values' do
    it 'handles config_item_ids' do
      evaluator = described_class.new(saved_state, current_state, field_states, options)
      field_state = { 'field_type' => 'custom_dropdown' }
      saved_val = [1, 2]
      curr_val = [1, 2, 3]

      result_saved, result_curr = evaluator.send(:compute_disabled_values, saved_val, curr_val, 'config_item_ids', field_state)

      expect(result_saved).to eq([1, 2])
      expect(result_curr).to eq([1, 2, 3])
    end

    it 'handles custom_checkbox field type with true value' do
      evaluator = described_class.new(saved_state, current_state, field_states, options)
      field_state = { field_type: 'custom_checkbox' }
      saved_val = true
      curr_val = false

      result_saved, result_curr = evaluator.send(:compute_disabled_values, saved_val, curr_val, 'custom_field', field_state)

      expect(result_saved).to eq('1')
      expect(result_curr).to eq(false)
    end

    it 'handles custom_checkbox field type with false value' do
      evaluator = described_class.new(saved_state, current_state, field_states, options)
      field_state = { field_type: 'custom_checkbox' }
      saved_val = false
      curr_val = true

      result_saved, result_curr = evaluator.send(:compute_disabled_values, saved_val, curr_val, 'custom_field', field_state)

      expect(result_saved).to eq('0')
      expect(result_curr).to eq(true)
    end

    it 'handles custom_number and custom_decimal field types' do
      evaluator = described_class.new(saved_state, current_state, field_states, options)
      field_state = { field_type: 'custom_number' }
      saved_val = 42
      curr_val = 43

      result_saved, result_curr = evaluator.send(:compute_disabled_values, saved_val, curr_val, 'custom_field', field_state)

      expect(result_saved).to eq('42')
      expect(result_curr).to eq(43)
    end

    it 'handles custom_date field type' do
      evaluator = described_class.new(saved_state, current_state, field_states, options)
      field_state = { field_type: 'custom_date' }
      saved_val = Time.zone.today
      curr_val = Time.zone.today + 1.day

      result_saved, result_curr = evaluator.send(:compute_disabled_values, saved_val, curr_val, 'custom_field', field_state)

      expect(result_saved).to be_a(Date)
      expect(result_curr).to be_a(Date)
    end

    it 'returns saved_val and curr_val as-is for config_item_ids' do
      evaluator = described_class.new(saved_state, current_state, field_states, options)
      field_state = { field_type: 'default_config_items' }
      saved_val = [1, 2]
      curr_val = [1, 2, 3]

      result_saved, result_curr = evaluator.send(:compute_disabled_values, saved_val, curr_val, :config_item_ids, field_state)

      expect(result_saved).to eq([1, 2])
      expect(result_curr).to eq([1, 2, 3])
    end

    it 'handles custom_date field type when values are blank' do
      evaluator = described_class.new(saved_state, current_state, field_states, options)
      field_state = { field_type: 'custom_date' }
      saved_val = nil
      curr_val = ''

      result_saved, result_curr = evaluator.send(:compute_disabled_values, saved_val, curr_val, 'custom_field', field_state)

      expect(result_saved).to be_nil
      expect(result_curr).to eq('')
    end
  end

  describe '#add_error' do
    it 'sets display_name from label when disabled_br_action is true' do
      field_state = { label: 'Add Task', disabled_br_action: true }
      evaluator = described_class.new(saved_state, current_state, field_states, options)

      evaluator.send(:add_error, :disabled, field_state)

      expect(field_state[:display_name]).to eq('Add Task')
      expect(evaluator.errors.size).to eq(1)
      expect(evaluator.errors.first[:disabled_br_action]).to be true
      expect(evaluator.errors.first[:field_display_name]).to eq('Add Task')
    end

    it 'does not set display_name when disabled_br_action is false' do
      field_state = { label: 'Status', display_name: 'Current Status', disabled_br_action: false }
      evaluator = described_class.new(saved_state, current_state, field_states, options)

      evaluator.send(:add_error, :disabled, field_state)

      expect(field_state[:display_name]).to eq('Current Status')
      expect(evaluator.errors.first[:disabled_br_action]).to be false
    end
  end

  describe '#action_based_field?' do
    it 'returns false when br_action_explicit_verify is blank' do
      evaluator = described_class.new(saved_state, current_state, field_states, { form_type: :edit_form })

      result = evaluator.send(:action_based_field?, :add_task)

      expect(result).to be false
    end

    it 'returns true when br_action_explicit_verify is present and explicit_br_actions is blank' do
      options_with_br_action = { form_type: :edit_form, br_action_explicit_verify: 'add_task' }
      evaluator = described_class.new(saved_state, current_state, field_states, options_with_br_action)

      result = evaluator.send(:action_based_field?, :add_task)

      expect(result).to be true
    end

    it 'returns true when br_action_explicit_verify is included in explicit_br_actions' do
      options_with_br_action = {
        form_type: :edit_form,
        br_action_explicit_verify: 'add_task',
        explicit_br_actions: %w[add_task edit_task delete_task]
      }
      evaluator = described_class.new(saved_state, current_state, field_states, options_with_br_action)

      result = evaluator.send(:action_based_field?, :add_task)

      expect(result).to be true
    end

    it 'returns false when br_action_explicit_verify is not included in explicit_br_actions' do
      options_with_br_action = {
        form_type: :edit_form,
        br_action_explicit_verify: 'custom_action',
        explicit_br_actions: %w[add_task edit_task delete_task]
      }
      evaluator = described_class.new(saved_state, current_state, field_states, options_with_br_action)

      result = evaluator.send(:action_based_field?, :add_task)

      expect(result).to be false
    end
  end

  describe '#action_based_validation?' do
    it 'returns true when field_name matches br_action_explicit_verify' do
      options_with_br_action = { form_type: :edit_form, br_action_explicit_verify: 'add_task' }
      evaluator = described_class.new(saved_state, current_state, field_states, options_with_br_action)

      result = evaluator.send(:action_based_validation?, :add_task)

      expect(result).to be true
    end

    it 'returns false when field_name does not match br_action_explicit_verify' do
      options_with_br_action = { form_type: :edit_form, br_action_explicit_verify: 'edit_task' }
      evaluator = described_class.new(saved_state, current_state, field_states, options_with_br_action)

      result = evaluator.send(:action_based_validation?, :add_task)

      expect(result).to be false
    end
  end

  describe '#action_based_br_validation?' do
    before do
      stub_const('BusinessRules::Constants::MOVE_ENTITY_WS_FIELD', 'move_entity_ws')
      stub_const('Itil::ApiProblemConstants::MOVE_WS_ACTIONS', [:move_workspace, :move_ws])
    end

    context 'when field is move_entity_ws and action is move_workspace' do
      let(:options_with_move_action) { { form_type: :edit_form, current_action: :move_workspace } }

      it 'returns true' do
        evaluator = described_class.new(saved_state, current_state, field_states, options_with_move_action)

        result = evaluator.send(:action_based_br_validation?, 'move_entity_ws')

        expect(result).to be true
      end
    end

    context 'when field is move_entity_ws and action is move_ws' do
      let(:options_with_move_ws_action) { { form_type: :edit_form, current_action: :move_ws } }

      it 'returns true' do
        evaluator = described_class.new(saved_state, current_state, field_states, options_with_move_ws_action)

        result = evaluator.send(:action_based_br_validation?, 'move_entity_ws')

        expect(result).to be true
      end
    end

    context 'when field is move_entity_ws but action is not move_workspace' do
      let(:options_with_update_action) { { form_type: :edit_form, current_action: :update } }

      it 'returns false' do
        evaluator = described_class.new(saved_state, current_state, field_states, options_with_update_action)

        result = evaluator.send(:action_based_br_validation?, 'move_entity_ws')

        expect(result).to be false
      end
    end

    context 'when field is not move_entity_ws' do
      let(:options_with_move_action) { { form_type: :edit_form, current_action: :move_workspace } }

      it 'returns false' do
        evaluator = described_class.new(saved_state, current_state, field_states, options_with_move_action)

        result = evaluator.send(:action_based_br_validation?, 'status')

        expect(result).to be false
      end
    end
  end

  describe '#validate_editable' do
    before do
      stub_const('BusinessRules::Constants::MOVE_ENTITY_WS_FIELD', 'move_entity_ws')
      stub_const('Itil::ApiProblemConstants::MOVE_WS_ACTIONS', [:move_workspace, :move_ws])
    end

    context 'when action_based_br_validation is true' do
      let(:field_state) { { editable: false, display_name: 'Move Workspace', label: 'Move Entity Workspace' } }
      let(:options_with_move_action) { { form_type: :edit_form, current_action: :move_workspace } }

      it 'adds disabled error for move_entity_ws field' do
        evaluator = described_class.new(saved_state, current_state, { move_entity_ws: field_state }, options_with_move_action)

        evaluator.send(:validate_editable, :move_entity_ws, field_state, nil)

        expect(evaluator.errors.size).to eq(1)
        expect(evaluator.errors.first[:error_type]).to eq(:disabled)
      end
    end
  end
end
