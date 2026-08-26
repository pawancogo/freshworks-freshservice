# frozen_string_literal: true

require 'rails_helper'

RSpec.describe DocumentGenerator::Services::FieldValueCleanupService, type: :unit do
  let(:account) { double('Account', id: 1) }

  before do
    allow(Account).to receive(:current).and_return(account)
  end

  describe '#call' do
    it 'returns failure for unknown cleanup_type' do
      service = described_class.new(cleanup_type: :unknown)
      result = service.call
      expect(result).to be_failure
    end

    it 'dispatches to cleanup_field_deletion' do
      service = described_class.new(cleanup_type: :field_deletion, column_names: [])
      result = service.call
      expect(result).to be_success
      expect(result.value).to eq(cleaned_count: 0)
    end

    it 'dispatches to cleanup_choice_deletion' do
      service = described_class.new(cleanup_type: :choice_deletion)
      result = service.call
      expect(result).to be_success
      expect(result.value).to eq(cleaned_count: 0)
    end

    it 'dispatches to cleanup_user_lookup_deletion' do
      service = described_class.new(cleanup_type: :user_lookup_deletion)
      result = service.call
      expect(result).to be_success
      expect(result.value).to eq(cleaned_count: 0)
    end
  end

  describe '#nullify_matching_values' do
    let(:service) { described_class.new }

    context 'without restricted_keys' do
      it 'nullifies all matching values' do
        blob_data = { 'cf_lookup_01' => '100', 'cf_lookup_02' => '200', 'cf_lookup_03' => '100' }
        result = service.send(:nullify_matching_values, blob_data, '100')

        expect(result).to be true
        expect(blob_data['cf_lookup_01']).to be_nil
        expect(blob_data['cf_lookup_02']).to eq('200')
        expect(blob_data['cf_lookup_03']).to be_nil
      end

      it 'returns false when no values match' do
        blob_data = { 'cf_lookup_01' => '200', 'cf_lookup_02' => '300' }
        result = service.send(:nullify_matching_values, blob_data, '100')

        expect(result).to be false
        expect(blob_data['cf_lookup_01']).to eq('200')
        expect(blob_data['cf_lookup_02']).to eq('300')
      end
    end

    context 'with restricted_keys' do
      it 'only nullifies matching values in restricted keys' do
        blob_data = { 'cf_lookup_01' => '100', 'cf_lookup_02' => '100', 'cf_lookup_03' => '100' }
        result = service.send(:nullify_matching_values, blob_data, '100', restricted_keys: %w[cf_lookup_01 cf_lookup_03])

        expect(result).to be true
        expect(blob_data['cf_lookup_01']).to be_nil
        expect(blob_data['cf_lookup_02']).to eq('100')
        expect(blob_data['cf_lookup_03']).to be_nil
      end

      it 'returns false when matching values exist but not in restricted keys' do
        blob_data = { 'cf_lookup_01' => '100', 'cf_lookup_02' => '100' }
        result = service.send(:nullify_matching_values, blob_data, '100', restricted_keys: ['cf_lookup_03'])

        expect(result).to be false
        expect(blob_data['cf_lookup_01']).to eq('100')
        expect(blob_data['cf_lookup_02']).to eq('100')
      end

      it 'skips all keys when restricted_keys is empty' do
        blob_data = { 'cf_lookup_01' => '100' }
        result = service.send(:nullify_matching_values, blob_data, '100', restricted_keys: [])

        expect(result).to be false
        expect(blob_data['cf_lookup_01']).to eq('100')
      end
    end
  end

  describe '#user_lookup_column_names' do
    let(:service) { described_class.new(cleanup_type: :user_lookup_deletion, user_id: 42) }

    it 'returns user lookup column names for a template' do
      user_field = double('Field', lookup_field?: true, field_options: { 'data_source' => '2' }, column_name: 'cf_lookup_01')
      location_field = double('Field', lookup_field?: true, field_options: { 'data_source' => '1' }, column_name: 'cf_lookup_02')
      text_field = double('Field', lookup_field?: false, field_options: {}, column_name: 'cf_str_01')
      form = double('DocumentTemplateForm', fields: [user_field, location_field, text_field])

      allow(DocumentTemplateForm).to receive(:find_by).with(template_id: 10).and_return(form)
      stub_const('LookupFields::Constants::USER_LOOKUP_DATASOURCES', [2, 3, 5])

      cache = {}
      result = service.send(:user_lookup_column_names, 10, cache)

      expect(result).to eq(['cf_lookup_01'])
    end

    it 'returns columns for agents and all_users data sources' do
      agent_field = double('Field', lookup_field?: true, field_options: { 'data_source' => '3' }, column_name: 'cf_lookup_01')
      all_users_field = double('Field', lookup_field?: true, field_options: { 'data_source' => '5' }, column_name: 'cf_lookup_02')
      form = double('DocumentTemplateForm', fields: [agent_field, all_users_field])

      allow(DocumentTemplateForm).to receive(:find_by).with(template_id: 10).and_return(form)
      stub_const('LookupFields::Constants::USER_LOOKUP_DATASOURCES', [2, 3, 5])

      cache = {}
      result = service.send(:user_lookup_column_names, 10, cache)

      expect(result).to eq(%w[cf_lookup_01 cf_lookup_02])
    end

    it 'excludes lookup fields with nil field_options' do
      field_with_nil_options = double('Field', lookup_field?: true, field_options: nil, column_name: 'cf_lookup_01')
      user_field = double('Field', lookup_field?: true, field_options: { 'data_source' => '2' }, column_name: 'cf_lookup_02')
      form = double('DocumentTemplateForm', fields: [field_with_nil_options, user_field])

      allow(DocumentTemplateForm).to receive(:find_by).with(template_id: 10).and_return(form)
      stub_const('LookupFields::Constants::USER_LOOKUP_DATASOURCES', [2, 3, 5])

      cache = {}
      result = service.send(:user_lookup_column_names, 10, cache)

      expect(result).to eq(['cf_lookup_02'])
    end

    it 'returns empty array when form is blank' do
      allow(DocumentTemplateForm).to receive(:find_by).with(template_id: 99).and_return(nil)

      cache = {}
      result = service.send(:user_lookup_column_names, 99, cache)

      expect(result).to eq([])
    end

    it 'caches results per template_id' do
      form = double('DocumentTemplateForm', fields: [])
      allow(DocumentTemplateForm).to receive(:find_by).with(template_id: 10).and_return(form)

      cache = {}
      service.send(:user_lookup_column_names, 10, cache)
      service.send(:user_lookup_column_names, 10, cache)

      expect(DocumentTemplateForm).to have_received(:find_by).with(template_id: 10).once
    end

    it 'caches empty array for templates without forms' do
      allow(DocumentTemplateForm).to receive(:find_by).with(template_id: 99).and_return(nil)

      cache = {}
      service.send(:user_lookup_column_names, 99, cache)
      service.send(:user_lookup_column_names, 99, cache)

      expect(DocumentTemplateForm).to have_received(:find_by).with(template_id: 99).once
      expect(cache[99]).to eq([])
    end
  end

  describe '#cleanup_blob_values' do
    let(:flexifield) { double('Flexifield') }
    let(:document) { double('RequestedDocument', flexifield_0: flexifield, template_id: 10) } # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
    let(:documents_scope) { double('Scope') }

    before do
      allow(documents_scope).to receive(:find_each).and_yield(document)
      allow(document).to receive(:sync_with_central)
      allow(flexifield).to receive(:save!)
    end

    context 'for choice_deletion (no user_id)' do
      let(:service) { described_class.new(cleanup_type: :choice_deletion, choice_id: 'abc-uuid') }

      it 'nullifies matching choice across all dropdown columns' do
        blob_data = { 'cf_dropdown_01' => 'abc-uuid', 'cf_dropdown_02' => 'xyz-uuid' }
        allow(flexifield).to receive(:cf_dropdown).and_return(blob_data)
        allow(flexifield).to receive(:cf_dropdown=)

        service.send(:cleanup_blob_values, blob_column: :cf_dropdown, target_id: 'abc-uuid', documents_scope: documents_scope)

        expect(blob_data['cf_dropdown_01']).to be_nil
        expect(blob_data['cf_dropdown_02']).to eq('xyz-uuid')
        expect(flexifield).to have_received(:cf_dropdown=).with(blob_data)
        expect(flexifield).to have_received(:save!)
        expect(document).to have_received(:sync_with_central)
      end
    end

    context 'for user_lookup_deletion (user_id present)' do
      let(:service) { described_class.new(cleanup_type: :user_lookup_deletion, user_id: 100) }

      before do
        stub_const('LookupFields::Constants::USER_LOOKUP_DATASOURCES', [2, 3, 5])
      end

      it 'only nullifies user lookup columns, not other lookup columns' do
        user_field = double('Field', lookup_field?: true, field_options: { 'data_source' => '2' }, column_name: 'cf_lookup_01')
        location_field = double('Field', lookup_field?: true, field_options: { 'data_source' => '1' }, column_name: 'cf_lookup_02')
        form = double('DocumentTemplateForm', fields: [user_field, location_field])
        allow(DocumentTemplateForm).to receive(:find_by).with(template_id: 10).and_return(form)

        blob_data = { 'cf_lookup_01' => '100', 'cf_lookup_02' => '100' }
        allow(flexifield).to receive(:cf_lookup).and_return(blob_data)
        allow(flexifield).to receive(:cf_lookup=)

        service.send(:cleanup_blob_values, blob_column: :cf_lookup, target_id: 100, documents_scope: documents_scope)

        expect(blob_data['cf_lookup_01']).to be_nil
        expect(blob_data['cf_lookup_02']).to eq('100')
      end

      it 'skips documents with no matching user lookup value' do
        user_field = double('Field', lookup_field?: true, field_options: { 'data_source' => '2' }, column_name: 'cf_lookup_01')
        form = double('DocumentTemplateForm', fields: [user_field])
        allow(DocumentTemplateForm).to receive(:find_by).with(template_id: 10).and_return(form)

        blob_data = { 'cf_lookup_01' => '999' }
        allow(flexifield).to receive(:cf_lookup).and_return(blob_data)

        result = service.send(:cleanup_blob_values, blob_column: :cf_lookup, target_id: 100, documents_scope: documents_scope)

        expect(result).to eq(0)
        expect(flexifield).not_to have_received(:save!)
      end

      it 'skips documents when template has no user lookup fields' do
        location_field = double('Field', lookup_field?: true, field_options: { 'data_source' => '1' }, column_name: 'cf_lookup_01')
        form = double('DocumentTemplateForm', fields: [location_field])
        allow(DocumentTemplateForm).to receive(:find_by).with(template_id: 10).and_return(form)

        blob_data = { 'cf_lookup_01' => '100' }
        allow(flexifield).to receive(:cf_lookup).and_return(blob_data)

        service.send(:cleanup_blob_values, blob_column: :cf_lookup, target_id: 100, documents_scope: documents_scope)

        expect(blob_data['cf_lookup_01']).to eq('100')
        expect(flexifield).not_to have_received(:save!)
      end
    end

    it 'skips documents with blank flexifield' do
      service = described_class.new(cleanup_type: :choice_deletion, choice_id: 'abc')
      allow(document).to receive(:flexifield_0).and_return(nil) # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber

      result = service.send(:cleanup_blob_values, blob_column: :cf_dropdown, target_id: 'abc', documents_scope: documents_scope)

      expect(result).to eq(0)
    end

    it 'skips documents with blank blob_data' do
      service = described_class.new(cleanup_type: :choice_deletion, choice_id: 'abc')
      allow(flexifield).to receive(:cf_dropdown).and_return(nil)

      result = service.send(:cleanup_blob_values, blob_column: :cf_dropdown, target_id: 'abc', documents_scope: documents_scope)

      expect(result).to eq(0)
    end
  end

  describe '#cleanup_user_lookup_deletion' do
    it 'returns 0 when user_id is blank' do
      service = described_class.new(cleanup_type: :user_lookup_deletion, user_id: nil)
      result = service.send(:cleanup_user_lookup_deletion)
      expect(result).to eq(0)
    end
  end

  describe '#cleanup_choice_deletion' do
    it 'returns 0 when choice_id is blank' do
      service = described_class.new(cleanup_type: :choice_deletion, choice_id: nil)
      result = service.send(:cleanup_choice_deletion)
      expect(result).to eq(0)
    end
  end

  describe '#cleanup_field_deletion' do
    it 'returns 0 when column_names is blank' do
      service = described_class.new(cleanup_type: :field_deletion, column_names: [])
      result = service.send(:cleanup_field_deletion)
      expect(result).to eq(0)
    end
  end

  describe '#extract_blob_column' do
    let(:service) { described_class.new }

    it 'extracts blob column from cf_str01 format' do
      expect(service.send(:extract_blob_column, 'cf_str01')).to eq('cf_str')
    end

    it 'extracts blob column from cf_str_01 format' do
      expect(service.send(:extract_blob_column, 'cf_str_01')).to eq('cf_str')
    end

    it 'extracts blob column from cf_dropdown02' do
      expect(service.send(:extract_blob_column, 'cf_dropdown02')).to eq('cf_dropdown')
    end

    it 'extracts blob column from cf_lookup_01' do
      expect(service.send(:extract_blob_column, 'cf_lookup_01')).to eq('cf_lookup')
    end

    it 'returns nil for invalid column name' do
      expect(service.send(:extract_blob_column, 'invalid')).to be_nil
    end
  end

  describe '#group_columns_by_blob' do
    it 'groups column names by their blob column' do
      service = described_class.new(column_names: %w[cf_str_01 cf_str_02 cf_dropdown_01 cf_lookup_01])
      result = service.send(:group_columns_by_blob)

      expect(result).to eq({
        'cf_str' => %w[cf_str_01 cf_str_02],
        'cf_dropdown' => ['cf_dropdown_01'],
        'cf_lookup' => ['cf_lookup_01']
      })
    end
  end

  describe '#get_documents_scope_for_template_forms' do
    let(:template_form) { double('DocumentTemplateForm', template_id: 42) }
    let(:scope_double) { double('Scope') }

    before do
      allow(DocumentTemplateForm).to receive(:find).with(7).and_return(template_form)
      allow(Catalog::RequestedDocument).to receive(:where).with(template_id: 42).and_return(scope_double)
      allow(scope_double).to receive(:includes).with(:flexifield_0).and_return(scope_double) # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
      allow(scope_double).to receive(:where).and_return(scope_double)
    end

    it 'returns scoped documents without created_before filter' do
      service = described_class.new(template_form_id: 7)
      result = service.send(:get_documents_scope_for_template_forms)

      expect(result).to eq(scope_double)
      expect(scope_double).not_to have_received(:where).with('created_at < ?', anything)
    end

    it 'applies created_before filter when present' do
      cutoff = Time.zone.parse('2025-01-01')
      service = described_class.new(template_form_id: 7, created_before: cutoff)
      result = service.send(:get_documents_scope_for_template_forms)

      expect(result).to eq(scope_double)
      expect(scope_double).to have_received(:where).with('created_at < ?', cutoff)
    end
  end
end
