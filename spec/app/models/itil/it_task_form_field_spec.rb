# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe Itil::ItTaskFormField, type: :model do
  describe '#bo_id' do
    let(:field) { described_class.new }

    context 'when bo_lookup? is false' do
      it 'returns nil' do
        allow(field).to receive(:bo_lookup?).and_return(false)
        expect(field.bo_id).to be_nil
      end
    end

    context 'when bo_lookup? is true' do
      it 'returns the bo_id from field_options' do
        allow(field).to receive(:bo_lookup?).and_return(true)
        allow(field).to receive(:field_options).and_return({ bo_id: 123 })
        expect(field.bo_id).to eq(123)
      end

      it 'returns nil if bo_id is not present in field_options' do
        allow(field).to receive(:bo_lookup?).and_return(true)
        allow(field).to receive(:field_options).and_return({})
        expect(field.bo_id).to be_nil
      end
    end
  end

  describe 'attachment field constants' do
    it 'defines ATTACHMENT_FIELD_LIMIT' do
      expect(described_class::ATTACHMENT_FIELD_LIMIT).to eq(10)
    end

    it 'defines ATTACHMENT_COL_PREFIX with gf_attachment_ prefix' do
      expect(described_class::ATTACHMENT_COL_PREFIX).to eq('gf_attachment_')
    end
  end

  describe '#attachment_field?' do
    let(:field) { described_class.new }

    context 'when field type is custom_attachment' do
      it 'returns true' do
        allow(field).to receive(:type).and_return(described_class::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment])
        expect(field.attachment_field?).to be(true)
      end
    end

    context 'when field type is not custom_attachment' do
      it 'returns false' do
        allow(field).to receive(:type).and_return(described_class::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text])
        expect(field.attachment_field?).to be(false)
      end
    end
  end

  describe '#attachment_fields_slots' do
    let(:field) { described_class.new }

    it 'generates correct slot names with gf_attachment_ prefix and limit' do
      expected_slots = (1..10).map { |n| "gf_attachment_#{'%02d' % n}" }
      expect(field.attachment_fields_slots).to eq(expected_slots)
    end
  end

  describe '#compute_attachment_column' do
    let(:field) { described_class.new }
    let(:parent_form) { double('parent_form') }

    before do
      field.instance_variable_set(:@parent_form, parent_form)
    end

    context 'when no attachment fields exist' do
      it 'returns the first available slot (gf_attachment_01)' do
        allow(parent_form).to receive(:attachment_fields).and_return([])
        expect(field.compute_attachment_column).to eq('gf_attachment_01')
      end
    end

    context 'when some attachment fields exist' do
      it 'returns the next available slot' do
        existing_field = double('field', column_name: 'gf_attachment_01')
        allow(parent_form).to receive(:attachment_fields).and_return([existing_field])
        expect(field.compute_attachment_column).to eq('gf_attachment_02')
      end
    end

    context 'when all slots are used' do
      it 'returns nil' do
        existing_fields = (1..10).map { |n| double('field', column_name: "gf_attachment_#{'%02d' % n}") }
        allow(parent_form).to receive(:attachment_fields).and_return(existing_fields)
        expect(field.compute_attachment_column).to be_nil
      end
    end
  end

  describe '#attachment_field_limit' do
    let(:field) { described_class.new }
    let(:parent_form) { double('parent_form') }

    before do
      field.instance_variable_set(:@parent_form, parent_form)
      allow(field).to receive(:label).and_return('Test Attachment')
    end

    context 'when attachment count is below limit' do
      it 'does not add errors' do
        existing_fields = (1..5).map do |n|
          double('field', name: "attachment_#{n}", attachment_field?: true, deleted: false)
        end
        allow(parent_form).to receive(:flat_fields).and_return(existing_fields)
        field.attachment_field_limit
        expect(field.errors[:Test_Attachment]).to be_empty
      end
    end

    context 'when attachment count reaches limit' do
      it 'adds error message' do
        existing_fields = (1..10).map do |n|
          double('field', name: "attachment_#{n}", attachment_field?: true, deleted: false)
        end
        allow(parent_form).to receive(:flat_fields).and_return(existing_fields)
        field.attachment_field_limit
        expect(field.errors[:"Test Attachment"]).to include('Max custom fields reached')
      end
    end
  end

  describe '#deserialize_file_types' do
    let(:field) { described_class.new }

    before do
      allow(field).to receive(:attachment_field?).and_return(true)
    end

    context 'when allowed_file_types is a JSON string' do
      before do
        allow(field).to receive(:field_options).and_return({ 'allowed_file_types' => '[" PDF ", "doc", ".XLS ", "JPG", "jpg"]' })
      end

      it 'deserializes and processes (strip, downcase, uniq)' do
        result = field.deserialize_file_types
        expect(result).to match_array(['pdf', 'doc', '.xls', 'jpg'])
      end
    end

    context 'when allowed_file_types is already an array' do
      before do
        allow(field).to receive(:field_options).and_return({ 'allowed_file_types' => [' PDF ', 'doc', '.XLS ', 'JPG', 'jpg'] })
      end

      it 'processes array (strip, downcase, uniq)' do
        result = field.deserialize_file_types
        expect(result).to match_array(['pdf', 'doc', '.xls', 'jpg'])
      end
    end

    context 'when allowed_file_types is nil' do
      before do
        allow(field).to receive(:field_options).and_return({ 'allowed_file_types' => nil })
      end

      it 'returns empty array' do
        result = field.deserialize_file_types
        expect(result).to eq([])
      end
    end

    context 'when allowed_file_types is missing' do
      before do
        allow(field).to receive(:field_options).and_return({})
      end

      it 'returns empty array' do
        result = field.deserialize_file_types
        expect(result).to eq([])
      end
    end
  end

  describe '#populate_meta_data' do
    let(:field) { described_class.new }

    context 'when field is an attachment field with dedicated columns (TPCR)' do
      before do
        allow(field).to receive(:formula_field?).and_return(false)
        allow(field).to receive(:attachment_field?).and_return(true)
        allow(field).to receive(:dedicated_attachment_columns?).and_return(true)
        allow(field).to receive(:compute_attachment_column).and_return('gf_attachment_01')
        field.instance_variable_set(:@label, 'My Attachment')
        field.instance_variable_set(:@name, nil)
      end

      it 'sets name from label and column_name from compute_attachment_column' do
        field.populate_meta_data
        expect(field.name).to eq('cf_my_attachment')
        expect(field.column_name).to eq('gf_attachment_01')
      end

      it 'preserves existing name when already set' do
        field.instance_variable_set(:@name, 'cf_existing')
        field.populate_meta_data
        expect(field.name).to eq('cf_existing')
      end
    end

    context 'when field is an attachment field without dedicated columns (Journey)' do
      it 'falls through to super (does not call compute_attachment_column)' do
        allow(field).to receive(:formula_field?).and_return(false)
        allow(field).to receive(:attachment_field?).and_return(true)
        allow(field).to receive(:dedicated_attachment_columns?).and_return(false)
        expect(field).not_to receive(:compute_attachment_column)
        expect { field.populate_meta_data }.to raise_error(NoMethodError)
      end
    end
  end
end
