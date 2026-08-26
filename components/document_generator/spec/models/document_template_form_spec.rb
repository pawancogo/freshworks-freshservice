# frozen_string_literal: true

require 'spec_helper'
require_relative '../spec_helper'
require_relative '../document_generator_helper'

RSpec.describe DocumentTemplateForm, type: :model do
  include ::DocumentGeneratorHelper

  before_all do
    @account = Account.current
    @workspace = Workspace.current || Workspace.primary_workspace
  end

  describe 'constants' do
    it 'defines TYPE_TO_NAME mapping' do
      expect(described_class::TYPE_TO_NAME).to be_a(Hash)
      expect(described_class::TYPE_TO_NAME[1]).to eq(:text)
      expect(described_class::TYPE_TO_NAME[20]).to eq(:lookup)
    end

    it 'defines NAME_TO_TYPE mapping' do
      expect(described_class::NAME_TO_TYPE).to be_a(HashWithIndifferentAccess)
      expect(described_class::NAME_TO_TYPE[:text]).to eq(1)
      expect(described_class::NAME_TO_TYPE['lookup']).to eq(20)
    end

    it 'defines LOOKUP_FIELD_TYPE constant' do
      expect(described_class::LOOKUP_FIELD_TYPE).to eq(:lookup)
    end

    it 'defines DROPDOWN_FIELD_TYPE constant' do
      expect(described_class::DROPDOWN_FIELD_TYPE).to eq(:dropdown)
    end

    it 'defines FIELD_TYPE_MAPPING' do
      expect(described_class::FIELD_TYPE_MAPPING).to be_a(Hash)
      expect(described_class::FIELD_TYPE_MAPPING['date']).to eq('date_time')
      expect(described_class::FIELD_TYPE_MAPPING['integer']).to eq('number')
      expect(described_class::FIELD_TYPE_MAPPING['rich_text']).to eq('paragraph')
      expect(described_class::FIELD_TYPE_MAPPING['lookup_bigint']).to eq('lookup')
    end
  end

  describe '#lookup_fields' do
    before(:each) do
      allow_any_instance_of(DocumentTemplate).to receive(:collect_attachment_changes).and_return({})
    end

    let(:template) do
      @account.document_templates.create!(
        name: "Form Test Template #{rand(1000)}",
        workspace_id: @workspace.display_id,
        state: :active
      )
    end

    let(:form) do
      f = template.build_form(name: 'Test Form', account_id: @account.id)
      f.save!
      f
    end

    after(:each) do
      template.destroy if template.persisted?
    end

    it 'returns empty array when form has no fields' do
      expect(form.lookup_fields).to eq([])
    end

    it 'returns empty array when form has no lookup fields' do
      text_field = {
        name: 'cf_text_field',
        label: 'Text Field',
        type: 1,  # text type
        required: false,
        column_type_blob: true,
        default: false
      }
      form.fields = [text_field]
      form.save!
      form.reload

      expect(form.lookup_fields).to eq([])
    end

    it 'returns only lookup fields when form has mixed field types' do
      text_field = {
        name: 'cf_text_field',
        label: 'Text Field',
        type: 1,  # text type
        required: false,
        column_type_blob: true,
        default: false
      }
      lookup_field = {
        name: 'cf_lookup_field',
        label: 'Lookup Field',
        type: 20,  # lookup type (big_number)
        required: false,
        column_type_blob: true,
        default: false,
        field_options: {
          data_source: '1',
          conditions: '[]'
        }
      }
      form.fields = [text_field, lookup_field]
      form.save!
      form.reload

      result = form.lookup_fields
      expect(result.length).to eq(1)
      expect(result.first.name).to eq('cf_lookup_field')
    end

    it 'returns multiple lookup fields when form has multiple' do
      first_lookup_field = {
        name: 'cf_lookup_1',
        label: 'Lookup Field 1',
        type: 20,
        required: false,
        column_type_blob: true,
        default: false,
        field_options: { data_source: '1', conditions: '[]' }
      }
      second_lookup_field = {
        name: 'cf_lookup_2',
        label: 'Lookup Field 2',
        type: 20,
        required: false,
        column_type_blob: true,
        default: false,
        field_options: { data_source: '2', conditions: '[]' }
      }
      form.fields = [first_lookup_field, second_lookup_field]
      form.save!
      form.reload

      result = form.lookup_fields
      expect(result.length).to eq(2)
      expect(result.map(&:name)).to contain_exactly('cf_lookup_1', 'cf_lookup_2')
    end
  end
end

RSpec.describe DocumentTemplateForm::Field, type: :model do
  before_all do
    @account = Account.current
    @workspace = Workspace.current || Workspace.primary
  end

  describe '#lookup_field?' do
    before(:each) do
      allow_any_instance_of(DocumentTemplate).to receive(:collect_attachment_changes).and_return({})
    end

    let(:template) do
      @account.document_templates.create!(
        name: "Field Test Template #{rand(1000)}",
        workspace_id: @workspace.display_id,
        state: :active
      )
    end

    let(:form) do
      f = template.build_form(name: 'Test Form', account_id: @account.id)
      f.save!
      f
    end

    after(:each) do
      template.destroy if template.persisted?
    end

    it 'returns false for text field (type 1)' do
      form.fields = [{
        name: 'cf_text',
        label: 'Text',
        type: 1,
        required: false,
        column_type_blob: true,
        default: false
      }]
      form.save!
      form.reload

      field = form.fields.first
      expect(field.lookup_field?).to be false
    end

    it 'returns false for dropdown field (type 2)' do
      form.fields = [{
        name: 'cf_dropdown',
        label: 'Dropdown',
        type: 2,
        required: false,
        column_type_blob: true,
        default: false
      }]
      form.save!
      form.reload

      field = form.fields.first
      expect(field.lookup_field?).to be false
    end

    it 'returns false for big_number field without data_source' do
      form.fields = [{
        name: 'cf_number',
        label: 'Number',
        type: 20,  # big_number type
        required: false,
        column_type_blob: true,
        default: false,
        field_options: {}
      }]
      form.save!
      form.reload

      field = form.fields.first
      expect(field.lookup_field?).to be false
    end

    it 'returns false for big_number field with blank data_source' do
      form.fields = [{
        name: 'cf_number',
        label: 'Number',
        type: 20,
        required: false,
        column_type_blob: true,
        default: false,
        field_options: { data_source: '' }
      }]
      form.save!
      form.reload

      field = form.fields.first
      expect(field.lookup_field?).to be false
    end

    it 'returns true for big_number field with data_source present' do
      form.fields = [{
        name: 'cf_lookup',
        label: 'Lookup',
        type: 20,
        required: false,
        column_type_blob: true,
        default: false,
        field_options: { data_source: '1', conditions: '[]' }
      }]
      form.save!
      form.reload

      field = form.fields.first
      expect(field.lookup_field?).to be true
    end
  end
end
