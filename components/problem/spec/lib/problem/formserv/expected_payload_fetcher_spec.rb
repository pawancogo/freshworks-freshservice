# frozen_string_literal: true

require 'spec_helper'

# Classification: High Importance
# Type: Unit
# Scenario: ExpectedPayloadFetcher reads Itil::ProblemField from DB
# Impact: Provides the baseline for reconciliation comparison
RSpec.describe Problem::Formserv::ExpectedPayloadFetcher, type: :feature do
  let(:account) { double('Account', id: 1) }

  subject(:fetcher) { described_class.new }

  before do
    allow(Account).to receive(:current).and_return(account)
  end

  describe '#fetch' do
    let(:picklist_values) { [] }
    let(:nested_fields) { [] }
    let(:field_record) do
      double('ProblemField',
             id: 101,
             name: 'status_pr',
             label: 'Status',
             field_type: 'default_status',
             position: 1,
             required: true,
             deleted: false,
             column_name: 'string_pr_01',
             picklist_values: picklist_values,
             nested_fields: nested_fields)
    end

    let(:relation) { double('AR::Relation') }

    before do
      allow(Itil::ProblemField).to receive(:where).and_return(relation)
      allow(relation).to receive(:includes).and_return(relation)
      allow(relation).to receive(:order).and_return([field_record])
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Fetch global fields by workspace_id = 1
    # Impact: Reads actual DB state for global form reconciliation
    context 'with global form scope' do
      it 'queries ProblemField with global workspace_id' do
        expect(Itil::ProblemField).to receive(:where).with(
          account_id: 1,
          workspace_id: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
        )
        fetcher.fetch(form_scope: "global")
      end

      it 'returns field hashes with comparable attributes' do
        result = fetcher.fetch(form_scope: "global")

        expect(result.size).to eq(1)
        field = result.first
        expect(field[:id]).to eq('101')
        expect(field[:name]).to eq('status_pr')
        expect(field[:label]).to eq('Status')
        expect(field[:field_type]).to eq('default_status')
        expect(field[:position]).to eq(1)
        expect(field[:required]).to eq(true)
        expect(field[:deleted]).to eq(false)
        expect(field[:column_name]).to eq('string_pr_01')
      end
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Fetch workspace fields by specific workspace_id
    # Impact: Reads actual DB state for workspace form reconciliation
    context 'with workspace form scope' do
      it 'queries ProblemField with both global and workspace IDs' do
        expect(Itil::ProblemField).to receive(:where).with(
          account_id: 1,
          workspace_id: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, 5]
        )
        fetcher.fetch(form_scope: "workspace", workspace_id: 5)
      end
    end

    # Classification: Medium Importance
    # Type: Happy Path
    # Scenario: Fields with picklist values include choices
    # Impact: Choices comparison needs this data
    context 'when field has picklist values' do
      let(:picklist_values) do
        [
          double('PicklistValue', id: 201, value: 'Open', position: 1),
          double('PicklistValue', id: 202, value: 'Closed', position: 2)
        ]
      end

      it 'includes choices in the field hash' do
        result = fetcher.fetch(form_scope: "global")

        choices = result.first[:choices]
        expect(choices.size).to eq(2)
        expect(choices.first).to eq({ id: '201', value: 'Open', position: 1 })
        expect(choices.last).to eq({ id: '202', value: 'Closed', position: 2 })
      end
    end

    # Classification: Medium Importance
    # Type: Happy Path
    # Scenario: Fields with nested fields include sub-fields
    # Impact: Nested field comparison needs this data
    context 'when field has nested fields' do
      let(:nested_fields) do
        [
          double('NestedField', id: 301, name: 'sub_category', label: 'Sub Category', level: 2)
        ]
      end

      it 'includes nested fields in the field hash' do
        result = fetcher.fetch(form_scope: "global")

        nested = result.first[:fields]
        expect(nested.size).to eq(1)
        expect(nested.first).to eq({ id: '301', name: 'sub_category', label: 'Sub Category', level: 2 })
      end
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: 3-level category field has nested fields at level 2 and 3
    # Impact: Only level 2 is included to match Formserv's hierarchical structure
    context 'when field has multi-level nested fields (category)' do
      let(:nested_fields) do
        [
          double('NestedField', id: 301, name: 'sub_category', label: 'Sub Category', level: 2),
          double('NestedField', id: 302, name: 'item_category', label: 'Item Category', level: 3)
        ]
      end

      it 'only includes level 2 (immediate children)' do
        result = fetcher.fetch(form_scope: "global")

        nested = result.first[:fields]
        expect(nested.size).to eq(1)
        expect(nested.first[:id]).to eq('301')
        expect(nested.first[:name]).to eq('sub_category')
      end
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: No fields found for workspace
    # Impact: Returns empty array
    context 'when no fields exist' do
      before do
        allow(relation).to receive(:order).and_return([])
      end

      it 'returns empty array' do
        result = fetcher.fetch(form_scope: "workspace", workspace_id: 99)
        expect(result).to eq([])
      end
    end
  end
end
