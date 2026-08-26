# frozen_string_literal: true
require 'spec_helper'
require 'ostruct'
RSpec.describe Catalog::RequestItemsFieldValidation do
  it 'returns choice values in id' do
    field_request_params = ActionController::Parameters.new({ 'cf_multi_select_dropdown' => ['1'] })
    default_field_names = [{custom_fields: {}}]
    options = { journey_validator: true }
    allow(described_class).to receive(:validate_field_type)
    allow_any_instance_of(Catalog::ItemFormField).to receive(:field_type).and_return('custom_multi_select_dropdown')
    allow_any_instance_of(Catalog::ItemFormField).to receive(:choices).and_return([OpenStruct.new(id: 1)])
    fields = Catalog::Item.first.fields
    response = described_class.new(field_request_params, fields, default_field_names, false, options).send(:choice_values, fields.first, nil)
    expect(response).to(eq([1]))
  end

  it 'returns choice values in name' do
    field_request_params = ActionController::Parameters.new({ 'cf_multi_select_dropdown' => ['1'] })
    default_field_names = [{custom_fields: {}}]
    options = {}
    allow(described_class).to receive(:validate_field_type)
    allow_any_instance_of(Catalog::ItemFormField).to receive(:field_type).and_return('custom_multi_select_dropdown')
    allow_any_instance_of(Catalog::ItemFormField).to receive(:choices).and_return([OpenStruct.new(value: '10 GB')])
    fields = Catalog::Item.first.fields
    response = described_class.new(field_request_params, fields, default_field_names, false, options).send(:choice_values, fields.first, nil)
    expect(response).to(eq(['10 GB']))
  end

  describe '#validate_field_type' do
    describe 'support portal: skipping non-editable non-formula fields (line 25)' do
      let(:default_field_names) { [{ custom_fields: {} }] }
      let(:options) { {} }
      let(:params) { ActionController::Parameters.new({}) }

      before do
        allow(Account).to receive(:current).and_return(Account.first)
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
        allow(Current).to receive(:private_api?).and_return(true)
      end

      let(:non_editable_non_formula_field) do
        instance_double(
          'Catalog::ItemFormField',
          api_name: 'cf_readonly',
          name: 'cf_readonly',
          label: 'Readonly',
          field_type: 'custom_text',
          requester_can_edit?: false,
          formula_field?: false,
          has_section?: false,
          nested_fields: nil,
          formatted_nested_choices: nil,
          required: false,
          choices: []
        )
      end

      it 'skips mapping and validation when support portal, requester cannot edit, and field is not a formula field' do
        validator = described_class.new(
          params,
          [non_editable_non_formula_field],
          default_field_names,
          true,
          options
        )

        expect(validator.field_param_name).to eq({})
      end

      it 'still maps and validates formula fields when support portal and requester cannot edit' do
        formula_field = instance_double(
          'Catalog::ItemFormField',
          api_name: 'cf_formula',
          name: 'cf_formula',
          label: 'Formula',
          field_type: 'custom_text',
          requester_can_edit?: false,
          formula_field?: true,
          has_section?: false,
          nested_fields: nil,
          formatted_nested_choices: nil,
          required: false,
          choices: []
        )

        validator = described_class.new(params, [formula_field], default_field_names, true, options)

        expect(validator.field_param_name).to eq('cf_formula' => 'cf_formula')
      end

      it 'does not skip non-editable non-formula fields when not on support portal' do
        validator = described_class.new(
          params,
          [non_editable_non_formula_field],
          default_field_names,
          false,
          options
        )

        expect(validator.field_param_name).to eq('cf_readonly' => 'cf_readonly')
      end
    end
  end

  describe 'validate_field_attachment_limit invocation' do
    let(:default_field_names) { [{custom_fields: {}}] }
    let(:options) { { journey_validator: true } }

    it 'calls validate_field_attachment_limit only when itsm_sr_new_fields is enabled and field is custom_attachment' do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      allow(Current).to receive(:private_api?).and_return(true)
      params = ActionController::Parameters.new({ 'cf_attachment' => [1] })
      field = instance_double('Catalog::ItemFormField')
      allow(field).to receive(:api_name).with(any_args).and_return('cf_attachment')
      allow(field).to receive(:name).and_return('cf_attachment')
      allow(field).to receive(:label).and_return('Attachment')
      allow(field).to receive(:field_type).and_return('custom_attachment')
      allow(field).to receive(:requester_can_edit?).and_return(true)
      allow(field).to receive(:has_section?).and_return(false)
      allow(field).to receive(:nested_fields).and_return(nil)
      allow(field).to receive(:formatted_nested_choices).and_return(nil)
      allow(field).to receive(:required).and_return(false)
      allow(field).to receive(:choices).and_return([])
      allow(field).to receive(:field_options).and_return({ max_attachment_limit: 5, allowed_file_types: '[]' })

      # Method is called with 3 args: field, validation_hash, sanitized_name (journey_validator: true => api_name returns field.name)
      expect_any_instance_of(described_class).to receive(:validate_field_attachment_limit).with(field, kind_of(Hash), 'cf_attachment')
      described_class.new(params, [field], default_field_names, false, options)
    end

    it 'does not call validate_field_attachment_limit when itsm_sr_new_fields is disabled even for custom_attachment' do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(false)
      allow(Current).to receive(:private_api?).and_return(true)
      params = ActionController::Parameters.new({ 'cf_attachment' => [1] })
      field = instance_double('Catalog::ItemFormField')
      allow(field).to receive(:api_name).with(any_args).and_return('cf_attachment')
      allow(field).to receive(:name).and_return('cf_attachment')
      allow(field).to receive(:label).and_return('Attachment')
      allow(field).to receive(:field_type).and_return('custom_attachment')
      allow(field).to receive(:requester_can_edit?).and_return(true)
      allow(field).to receive(:has_section?).and_return(false)
      allow(field).to receive(:nested_fields).and_return(nil)
      allow(field).to receive(:formatted_nested_choices).and_return(nil)
      allow(field).to receive(:required).and_return(false)
      allow(field).to receive(:choices).and_return([])
      allow(field).to receive(:field_options).and_return({ max_attachment_limit: 5, allowed_file_types: '[]' })

      expect_any_instance_of(described_class).not_to receive(:validate_field_attachment_limit)
      described_class.new(params, [field], default_field_names, false, options)
    end

    context 'when journey_validator is false (API mode)' do
      it 'corrects attachment field value with sanitized param key after validate_field_attachment_limit' do
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
        allow(Account).to receive(:current).and_return(Account.first)

        Account.first.id
        attachment_ids = [123, 456]

        # Params are passed with unsanitized keys, but will be sanitized in initialize
        params = ActionController::Parameters.new({ 'cf_attachment' => attachment_ids })

        field = instance_double('Catalog::ItemFormField')
        allow(field).to receive(:api_name).with(any_args).and_return('cf_attachment')
        allow(field).to receive(:name).and_return('cf_attachment')
        allow(field).to receive(:field_type).and_return('custom_attachment')
        allow(field).to receive(:requester_can_edit?).and_return(true)
        allow(field).to receive(:has_section?).and_return(false)
        allow(field).to receive(:nested_fields).and_return(nil)
        allow(field).to receive(:formatted_nested_choices).and_return(nil)
        allow(field).to receive(:required).and_return(false)
        allow(field).to receive(:choices).and_return([])
        allow(field).to receive(:field_options).and_return({ max_attachment_limit: 5, allowed_file_types: [] })
        allow(field).to receive(:respond_to?).with(:label).and_return(true)
        allow(field).to receive(:label).and_return('Attachment Field')

        # journey_validator: false means params will be sanitized with account_id
        options = { journey_validator: false }

        validator = described_class.new(params, [field], default_field_names, false, options)

        # When journey_validator is false, params are sanitized and key is "cf_attachment_#{account_id}"
        sanitized_key = "cf_attachment_#{Account.first.id}"
        expect(validator.custom_field_attachments[sanitized_key]).to be_present
        expect(validator.custom_field_attachments[sanitized_key][:value]).to eq(attachment_ids)
      end
    end
  end

  describe '#custom_attachment_validation_hash' do
    let(:default_field_names) { [{ custom_fields: {} }] }
    let(:options) { {} }
    let(:params) { ActionController::Parameters.new({ 'cf_attachment' => [1, 2] }) }
    let(:field) do
      instance_double('Catalog::ItemFormField',
        api_name: 'attachment_field',
        name: 'attachment_field',
        label: 'Attachment Field',
        field_type: 'custom_attachment',
        requester_can_edit?: true,
        has_section?: false,
        nested_fields: nil,
        formatted_nested_choices: nil,
        required: false,
        choices: [],
        field_options: { max_attachment_limit: 5, allowed_file_types: '[]' }
      )
    end

    before do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
    end

    context 'when private API' do
      before do
        allow(Current).to receive(:private_api?).and_return(true)
        allow_any_instance_of(described_class).to receive(:uploaded_files?).and_return(false) # simulate no uploaded files
      end

      it 'returns FIELD_TYPE_VS_DATATYPE for custom_attachment' do
        validator = described_class.new(params, [field], default_field_names, false, options)
        result = validator.send(:custom_attachment_validation_hash)

        expect(result).to eq(Catalog::ApiItemConstants::FIELD_TYPE_VS_DATATYPE[:custom_attachment])
      end
    end

    context 'when public API' do
      before do
        allow(Current).to receive(:private_api?).and_return(false)
        allow_any_instance_of(described_class).to receive(:uploaded_files?).and_return(true) # simulate files present
      end

      it 'returns FIELD_TYPE_VS_DATATYPE_PUBLIC_API for custom_attachment' do
        validator = described_class.new(params, [field], default_field_names, false, options)
        result = validator.send(:custom_attachment_validation_hash)

        expect(result).to eq(Catalog::ApiItemConstants::FIELD_TYPE_VS_DATATYPE_PUBLIC_API[:custom_attachment])
      end
    end
  end

  describe 'FormService::Attachment::ValidationHelper' do
    let(:default_field_names) { [{ custom_fields: {} }] }
    let(:options) { {} }
    let(:field) do
      instance_double('Catalog::ItemFormField',
        api_name: 'cf_attachment',
        name: 'cf_attachment',
        label: 'Attachment',
        field_type: 'custom_attachment',
        requester_can_edit?: true,
        has_section?: false,
        nested_fields: nil,
        formatted_nested_choices: nil,
        required: false,
        choices: [],
        field_options: { max_attachment_limit: 5, allowed_file_types: '[".jpg", ".png"]' }
      )
    end

    before do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
    end

    describe '#compute_uploaded_files_size' do
      before { allow(Current).to receive(:private_api?).and_return(false) }

      it 'returns 0 for blank uploaded_files (line 70)' do
        params = ActionController::Parameters.new({ 'cf_attachment' => [] })
        validator = described_class.new(params, [field], default_field_names, false, options)

        result = validator.send(:compute_uploaded_files_size, nil)
        expect(result).to eq(0)
      end

      it 'sums file sizes for valid uploaded files (line 71)' do
        file1 = double('UploadedFile', size: 1024)
        file2 = double('UploadedFile', size: 2048)
        params = ActionController::Parameters.new({ 'cf_attachment' => [file1, file2] })
        validator = described_class.new(params, [field], default_field_names, false, options)

        result = validator.send(:compute_uploaded_files_size, [file1, file2])
        expect(result).to eq(3072)
      end

      it 'handles files without size method gracefully' do
        # Create a simple object that doesn't respond to :size
        file_without_size = Object.new
        params = ActionController::Parameters.new({ 'cf_attachment' => [] })
        validator = described_class.new(params, [field], default_field_names, false, options)

        result = validator.send(:compute_uploaded_files_size, [file_without_size])
        expect(result).to eq(0)
      end
    end

    describe '#compute_attachments_size_from_db' do
      before { allow(Current).to receive(:private_api?).and_return(true) }

      it 'returns 0 for blank attachment_ids (line 75)' do
        params = ActionController::Parameters.new({ 'cf_attachment' => [] })
        validator = described_class.new(params, [field], default_field_names, false, options)

        result = validator.send(:compute_attachments_size_from_db, :attachments, nil)
        expect(result).to eq(0)
      end

      it 'returns 0 for empty attachment_ids after compact' do
        params = ActionController::Parameters.new({ 'cf_attachment' => [nil, nil] })
        validator = described_class.new(params, [field], default_field_names, false, options)

        result = validator.send(:compute_attachments_size_from_db, :attachments, [nil, nil])
        expect(result).to eq(0)
      end
    end

    describe '#validate_field_attachment_extensions' do
      before { allow(Current).to receive(:private_api?).and_return(true) }

      it 'validates uploaded files directly when is_uploaded_file is true' do
        uploaded_file = ActionDispatch::Http::UploadedFile.new(
          tempfile: Tempfile.new(%w[test .jpg]),
          filename: 'test.jpg',
          type: 'image/jpeg'
        )
        params = ActionController::Parameters.new({ 'cf_attachment' => [uploaded_file] })
        validator = described_class.new(params, [field], default_field_names, false, options)
        validator.instance_variable_set(:@custom_field_attachments, {
          'cf_attachment' => { value: [uploaded_file], allowed_file_types: ['.jpg'], is_uploaded_file: true }
        })

        validator.send(:validate_field_attachment_extensions)
        expect(validator.errors[:cf_attachment]).to be_empty
      end

      it 'gets filename from content.original_filename for attachment objects' do
        mock_attachment = double('Attachment', content: double(original_filename: 'document.pdf'))
        params = ActionController::Parameters.new({ 'cf_attachment' => [1] })
        validator = described_class.new(params, [field], default_field_names, false, options)
        validator.instance_variable_set(:@custom_attachments_cache, { 1 => mock_attachment })
        validator.instance_variable_set(:@custom_field_attachments, {
          'cf_attachment' => { value: [1], allowed_file_types: ['.pdf'], is_uploaded_file: false }
        })

        validator.send(:validate_field_attachment_extensions)
        expect(validator.errors[:cf_attachment]).to be_empty
      end

      it 'adds error for invalid extension' do
        uploaded_file = ActionDispatch::Http::UploadedFile.new(
          tempfile: Tempfile.new(%w[test .exe]),
          filename: 'test.exe',
          type: 'application/x-msdownload'
        )
        params = ActionController::Parameters.new({ 'cf_attachment' => [uploaded_file] })
        validator = described_class.new(params, [field], default_field_names, false, options)
        validator.instance_variable_set(:@custom_field_attachments, {
          'cf_attachment' => { value: [uploaded_file], allowed_file_types: %w[.jpg .png], is_uploaded_file: true, label: 'Attachment' }
        })

        violations = validator.send(:validate_field_attachment_extensions)
        expect(violations).not_to be_empty
        validator.send(:add_attachment_count_and_extension_errors, [], violations)
        expect(validator.errors.details[:custom_field_attachments].any? { |e| e[:error] == :invalid_extension }).to be true
      end
    end
  end

  describe 'public vs private API validation rules' do
    let(:default_field_names) { [{ custom_fields: {} }] }
    let(:options) { {} }
    let(:field) do
      instance_double('Catalog::ItemFormField',
        api_name: 'cf_attachment',
        name: 'cf_attachment',
        label: 'Attachment',
        field_type: 'custom_attachment',
        requester_can_edit?: true,
        has_section?: false,
        nested_fields: nil,
        formatted_nested_choices: nil,
        required: false,
        choices: [],
        field_options: { max_attachment_limit: 5, allowed_file_types: '[]' }
      )
    end

    before do
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
    end

    context 'private API with integer IDs' do
      before { allow(Current).to receive(:private_api?).and_return(true) }

      it 'accepts array of integers' do
        params = ActionController::Parameters.new({ 'cf_attachment' => [1, 2, 3] })
        validator = described_class.new(params, [field], default_field_names, false, options)

        # Stub the attachment lookup
        mock_attachments = [1, 2, 3].map do |id|
          double('Helpdesk::Attachment', id: id, content_file_size: 1024, content: double(original_filename: "file#{id}.jpg"))
        end
        allow(Account.current).to receive_message_chain(:attachments, :find).and_return(mock_attachments)

        expect(validator.valid?).to be true
      end

      it 'rejects non-integer values' do
        params = ActionController::Parameters.new({ 'cf_attachment' => ['invalid'] })
        validator = described_class.new(params, [field], default_field_names, false, options)

        expect(validator.valid?).to be false
      end
    end

    context 'public API with uploaded files' do
      before do
        allow(Current).to receive(:private_api?).and_return(false)
        allow(AccountConstants).to receive(:max_attachment_size_bytes).and_return(100 * 1024 * 1024)
      end

      it 'accepts array of UploadedFile objects' do
        uploaded_file = ActionDispatch::Http::UploadedFile.new(
          tempfile: Tempfile.new(['test', '.jpg']),
          filename: 'test.jpg',
          type: 'image/jpeg'
        )

        param_key = "cf_attachment_#{Account.current.id}"
        params = ActionController::Parameters.new({ param_key => [uploaded_file] })
        validator = described_class.new(params, [field], default_field_names, false, options)

        expect(validator.valid?).to be true
      end

      it 'rejects integer IDs in public API' do
        params = ActionController::Parameters.new({ 'cf_attachment' => [1, 2] })
        validator = described_class.new(params, [field], default_field_names, false, options)

        expect(validator.valid?).to be false
      end
    end
  end
end
