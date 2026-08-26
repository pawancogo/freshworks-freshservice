# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::ProblemFormFieldChoice, type: :model do
  subject(:choice) { described_class.new }

  describe 'attr_accessors' do
    it 'has central_changes accessor' do
      choice.central_changes = { foo: 'bar' }
      expect(choice.central_changes).to eq({ foo: 'bar' })
    end

    it 'has central_v2_operation accessor' do
      choice.central_v2_operation = 'create'
      expect(choice.central_v2_operation).to eq('create')
    end
  end

  describe '#display_id' do
    it 'returns choice_options display_id as integer' do
      allow(choice).to receive(:choice_options).and_return({ 'display_id' => '42' })
      expect(choice.display_id).to eq(42)
    end

    it 'returns 0 when display_id is nil' do
      allow(choice).to receive(:choice_options).and_return({ 'display_id' => nil })
      expect(choice.display_id).to eq(0)
    end
  end

  describe '#api_name' do
    it 'returns choice_options api_name' do
      allow(choice).to receive(:internal_name).and_return('priority_low')
      expect(choice.api_name).to eq('priority_low')
    end

    it 'returns nil when api_name is not set' do
      allow(choice).to receive(:choice_options).and_return({})
      expect(choice.api_name).to be_nil
    end
  end

  describe '#created_at' do
    it 'returns choice_options created_at' do
      allow(choice).to receive(:choice_options).and_return({ 'created_at' => '2025-01-01' })
      expect(choice.created_at).to eq('2025-01-01')
    end
  end

  describe '#updated_at' do
    it 'returns choice_options updated_at' do
      allow(choice).to receive(:choice_options).and_return({ 'updated_at' => '2025-06-15' })
      expect(choice.updated_at).to eq('2025-06-15')
    end
  end

  describe '#picklist_values' do
    let(:child_choice) { double('Choice', value: 'Option A') }
    let(:child_field) { double('ChildField', choices: [child_choice]) }
    let(:parent_field) { double('ParentField', id: 10, fields: [child_field]) }
    let(:form) { double('GlobalProblemForm', fields: [parent_field]) }
    let(:account) { double('Account', global_problem_form: form) }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(choice).to receive(:field_id).and_return(10)
    end

    it 'returns choices from the first child field' do
      expect(choice.picklist_values).to eq([child_choice])
    end

    it 'returns empty array when child_fields is empty' do
      field_without_children = double('ParentField', id: 10, fields: [])
      form_without_children = double('GlobalProblemForm', fields: [field_without_children])
      account_without_children = double('Account', global_problem_form: form_without_children)
      allow(Account).to receive(:current).and_return(account_without_children)

      expect(choice.picklist_values).to eq([])
    end

    it 'returns empty array when child_fields is nil' do
      field_with_nil_children = double('ParentField', id: 10, fields: nil)
      form_with_nil = double('GlobalProblemForm', fields: [field_with_nil_children])
      account_with_nil = double('Account', global_problem_form: form_with_nil)
      allow(Account).to receive(:current).and_return(account_with_nil)

      expect(choice.picklist_values).to eq([])
    end
  end
end
