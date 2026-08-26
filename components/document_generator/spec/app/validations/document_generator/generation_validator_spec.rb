# frozen_string_literal: true

require 'spec_helper'

RSpec.describe DocumentGenerator::GenerationValidator, type: :unit do
  let(:item_name) { Faker::Lorem.word }
  let(:template_name) { Faker::Lorem.word }
  let(:document_template) { double('DocumentTemplate', name: template_name, native_provider?: false) }
  let(:item) do
    double('Item',
           name: item_name,
           document?: true,
           esign_document?: false,
           auto_gen_document: false,
           document_template: document_template,
           all_mandatory_placeholders_resolved?: true)
  end
  let(:service_request) { double('ServiceRequest') }
  let(:requested_item) { double('RequestedItem', item: item, service_request: service_request) }
  let(:account) { double('Account', esm_doc_list_view?: false) }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(I18n).to receive(:t).and_call_original
    allow(I18n).to receive(:t).with(anything, hash_including(:name)).and_return('translated message')
  end

  describe '.validate' do
    it 'delegates to new(...).validate' do
      instance = double('GenerationValidator')
      allow(described_class).to receive(:new).with(requested_item).and_return(instance)
      allow(instance).to receive(:validate).and_return(Result.success)

      result = described_class.validate(requested_item)

      expect(instance).to have_received(:validate)
      expect(result).to be_success
    end
  end

  describe '#validate' do
    subject(:result) { described_class.new(requested_item, resolved_props: resolved_props, skip_auto_gen_check: skip_auto_gen_check).validate }

    let(:resolved_props) { nil }
    let(:skip_auto_gen_check) { false }

    context 'when item is not a document (fulfillment_settings_changed)' do
      before { allow(item).to receive(:document?).and_return(false) }

      it 'returns Result.error with fulfillment_settings_changed message' do
        expect(result).to be_failure
        expect(I18n).to have_received(:t).with('ticket_activities.doc_gen_via_workflow.fulfillment_option_changed', name: item_name)
      end
    end

    context 'when esignature limit is exceeded' do
      before do
        allow(item).to receive(:esign_document?).and_return(true)
        allow(document_template).to receive(:native_provider?).and_return(true)
        allow(Metering::Helper).to receive(:metering_method).with(:e_signature, :permitted?).and_return(false)
      end

      it 'returns Result.error with esignature_limit_exceeded message' do
        expect(result).to be_failure
        expect(I18n).to have_received(:t).with('ticket_activities.doc_gen_via_workflow.credits_exhausted', name: template_name)
      end
    end

    context 'when auto_gen_document is true and skip_auto_gen_check is false' do
      before { allow(item).to receive(:auto_gen_document).and_return(true) }

      it 'returns Result.error with marked_auto_gen_document message' do
        expect(result).to be_failure
        expect(I18n).to have_received(:t).with('ticket_activities.doc_gen_via_workflow.auto_send_enabled', name: template_name)
      end
    end

    context 'when auto_gen_document is true but skip_auto_gen_check is true' do
      let(:skip_auto_gen_check) { true }

      before do
        allow(item).to receive(:auto_gen_document).and_return(true)
        allow_any_instance_of(described_class).to receive(:doc_template_props).and_return({})
      end

      it 'skips auto_gen check and returns success' do
        expect(result).to be_success
      end
    end

    context 'when mandatory placeholders are not resolved (non-esm)' do
      before do
        allow_any_instance_of(described_class).to receive(:doc_template_props).and_return({})
        allow(item).to receive(:all_mandatory_placeholders_resolved?).with({}).and_return(false)
      end

      it 'returns Result.error with mandatory_placeholders_not_resolved message' do
        expect(result).to be_failure
        expect(I18n).to have_received(:t).with('ticket_activities.doc_gen_via_workflow.mandatory_placeholders_not_filled', name: template_name)
      end
    end

    context 'when field_type_mismatch via esm_doc_list_view path' do
      let(:form_fields) { [double('Field')] }
      let(:form) { double('Form', fields: form_fields) }
      let(:requested_doc) { double('RequestedDocument') }
      let(:validator_errors) { double('Errors', attribute_names: [:field_type_mismatch]) }
      let(:validator_instance) { double('FormFieldValueValidator', errors: validator_errors) }

      before do
        allow(account).to receive(:esm_doc_list_view?).and_return(true)
        allow(document_template).to receive(:form).and_return(form)
        allow(requested_item).to receive_message_chain(:requested_documents, :active, :unpublished, :last).and_return(requested_doc)
        allow(DocumentGenerator::Services::FormFieldValueValidator).to receive(:validate).and_return(validator_instance)
        allow_any_instance_of(described_class).to receive(:doc_template_props).and_return({})
      end

      it 'returns Result.error with field_type_mismatch message' do
        expect(result).to be_failure
        expect(I18n).to have_received(:t).with('ticket_activities.doc_gen_via_workflow.field_type_mismatch', name: template_name)
      end
    end

    context 'when all validations pass' do
      before do
        allow_any_instance_of(described_class).to receive(:doc_template_props).and_return({})
        allow(item).to receive(:all_mandatory_placeholders_resolved?).with({}).and_return(true)
      end

      it 'returns Result.success' do
        expect(result).to be_success
      end
    end
  end

  describe '#error_message_for' do
    let(:validator) { described_class.new(requested_item) }

    it 'uses item.name for :fulfillment_settings_changed' do
      validator.error_message_for(:fulfillment_settings_changed)

      expect(I18n).to have_received(:t).with('ticket_activities.doc_gen_via_workflow.fulfillment_option_changed', name: item_name)
    end

    it 'uses document_template.name for other error codes' do
      validator.error_message_for(:esignature_limit_exceeded)

      expect(I18n).to have_received(:t).with('ticket_activities.doc_gen_via_workflow.credits_exhausted', name: template_name)
    end

    it 'falls back to unknown_error key for unrecognized error code' do
      validator.error_message_for(:nonexistent_code)

      expect(I18n).to have_received(:t).with('ticket_activities.doc_gen_via_workflow.unknown_error', name: template_name)
    end
  end

  describe 'esignature_limit_exceeded? (private)' do
    let(:validator) { described_class.new(requested_item) }

    context 'when esign + native_provider + metering not permitted' do
      before do
        allow(item).to receive(:esign_document?).and_return(true)
        allow(document_template).to receive(:native_provider?).and_return(true)
        allow(Metering::Helper).to receive(:metering_method).with(:e_signature, :permitted?).and_return(false)
      end

      it 'returns true' do
        expect(validator.send(:esignature_limit_exceeded?)).to be true
      end
    end

    context 'when item is not esign_document' do
      before do
        allow(item).to receive(:esign_document?).and_return(false)
      end

      it 'returns false' do
        expect(validator.send(:esignature_limit_exceeded?)).to be false
      end
    end

    context 'when document_template is not native_provider' do
      before do
        allow(item).to receive(:esign_document?).and_return(true)
        allow(document_template).to receive(:native_provider?).and_return(false)
      end

      it 'returns false' do
        expect(validator.send(:esignature_limit_exceeded?)).to be false
      end
    end

    context 'when metering is permitted' do
      before do
        allow(item).to receive(:esign_document?).and_return(true)
        allow(document_template).to receive(:native_provider?).and_return(true)
        allow(Metering::Helper).to receive(:metering_method).with(:e_signature, :permitted?).and_return(true)
      end

      it 'returns false' do
        expect(validator.send(:esignature_limit_exceeded?)).to be false
      end
    end
  end

  describe 'validate_form_fields (private)' do
    let(:validator) { described_class.new(requested_item) }

    context 'when esm_doc_list_view? is false' do
      let(:doc_props) { { Faker::Lorem.word => Faker::Lorem.sentence } }

      before do
        allow(validator).to receive(:doc_template_props).and_return(doc_props)
      end

      it 'uses all_mandatory_placeholders_resolved? and sets field_type_valid to true' do
        allow(item).to receive(:all_mandatory_placeholders_resolved?).with(doc_props).and_return(true)

        result = validator.send(:validate_form_fields)

        expect(result[:placeholders_resolved]).to be true
        expect(result[:field_type_valid]).to be true
      end

      it 'returns placeholders_resolved false when placeholders not resolved' do
        allow(item).to receive(:all_mandatory_placeholders_resolved?).with(doc_props).and_return(false)

        result = validator.send(:validate_form_fields)

        expect(result[:placeholders_resolved]).to be false
        expect(result[:field_type_valid]).to be true
      end
    end

    context 'when esm_doc_list_view? is true' do
      let(:form_fields) { [double('Field')] }
      let(:form) { double('Form', fields: form_fields) }
      let(:requested_doc) { double('RequestedDocument') }
      let(:doc_props) { { Faker::Lorem.word => Faker::Lorem.sentence } }

      before do
        allow(account).to receive(:esm_doc_list_view?).and_return(true)
        allow(document_template).to receive(:form).and_return(form)
        allow(requested_item).to receive_message_chain(:requested_documents, :active, :unpublished, :last).and_return(requested_doc)
        allow(validator).to receive(:doc_template_props).and_return(doc_props)
      end

      it 'delegates to FormFieldValueValidator and returns correct flags when no errors' do
        validator_instance = double('FormFieldValueValidator', errors: double('Errors', attribute_names: []))
        allow(DocumentGenerator::Services::FormFieldValueValidator).to receive(:validate)
          .with(doc_props, requested_item, requested_doc, form_fields)
          .and_return(validator_instance)

        result = validator.send(:validate_form_fields)

        expect(result[:placeholders_resolved]).to be true
        expect(result[:field_type_valid]).to be true
      end

      it 'returns placeholders_resolved false when mandatory_field_missing error present' do
        validator_instance = double('FormFieldValueValidator', errors: double('Errors', attribute_names: [:mandatory_field_missing]))
        allow(DocumentGenerator::Services::FormFieldValueValidator).to receive(:validate)
          .with(doc_props, requested_item, requested_doc, form_fields)
          .and_return(validator_instance)

        result = validator.send(:validate_form_fields)

        expect(result[:placeholders_resolved]).to be false
        expect(result[:field_type_valid]).to be true
      end

      it 'returns field_type_valid false when field_type_mismatch error present' do
        validator_instance = double('FormFieldValueValidator', errors: double('Errors', attribute_names: [:field_type_mismatch]))
        allow(DocumentGenerator::Services::FormFieldValueValidator).to receive(:validate)
          .with(doc_props, requested_item, requested_doc, form_fields)
          .and_return(validator_instance)

        result = validator.send(:validate_form_fields)

        expect(result[:placeholders_resolved]).to be true
        expect(result[:field_type_valid]).to be false
      end
    end
  end

  describe 'doc_template_props (private)' do
    let(:validator) { described_class.new(requested_item, resolved_props: resolved_props) }

    context 'when resolved_props has :doc_template_props' do
      let(:props) { { Faker::Lorem.word => Faker::Lorem.sentence } }
      let(:resolved_props) { { doc_template_props: props } }

      it 'returns the pre-resolved props' do
        expect(validator.send(:doc_template_props)).to eq(props)
      end
    end

    context 'when resolved_props is nil and esm_doc_list_view? is true' do
      let(:resolved_props) { nil }
      let(:resolved) { { Faker::Lorem.word => Faker::Lorem.sentence } }

      before do
        allow(account).to receive(:esm_doc_list_view?).and_return(true)
        allow(validator).to receive(:resolve_placeholder_properties)
          .with(requested_item, service_request, template_key: 'field_name')
          .and_return(resolved)
      end

      it 'calls resolve_placeholder_properties with template_key field_name' do
        expect(validator.send(:doc_template_props)).to eq(resolved)
      end
    end

    context 'when resolved_props is nil and esm_doc_list_view? is false' do
      let(:resolved_props) { nil }
      let(:resolved) { { Faker::Lorem.word => Faker::Lorem.sentence } }

      before do
        allow(account).to receive(:esm_doc_list_view?).and_return(false)
        allow(validator).to receive(:resolve_placeholder_properties)
          .with(requested_item, service_request)
          .and_return(resolved)
      end

      it 'calls resolve_placeholder_properties without template_key' do
        expect(validator.send(:doc_template_props)).to eq(resolved)
      end
    end
  end
end
