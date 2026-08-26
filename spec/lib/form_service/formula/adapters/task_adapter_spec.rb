# frozen_string_literal: true

require 'spec_helper'

RSpec.describe FormService::Formula::Adapters::TaskAdapter, type: :unit do
  let(:formula_field) do
    double('formula_field', name: 'cf_formula_text', formula_field?: true, column_name: 'gf_formula_str_01')
  end
  let(:text_field) do
    double('text_field', name: 'cf_text_field', formula_field?: false, column_name: 'gf_str01')
  end
  let(:task_form) do
    double('task_form', custom_fields: [formula_field, text_field])
  end

  let(:task_params) { { title: 'Test Task', status: 1, due_date: '2026-03-10' } }

  subject(:adapter) { described_class.new(task_form, task_params: task_params) }

  describe '#formula_fields' do
    it 'returns only formula fields from the task form' do
      expect(adapter.formula_fields).to eq([formula_field])
    end

    it 'memoizes the result' do
      first_call = adapter.formula_fields
      expect(adapter.formula_fields).to equal(first_call)
    end
  end

  describe '#formula_fields?' do
    context 'when task form has formula fields' do
      it 'returns true' do
        expect(adapter.formula_fields?).to be true
      end
    end

    context 'when task form has no formula fields' do
      let(:task_form) { double('task_form', custom_fields: [text_field]) }

      it 'returns false' do
        expect(adapter.formula_fields?).to be false
      end
    end
  end

  describe '#features_enabled?' do
    before do
      allow(Account).to receive(:current).and_return(double('account'))
    end

    it 'returns true when both feature flags are enabled' do
      allow(Account.current).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
      allow(Account.current).to receive(:itsm_task_new_field_types?).and_return(true)
      expect(adapter.features_enabled?).to be true
    end

    it 'returns false when formula_attachment_fields is disabled' do
      allow(Account.current).to receive(:features_included?).with(:formula_attachment_fields).and_return(false)
      allow(Account.current).to receive(:itsm_task_new_field_types?).and_return(true)
      expect(adapter.features_enabled?).to be false
    end

    it 'returns false when itsm_task_new_field_types is disabled' do
      allow(Account.current).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
      allow(Account.current).to receive(:itsm_task_new_field_types?).and_return(false)
      expect(adapter.features_enabled?).to be false
    end
  end

  describe '#default_operands' do
    it 'extracts default operand values from task params' do
      operands = adapter.default_operands
      expect(operands['title']).to eq('Test Task')
      expect(operands['status']).to eq(1)
      expect(operands['due_date']).to eq('2026-03-10')
    end

    it 'omits operands not present in task params' do
      operands = adapter.default_operands
      expect(operands).not_to have_key('owner_id')
      expect(operands).not_to have_key('group_id')
    end

    context 'when no task params are provided' do
      subject(:adapter) { described_class.new(task_form) }

      it 'returns an empty hash' do
        expect(adapter.default_operands).to eq({})
      end
    end
  end

  describe '#find_field_by_name' do
    it 'finds a field by its name' do
      expect(adapter.find_field_by_name('cf_text_field')).to eq(text_field)
    end

    it 'finds a formula field by its name' do
      expect(adapter.find_field_by_name('cf_formula_text')).to eq(formula_field)
    end

    it 'returns nil for unknown field names' do
      expect(adapter.find_field_by_name('cf_unknown')).to be_nil
    end
  end

  describe '#account_id' do
    it 'returns empty string (task field names have no account_id suffix)' do
      expect(adapter.account_id).to eq('')
    end
  end

  describe '#source' do
    it 'returns the task form' do
      expect(adapter.source).to eq(task_form)
    end
  end
end
