# frozen_string_literal: true

RSpec.describe Field::ItilField::Validators::TicketFieldValidation, type: :unit do
  let(:validator) { described_class.new }
  let(:field) { double('Field', errors: errors, label: 'Test Field', label_in_portal: 'Test Field In Portal', name: 'test_field_123') }
  let(:errors) { double('Errors', add: nil, empty?: true, any?: false) }
  let(:field_info) { { names: [], labels: [], requester_labels: [] } }
  let(:field_details) { {} }

  # Mock constants and external dependencies
  before do
    stub_const('Import::CustomField::LOOKUP_TYPES', %w[lookup])
    stub_const('I18n', double('I18n', t: 'Error Message'))

    # Mock Account.current
    account_double = double('Account',
      old_sandbox?: false,
      ticket_custom_lookup?: false
    )
    stub_const('Account', double('Account', current: account_double))

    # Mock Workspace.current
    workspace_double = double('Workspace', global_workspace?: false)
    stub_const('Workspace', double('Workspace', current: workspace_double))
  end

  describe '#validate' do
    context 'when all validations pass' do
      it 'returns true' do
        result = validator.validate(field, field_info, field_details)
        expect(result).to be true
      end

      it 'does not add any errors' do
        expect(errors).not_to receive(:add)
        validator.validate(field, field_info, field_details)
      end
    end

    context 'when duplicate name validation fails' do
      let(:field_info) { { names: ['test_field_123'], labels: [] } }
      let(:errors) { double('Errors', add: nil, empty?: false, any?: true) }

      it 'returns false' do
        result = validator.validate(field, field_info, field_details)
        expect(result).to be false
      end

      it 'adds error for duplicate name' do
        expect(errors).to receive(:add).with(:base, 'Error Message')
        validator.validate(field, field_info, field_details)
      end
    end

    context 'when duplicate label validation is enabled and fails' do
      let(:field_info) { { names: [], labels: ['test field'], requester_labels: [] } }
      let(:errors) { double('Errors', add: nil, empty?: false, any?: true) }

      it 'returns false when unique_label is true' do
        result = validator.validate(field, field_info, field_details, unique_label: true)
        expect(result).to be false
      end

      it 'adds error for duplicate label' do
        expect(errors).to receive(:add).with(:label, "Test Field : Error Message")
        validator.validate(field, field_info, field_details, unique_label: true)
      end

      it 'does not validate label when unique_label is false' do
        expect(errors).not_to receive(:add).with(:label, anything)
        validator.validate(field, field_info, field_details, unique_label: false)
      end
    end

    context 'when custom object validation fails' do
      let(:field_details) do
        {
          field_type: 'lookup',
          field_options: { 'data_source' => 'bo_test' }
        }
      end
      let(:errors) { double('Errors', add: nil, empty?: false, any?: true) }

      before do
        allow(Account.current).to receive(:old_sandbox?).and_return(true)
        allow(Account.current).to receive(:ticket_custom_lookup?).and_return(true)
        allow(Workspace.current).to receive(:global_workspace?).and_return(true)
      end

      it 'returns false' do
        result = validator.validate(field, field_info, field_details)
        expect(result).to be false
      end

      it 'adds error for invalid custom object' do
        expect(errors).to receive(:add).with(:base, 'Error Message')
        validator.validate(field, field_info, field_details)
      end
    end

    context 'when multiple validations fail' do
      let(:field_info) { { names: ['test_field_123'], labels: ['test field'], requester_labels: ['test field in portal'] } }
      let(:field_details) do
        {
          field_type: 'lookup',
          field_options: { 'data_source' => 'bo_test' }
        }
      end
      let(:errors) { double('Errors', add: nil, empty?: false, any?: true) }

      before do
        allow(Account.current).to receive(:old_sandbox?).and_return(true)
        allow(Account.current).to receive(:ticket_custom_lookup?).and_return(true)
        allow(Workspace.current).to receive(:global_workspace?).and_return(true)
      end

      it 'adds all relevant errors' do
        expect(errors).to receive(:add).with(:base, 'Error Message')
        expect(errors).to receive(:add).with(:label, "Test Field : Error Message")
        expect(errors).to receive(:add).with(:base, 'Error Message')

        validator.validate(field, field_info, field_details, unique_label: true)
      end
    end
  end

  describe '#validate_duplicate_label' do
    let(:field_label) { 'Custom Field' }

    context 'when label is not duplicate' do
      let(:field_info) { { labels: ['other field'] } }

      it 'does not add error' do
        expect(errors).not_to receive(:add)
        validator.validate_duplicate_label(field, field_info, field_label)
      end
    end

    context 'when label is duplicate' do
      let(:field_info) { { labels: ['custom field'] } }

      it 'adds error with field label' do
        expect(errors).to receive(:add).with(:label, "Custom Field : Error Message")
        validator.validate_duplicate_label(field, field_info, field_label)
      end
    end

    context 'when field_label is not provided' do
      let(:field_info) { { labels: ['test field'] } }

      it 'uses field.label' do
        expect(errors).to receive(:add).with(:label, "Test Field : Error Message")
        validator.validate_duplicate_label(field, field_info)
      end
    end

    context 'when label comparison is case insensitive' do
      let(:field_info) { { labels: ['test field'] } }
      let(:field) { double('Field', errors: errors, label: 'TEST FIELD', name: 'test_field_123') }

      it 'matches case insensitive' do
        expect(errors).to receive(:add).with(:label, "TEST FIELD : Error Message")
        validator.validate_duplicate_label(field, field_info)
      end
    end
  end

  describe '#validate_duplicate_requester_label' do
    let(:requester_label) { 'Portal Field' }

    context 'when requester label is not duplicate' do
      let(:field_info) { { requester_labels: ['other field'] } }

      it 'does not add error' do
        expect(errors).not_to receive(:add)
        validator.validate_duplicate_requester_label(field, field_info, requester_label)
      end
    end

    context 'when requester label is duplicate' do
      let(:field_info) { { requester_labels: ['portal field'] } }

      it 'adds error with field label_in_portal' do
        expect(errors).to receive(:add).with(:label, "Portal Field : Error Message")
        validator.validate_duplicate_requester_label(field, field_info, requester_label)
      end
    end

    context 'when field_label_in_portal is not provided' do
      let(:field_info) { { requester_labels: ['test field in portal'] } }

      it 'uses field.label_in_portal' do
        expect(errors).to receive(:add).with(:label, "Test Field In Portal : Error Message")
        validator.validate_duplicate_requester_label(field, field_info)
      end
    end

    context 'when label comparison is case insensitive' do
      let(:field_info) { { requester_labels: ['test field in portal'] } }
      let(:field) { double('Field', errors: errors, label_in_portal: 'TEST FIELD IN PORTAL', name: 'test_field_123') }

      it 'matches case insensitive' do
        expect(errors).to receive(:add).with(:label, "TEST FIELD IN PORTAL : Error Message")
        validator.validate_duplicate_requester_label(field, field_info)
      end
    end
  end

  describe '#validate_duplicate_name' do
    context 'when name is not duplicate' do
      let(:field_info) { { names: ['other_field'] } }

      it 'does not add error' do
        expect(errors).not_to receive(:add)
        validator.send(:validate_duplicate_name, field, field_info)
      end
    end

    context 'when name is duplicate' do
      let(:field_info) { { names: ['test_field_123'] } }

      it 'adds error' do
        expect(errors).to receive(:add).with(:base, 'Error Message')
        validator.send(:validate_duplicate_name, field, field_info)
      end
    end

    context 'when field_info[:names] is empty array' do
      let(:field_info) { { names: [] } }

      it 'does not add error' do
        expect(errors).not_to receive(:add)
        validator.send(:validate_duplicate_name, field, field_info)
      end
    end
  end

  describe '#validate_custom_object' do
    context 'when should_validate_custom_object? returns false' do
      it 'does not add error' do
        expect(errors).not_to receive(:add)
        validator.send(:validate_custom_object, field, field_details)
      end
    end

    context 'when should_validate_custom_object? returns true but invalid_custom_object? returns false' do
      let(:field_details) { { field_type: 'lookup' } }

      before do
        allow(Account.current).to receive(:old_sandbox?).and_return(true)
        allow(Account.current).to receive(:ticket_custom_lookup?).and_return(true)
        allow(Workspace.current).to receive(:global_workspace?).and_return(false)
      end

      it 'does not add error' do
        expect(errors).not_to receive(:add)
        validator.send(:validate_custom_object, field, field_details)
      end
    end

    context 'when both validation conditions are met' do
      let(:field_details) do
        {
          field_type: 'lookup',
          field_options: { 'data_source' => 'bo_test' }
        }
      end

      before do
        allow(Account.current).to receive(:old_sandbox?).and_return(true)
        allow(Account.current).to receive(:ticket_custom_lookup?).and_return(true)
        allow(Workspace.current).to receive(:global_workspace?).and_return(true)
      end

      it 'adds error' do
        expect(errors).to receive(:add).with(:base, 'Error Message')
        validator.send(:validate_custom_object, field, field_details)
      end
    end

    context 'when should_validate_custom_object? returns true and invalid_custom_object? returns true' do
      let(:field_details) do
        {
          field_type: 'lookup',
          field_options: { 'data_source' => 'bo_standard_object' }
        }
      end

      before do
        allow(Account.current).to receive(:old_sandbox?).and_return(true)
        allow(Account.current).to receive(:ticket_custom_lookup?).and_return(true)
        allow(Workspace.current).to receive(:global_workspace?).and_return(true)
      end

      it 'adds error for invalid custom object' do
        expect(errors).to receive(:add).with(:base, 'Error Message')
        validator.send(:validate_custom_object, field, field_details)
      end
    end
  end

  describe '#should_validate_custom_object?' do
    context 'when all conditions are met' do
      let(:field_details) { { field_type: 'lookup' } }

      before do
        allow(Account.current).to receive(:old_sandbox?).and_return(true)
        allow(Account.current).to receive(:ticket_custom_lookup?).and_return(true)
      end

      it 'returns true' do
        result = validator.send(:should_validate_custom_object?, field_details)
        expect(result).to be true
      end
    end

    context 'when Account.current.old_sandbox? is false' do
      let(:field_details) { { field_type: 'lookup' } }

      before do
        allow(Account.current).to receive(:old_sandbox?).and_return(false)
        allow(Account.current).to receive(:ticket_custom_lookup?).and_return(true)
      end

      it 'returns false' do
        result = validator.send(:should_validate_custom_object?, field_details)
        expect(result).to be false
      end
    end

    context 'when Account.current.ticket_custom_lookup? is false' do
      let(:field_details) { { field_type: 'lookup' } }

      before do
        allow(Account.current).to receive(:old_sandbox?).and_return(true)
        allow(Account.current).to receive(:ticket_custom_lookup?).and_return(false)
      end

      it 'returns false' do
        result = validator.send(:should_validate_custom_object?, field_details)
        expect(result).to be false
      end
    end

    context 'when field_type is not lookup' do
      let(:field_details) { { field_type: 'text' } }

      before do
        allow(Account.current).to receive(:old_sandbox?).and_return(true)
        allow(Account.current).to receive(:ticket_custom_lookup?).and_return(true)
      end

      it 'returns false' do
        result = validator.send(:should_validate_custom_object?, field_details)
        expect(result).to be false
      end
    end

    context 'when field_details[:field_type] is nil' do
      let(:field_details) { { field_type: nil } }

      before do
        allow(Account.current).to receive(:old_sandbox?).and_return(true)
        allow(Account.current).to receive(:ticket_custom_lookup?).and_return(true)
      end

      it 'returns false' do
        result = validator.send(:should_validate_custom_object?, field_details)
        expect(result).to be false
      end
    end
  end

  describe '#invalid_custom_object?' do
    context 'when data_source does not start with bo_' do
      let(:field_details) { { field_options: { 'data_source' => 'custom_source' } } }

      it 'returns false' do
        result = validator.send(:invalid_custom_object?, field_details)
        expect(result).to be false
      end
    end

    context 'when data_source starts with bo_ and workspace is global' do
      let(:field_details) { { field_options: { 'data_source' => 'bo_test' } } }

      before do
        allow(Workspace.current).to receive(:global_workspace?).and_return(true)
      end

      it 'returns true' do
        result = validator.send(:invalid_custom_object?, field_details)
        expect(result).to be true
      end
    end

    context 'when data_source starts with bo_ but workspace is not global' do
      let(:field_details) { { field_options: { 'data_source' => 'bo_test' } } }

      before do
        allow(Workspace.current).to receive(:global_workspace?).and_return(false)
      end

      it 'returns false' do
        result = validator.send(:invalid_custom_object?, field_details)
        expect(result).to be false
      end
    end

    context 'when field_options is nil' do
      let(:field_details) { {} }

      it 'returns false' do
        result = validator.send(:invalid_custom_object?, field_details)
        expect(result).to be false
      end
    end

    context 'when field_options is empty' do
      let(:field_details) { { field_options: {} } }

      it 'returns false' do
        result = validator.send(:invalid_custom_object?, field_details)
        expect(result).to be false
      end
    end

    context 'when field_options["data_source"] is nil' do
      let(:field_details) { { field_options: { 'data_source' => nil } } }

      it 'returns false' do
        result = validator.send(:invalid_custom_object?, field_details)
        expect(result).to be false
      end
    end

    context 'when field_options["data_source"] is empty string' do
      let(:field_details) { { field_options: { 'data_source' => '' } } }

      it 'returns false' do
        result = validator.send(:invalid_custom_object?, field_details)
        expect(result).to be false
      end
    end

    context 'when data_source starts with bo_ exactly' do
      let(:field_details) { { field_options: { 'data_source' => 'bo_' } } }

      before do
        allow(Workspace.current).to receive(:global_workspace?).and_return(true)
      end

      it 'returns true when workspace is global' do
        result = validator.send(:invalid_custom_object?, field_details)
        expect(result).to be true
      end
    end

    context 'when data_source starts with bo_ with different casing' do
      let(:field_details) { { field_options: { 'data_source' => 'BO_test' } } }

      before do
        allow(Workspace.current).to receive(:global_workspace?).and_return(true)
      end

      it 'returns false when not starting with bo_' do
        result = validator.send(:invalid_custom_object?, field_details)
        expect(result).to be false
      end
    end
  end
end
