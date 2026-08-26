# frozen_string_literal: true

RSpec.describe ItilBusinessRuleCore::ControllerUtil, type: :service do
  describe '.unmandated_fields' do
    context 'with field_states' do
      it 'returns empty array when field_states is blank' do
        result = described_class.unmandated_fields(field_states: {}, field_mappings: {})
        expect(result).to eq([])
      end

      it 'extracts field names where mandatory is false' do
        field_states = {
          'description_html' => { mandatory: false },
          'category' => { mandatory: true },
          'priority' => { mandatory: false }
        }

        result = described_class.unmandated_fields(field_states: field_states, field_mappings: {})

        expect(result).to contain_exactly('description_html', 'priority')
        expect(result).not_to include('category')
      end

      it 'uses field_mappings when provided' do
        field_states = {
          'description_html' => { mandatory: false }
        }
        field_mappings = { description_html: :description }

        result = described_class.unmandated_fields(field_states: field_states, field_mappings: field_mappings)

        expect(result).to eq(['description'])
      end
    end
  end

  describe '.populate_br_errors' do
    let(:errors) do
      [
        { error_type: :mandatory, field_display_name: 'Description', field_label: 'Description' },
        { error_type: :disabled, field_display_name: 'Status', field_label: 'Status' }
      ]
    end

    context 'for private API' do
      it 'calls populate_private_api_br_errors' do
        result = described_class.populate_br_errors(errors, true)

        expect(result[:errors]).to be_an(Array)
        expect(result[:status]).to eq(:bad_request)
        expect(result[:errors][0]).to have_key(:code)
        expect(result[:errors][0][:code]).to eq('violated_business_rules')
      end

      it 'populates description with field names' do
        result = described_class.populate_br_errors(errors, true)

        description = result[:errors][0][:description]
        expect(description).to have_key(:field_is_mandatory)
        expect(description).to have_key(:field_is_disabled)
      end
    end

    context 'for public API' do
      it 'calls populate_public_api_br_errors' do
        result = described_class.populate_br_errors(errors, false)

        expect(result[:errors]).to be_an(ActiveModel::Errors)
        expect(result[:status]).to eq(:bad_request)
      end
    end
  end

  describe '.populate_private_api_br_errors' do
    it 'creates error hash with violated_business_rules code' do
      errors = [{ error_type: :mandatory, field_display_name: 'Description' }]

      result = described_class.send(:populate_private_api_br_errors, errors)

      expect(result[:errors][0][:code]).to eq('violated_business_rules')
      expect(result[:status]).to eq(:bad_request)
    end

    it 'handles validation error type' do
      errors = [{ error_type: :validation, field_display_name: 'Custom Validation' }]

      result = described_class.send(:populate_private_api_br_errors, errors)

      expect(result[:errors][0][:description][:custom_validation]).to eq('Custom Validation')
    end

    it 'handles multiple error types' do
      errors = [
        { error_type: :mandatory, field_display_name: 'Description' },
        { error_type: :disabled, field_display_name: 'Status' }
      ]

      result = described_class.send(:populate_private_api_br_errors, errors)

      description = result[:errors][0][:description]
      expect(description).to have_key(:field_is_mandatory)
      expect(description).to have_key(:field_is_disabled)
    end

    it 'adds field key to error hash' do
      errors = [{ error_type: :mandatory, field_display_name: 'Description' }]

      result = described_class.send(:populate_private_api_br_errors, errors)

      expect(result[:errors][0][:field]).to eq('business_rules')
    end

    it 'handles disabled_br_action errors with custom_validation' do
      errors = [{ error_type: :disabled, field_display_name: 'Move Workspace', disabled_br_action: true }]

      result = described_class.send(:populate_private_api_br_errors, errors)

      expect(result[:errors][0][:description][:custom_validation]).to eq('Move Workspace')
    end
  end

  describe 'BulkItilFailureResponse' do
    describe '.restore_multiple_format_move error key selection' do
      let(:bulk_response_class) do
        Class.new do
          include BulkItilFailureResponse

          def initialize
          end
        end
      end

      context 'when entity_type is problems' do
        it 'uses :move_business_rules_violated_problem key' do
          instance = bulk_response_class.new
          args = { entity_type: 'problems', failed_ids: [1, 2], unprivileged_ids: [] }

          result = instance.send(:restore_multiple_format_move, args)

          expect(result).to have_key(:move_business_rules_violated_problem)
          expect(result[:move_business_rules_violated_problem][:ids]).to eq([1, 2])
        end
      end

      context 'when entity_type is itil_changes' do
        it 'uses :move_business_rules_violated key' do
          instance = bulk_response_class.new
          args = { entity_type: 'itil_changes', failed_ids: [1, 2], unprivileged_ids: [] }

          result = instance.send(:restore_multiple_format_move, args)

          expect(result).to have_key(:move_business_rules_violated)
          expect(result[:move_business_rules_violated][:ids]).to eq([1, 2])
        end
      end
    end
  end

  describe '.populate_public_api_br_errors' do
    it 'creates ActiveModel::Errors object with I18n translated error messages' do
      errors = [{ error_type: :mandatory, field_label: 'Description' }]

      result = described_class.send(:populate_public_api_br_errors, errors)

      expect(result[:errors]).to be_an(ActiveModel::Errors)
      expect(result[:status]).to eq(:bad_request)
      expect(result[:errors].size).to be > 0
    end

    it 'uses field_label directly when disabled_br_action is true' do
      errors = [{ error_type: :disabled, field_label: 'Business Rules Violated - task can\'t be added', field_display_name: 'Add Task', disabled_br_action: true }]

      result = described_class.send(:populate_public_api_br_errors, errors)

      expect(result[:errors]).to be_an(ActiveModel::Errors)
      expect(result[:errors].first.message).to eq('Business Rules Violated - task can\'t be added')
    end

    it 'uses field_display_name when field_label is missing and disabled_br_action is true' do
      errors = [{ error_type: :disabled, field_display_name: 'Business Rules Violated - task can\'t be added', disabled_br_action: true }]

      result = described_class.send(:populate_public_api_br_errors, errors)

      expect(result[:errors]).to be_an(ActiveModel::Errors)
      expect(result[:errors].first.message).to eq('Business Rules Violated - task can\'t be added')
    end

    it 'translates error message when disabled_br_action is false' do
      errors = [{ error_type: :disabled, field_label: 'Status', disabled_br_action: false }]

      result = described_class.send(:populate_public_api_br_errors, errors)

      expect(result[:errors]).to be_an(ActiveModel::Errors)
      expect(result[:errors].first.message).to include('Status')
    end
  end
end
