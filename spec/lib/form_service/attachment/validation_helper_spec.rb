# frozen_string_literal: true
require 'spec_helper'

RSpec.describe FormService::Attachment::ValidationHelper, type: :model do
  class DummyValidator
    include FormService::Attachment::ValidationHelper
    include ActiveModel::Validations
    include ActionView::Helpers::NumberHelper

    attr_reader :default_attachments
    attr_reader :custom_field_attachments
    attr_accessor :is_private_api

    def initialize(params = {})
      @params = params
      @default_attachments = []
      @custom_field_attachments = {}
      @is_private_api = true # Default to private API behavior for existing tests
    end

    def private_api?
      @is_private_api
    end
  end

  let(:params) { {} }
  let(:validator) { DummyValidator.new(params) }

  describe '#initialize_attachments' do
    it 'initializes with empty defaults when nil' do
      validator.send(:initialize_attachments, nil)
      expect(validator.instance_variable_get(:@default_attachments)).to eq([])
      expect(validator.instance_variable_get(:@custom_field_attachments)).to eq({})
    end

    it 'sets default attachments and resets custom_field_attachments' do
      validator.send(:initialize_attachments, [1, 2])
      expect(validator.instance_variable_get(:@default_attachments)).to match_array([1, 2])
      expect(validator.instance_variable_get(:@custom_field_attachments)).to eq({})
    end
  end

  describe '#validate_field_attachment_limit' do
    it 'stores attachments metadata (label, max_count) and sets custom_length for validation' do
      field = double('Field',
                    name: 'cf_attach',
                    label: 'Document',
                    field_options: { max_attachment_limit: '3', allowed_file_types: '[".pdf",".jpg"]' })
      params_with_cf = { 'cf_attach' => [11, 12] }
      validator_with_cf = DummyValidator.new(params_with_cf)

      validation_hash = {}
      validator_with_cf.send(:validate_field_attachment_limit, field, validation_hash)
      expect(validation_hash[:custom_length]).to eq({ maximum: 3, element_type: 'Attachments' })
      stored = validator_with_cf.instance_variable_get(:@custom_field_attachments)['cf_attach']
      expect(stored[:allowed_file_types]).to match_array(%w(.pdf .jpg))
      expect(stored[:value]).to match_array([11, 12])
      expect(stored[:label]).to eq('Document')
      expect(stored[:max_count]).to eq(3)
    end
  end

  describe '#fetch_allowed_file_types' do
    it 'returns [] for nil' do
      field = double('Field', field_options: { allowed_file_types: nil })
      expect(validator.send(:fetch_allowed_file_types, field)).to eq([])
    end

    it "returns [] for string '[]'" do
      field = double('Field', field_options: { allowed_file_types: '[]' })
      expect(validator.send(:fetch_allowed_file_types, field)).to eq([])
    end

    it 'parses JSON string to array' do
      field = double('Field', field_options: { allowed_file_types: '[".pdf",".png"]' })
      expect(validator.send(:fetch_allowed_file_types, field)).to match_array(%w(.pdf .png))
    end

    it 'returns array as-is' do
      field = double('Field', field_options: { allowed_file_types: %w(.doc .xls) })
      expect(validator.send(:fetch_allowed_file_types, field)).to match_array(%w(.doc .xls))
    end

    it 'returns [] on parse error' do
      field = double('Field', field_options: { allowed_file_types: 'not_json' })
      expect(validator.send(:fetch_allowed_file_types, field)).to eq([])
    end
  end

  describe 'attachments flow' do
    before do
      allow(AccountConstants).to receive(:max_attachment_size_bytes).and_return(40 * 1024 * 1024)
    end

    it 'calls validate_field_attachments_size then count and extension validators then add_attachment_count_and_extension_errors' do
      validator.instance_variable_set(:@custom_field_attachments, { 'cf_attach' => { value: [101], allowed_file_types: ['.pdf'] } })
      expect(validator).to receive(:validate_field_attachments_size).once.and_call_original
      allow(validator).to receive(:compute_default_attachments_size).and_return(0)
      allow(validator).to receive(:compute_custom_attachments_size).and_return(0)
      expect(validator).to receive(:validate_attachment_field_counts).once.and_return([])
      expect(validator).to receive(:validate_field_attachment_extensions).with(no_args).once.and_return([])
      expect(validator).to receive(:add_attachment_count_and_extension_errors).with([], []).once
      validator.send(:field_attachments)
    end

    it 'does not call validate_field_attachment_extensions when custom_field_attachments error is present' do
      # Make custom_field_attachments present and add an error that short-circuits
      validator.instance_variable_set(:@custom_field_attachments, { 'cf_attach' => { value: [101], allowed_file_types: ['.pdf'] } })
      allow(validator).to receive(:validate_field_attachments_size) do
        validator.errors.add(:custom_field_attachments, :invalid)
      end
      expect(validator).not_to receive(:validate_field_attachment_extensions)
      validator.send(:field_attachments)
    end

    it 'field_attachments returns early when custom_field_attachments is blank' do
      validator.send(:initialize_attachments, nil)
      expect { validator.send(:field_attachments) }.not_to change { validator.errors.size }
    end

    it 'field_attachments returns early when itsm_sr_new_fields is enabled and custom_field_attachments is blank' do
      validator.send(:initialize_attachments, nil)
      allow(Account).to receive(:current).and_return(double(itsm_sr_new_fields?: true))
      expect(validator).not_to receive(:validate_field_attachments_size)
      expect(validator).not_to receive(:validate_field_attachment_extensions)
      expect { validator.send(:field_attachments) }.not_to change { validator.errors.size }
    end

    it 'field_attachments proceeds when itsm_sr_new_fields is enabled and custom_field_attachments present' do
      allow(Account).to receive(:current).and_return(double(itsm_sr_new_fields?: true))
      validator.instance_variable_set(:@custom_field_attachments, { 'cf_attach' => { value: [101], allowed_file_types: ['.pdf'] } })
      allow(validator).to receive(:compute_default_attachments_size).and_return(0)
      allow(validator).to receive(:compute_custom_attachments_size).and_return(0)
      expect(validator).to receive(:validate_field_attachments_size).once.and_call_original
      expect(validator).to receive(:validate_field_attachment_extensions).with(no_args).once.and_return([])
      validator.send(:field_attachments)
    end

    it 'validate_field_attachments_size adds :invalid_size when total exceeds limit' do
      allow(validator).to receive(:default_attachments).and_return([1, 2])
      account = double(id: 1)
      allow(Account).to receive(:current).and_return(account)
      default_scope = double
      custom_scope = double
      allow(account).to receive(:attachments).and_return(default_scope, custom_scope)
      allow(default_scope).to receive(:where).with(id: [1, 2]).and_return(
        [double(content_file_size: 30 * 1024 * 1024), double(content_file_size: 30 * 1024 * 1024)]
      )
      allow(custom_scope).to receive(:find).with([9]).and_return([double(id: 9, content_file_size: 20 * 1024 * 1024)])
      validator.instance_variable_set(:@custom_field_attachments, { cf: { value: [9] } })
      validator.send(:validate_field_attachments_size)
      details = validator.errors.details[:attachments]
      expect(details.any? { |e| e[:error] == :invalid_size }).to be(true)
    end

    it 'compute_default_attachments_size sums sizes' do
      allow(validator).to receive(:default_attachments).and_return([1, 2])
      account = double(id: 1)
      allow(Account).to receive(:current).and_return(account)
      scope = double
      allow(account).to receive(:attachments).and_return(scope)
      allow(scope).to receive(:where).with(id: [1, 2]).and_return([double(content_file_size: 5), double(content_file_size: 7)])
      expect(validator.send(:compute_default_attachments_size, :attachments)).to eq(12)
    end

    it 'validate_field_attachments_size adds :custom_field_attachments invalid when custom sum fails' do
      validator.instance_variable_set(:@custom_field_attachments, { cf: { value: [99] } })
      allow(validator).to receive(:default_attachments).and_return([])
      account = double(id: 1)
      allow(Account).to receive(:current).and_return(account)
      scope = double
      allow(account).to receive(:attachments).and_return(scope)
      allow(scope).to receive(:find).with([99]).and_raise(StandardError)
      validator.send(:validate_field_attachments_size)
      expect(validator.errors.added?(:custom_field_attachments, :invalid)).to be(true)
    end

    it 'compute_custom_attachments_size sums sizes and sets cache' do
      validator.instance_variable_set(:@custom_field_attachments, { cf: { value: [11, 12] } })
      att_one = double(id: 11, content_file_size: 4)
      att_two = double(id: 12, content_file_size: 6)
      account = double(id: 1)
      allow(Account).to receive(:current).and_return(account)
      scope = double
      allow(account).to receive(:attachments).and_return(scope)
      allow(scope).to receive(:find).with([11, 12]).and_return([att_one, att_two])
      total = validator.send(:compute_custom_attachments_size, :attachments)
      expect(total).to eq(10)
      cache = validator.instance_variable_get(:@custom_attachments_cache)
      expect(cache.keys).to match_array([11, 12])
    end

    it 'validate_field_attachment_extensions returns violation list for disallowed ext and add_attachment_count_and_extension_errors adds invalid_extension' do
      content = double(original_filename: 'image.jpg')
      att = double(id: 101, content: content)
      validator.instance_variable_set(:@custom_field_attachments, {
        'cf_attach' => { value: [101], allowed_file_types: ['.pdf'], label: 'Document' }
      })
      validator.instance_variable_set(:@custom_attachments_cache, { 101 => att })
      violations = validator.send(:validate_field_attachment_extensions)
      expect(violations).to match([{ field_label: 'Document', params: { field_label: 'Document', extensions_list: 'JPG' } }])
      expect(validator.errors).to be_empty
      validator.send(:add_attachment_count_and_extension_errors, [], violations)
      details = validator.errors.details[:custom_field_attachments]
      expect(details.any? { |e| e[:error] == :invalid_extension }).to be(true)
    end

    it 'validate_field_attachment_extensions returns empty array when extension allowed' do
      content = double(original_filename: 'file.pdf')
      att = double(id: 101, content: content)
      validator.instance_variable_set(:@custom_field_attachments, {
        'cf_attach' => { value: [101], allowed_file_types: ['.pdf'] }
      })
      validator.instance_variable_set(:@custom_attachments_cache, { 101 => att })
      expect(validator.send(:validate_field_attachment_extensions)).to eq([])
      expect(validator.errors).to be_empty
    end

    it 'compute_custom_attachments_size returns 0 when attachment ids are blank' do
      # no custom_field_attachments set => blank ids
      validator.send(:initialize_attachments, nil)
      expect(validator.send(:compute_custom_attachments_size, :attachments)).to eq(0)
      # also when values are empty arrays
      validator.instance_variable_set(:@custom_field_attachments, { cf: { value: [] } })
      expect(validator.send(:compute_custom_attachments_size, :attachments)).to eq(0)
    end

    it 'validate_field_attachment_extensions returns empty when values are blank' do
      validator.instance_variable_set(:@custom_field_attachments, {
        'cf_attach' => { value: [], allowed_file_types: ['.pdf'] }
      })
      validator.instance_variable_set(:@custom_attachments_cache, {})
      expect(validator.send(:validate_field_attachment_extensions)).to eq([])
    end

    it 'validate_field_attachment_extensions returns empty when allowed types are blank' do
      validator.instance_variable_set(:@custom_field_attachments, {
        'cf_attach' => { value: [101], allowed_file_types: [] }
      })
      validator.instance_variable_set(:@custom_attachments_cache, {})
      expect(validator.send(:validate_field_attachment_extensions)).to eq([])
    end

    it 'validate_field_attachment_extensions returns empty when ids missing from cache' do
      validator.instance_variable_set(:@custom_field_attachments, {
        'cf_attach' => { value: [999], allowed_file_types: ['.pdf'] }
      })
      validator.instance_variable_set(:@custom_attachments_cache, {})
      expect(validator.send(:validate_field_attachment_extensions)).to eq([])
    end

    it 'validate_field_attachment_extensions returns empty when cache is nil' do
      validator.instance_variable_set(:@custom_field_attachments, {
        'cf_attach' => { value: [101], allowed_file_types: ['.pdf'] }
      })
      expect(validator.send(:validate_field_attachment_extensions)).to eq([])
    end

    it 'validate_attachment_field_counts returns violation list and does not add errors' do
      validator.instance_variable_set(:@custom_field_attachments, {
        'cf_attach' => { value: [1, 2, 3], max_count: 2, label: 'Document' }
      })
      violations = validator.send(:validate_attachment_field_counts)
      expect(violations).to match([{
        field_label: 'Document',
        params: hash_including(
          field_label: 'Document',
          current_count: 3,
          max_count: 2,
          file_or_files: 'files'
        )
      }])
      expect(validator.errors).to be_empty
    end

    it 'add_attachment_count_and_extension_errors adds combined error when same field has count and extension violations' do
      count_violations = [{
        field_label: 'Document',
        params: { field_label: 'Document', max_count: 2, file_or_files: 'files', current_count: 3, element_type: 'Attachments' }
      }]
      extension_violations = [{
        field_label: 'Document',
        params: { field_label: 'Document', extensions_list: 'JPG' }
      }]
      validator.send(:add_attachment_count_and_extension_errors, count_violations, extension_violations)
      details = validator.errors.details[:custom_field_attachments]
      expect(details.count).to eq(1)
      expect(details.first[:error]).to eq(:attachment_count_and_unsupported_types)
      expect(details.first[:field_label]).to eq('Document')
      expect(details.first[:extensions_list]).to eq('JPG')
      expect(details.first[:max_count]).to eq(2)
      expect(details.first[:file_or_files]).to eq('files')
    end

    it 'add_attachment_count_and_extension_errors adds only count error when extension has no violation for that field' do
      count_violations = [{ field_label: 'Doc', params: { field_label: 'Doc', max_count: 1, file_or_files: 'file', current_count: 2, element_type: 'Attachments' } }]
      validator.send(:add_attachment_count_and_extension_errors, count_violations, [])
      details = validator.errors.details[:custom_field_attachments]
      expect(details.count).to eq(1)
      expect(details.first[:error]).to eq(:attachment_count_exceeded)
    end
  end

  describe 'public API (uploaded files) path' do
    let(:public_validator) do
      v = DummyValidator.new({})
      v.is_private_api = false
      v
    end

    describe '#compute_uploaded_files_size' do
      it 'returns 0 for blank uploaded_files (line 70)' do
        expect(public_validator.send(:compute_uploaded_files_size, nil)).to eq(0)
        expect(public_validator.send(:compute_uploaded_files_size, [])).to eq(0)
      end

      it 'sums file sizes for uploaded files (line 71)' do
        file1 = double('UploadedFile1', size: 1024)
        file2 = double('UploadedFile2', size: 2048)
        expect(public_validator.send(:compute_uploaded_files_size, [file1, file2])).to eq(3072)
      end

      it 'handles files without size method gracefully (line 71)' do
        file_without_size = Object.new
        expect(public_validator.send(:compute_uploaded_files_size, [file_without_size])).to eq(0)
      end
    end

    describe '#compute_custom_attachments_size for public API' do
      it 'calls compute_uploaded_files_size for public API (line 66)' do
        file1 = double('UploadedFile', size: 500, original_filename: 'doc.pdf')
        public_validator.instance_variable_set(:@custom_field_attachments, {
          'cf_attach' => { value: [file1], is_uploaded_file: true }
        })
        expect(public_validator.send(:compute_custom_attachments_size, :attachments)).to eq(500)
      end
    end

    describe '#validate_field_attachment_extensions for public API' do
      it 'returns extension violations for uploaded file; add_attachment_count_and_extension_errors adds error' do
        uploaded_file = double('UploadedFile', original_filename: 'image.jpg')
        public_validator.instance_variable_set(:@custom_field_attachments, {
          'cf_attach' => { value: [uploaded_file], allowed_file_types: ['.pdf'], label: 'Document', is_uploaded_file: true }
        })
        violations = public_validator.send(:validate_field_attachment_extensions)
        expect(violations).not_to be_empty
        public_validator.send(:add_attachment_count_and_extension_errors, [], violations)
        details = public_validator.errors.details[:custom_field_attachments]
        expect(details.any? { |e| e[:error] == :invalid_extension }).to be true
      end
    end
  end
end
