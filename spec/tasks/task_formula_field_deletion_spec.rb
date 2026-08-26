# frozen_string_literal: true

require Rails.root.join('spec/spec_helper.rb')

describe FormservFields::NullifyFormservFieldValue, type: :worker do
  setup :activate_authlogic

  describe '#nullify_task_formula_field' do
    let(:worker) { described_class.new }
    let(:account) { Account.current }
    let(:mod) { :ticket_task }
    let(:column_name) { 'gf_formula_str_01' }
    let(:additional_data_scope) { Itil::ItTaskAdditionalData.none }
    let(:task_batch) { double('task_batch') }

    before do
      itil_tasks_assoc = double('itil_tasks_assoc')
      by_module_scope = double('by_module_scope')
      allow(account).to receive(:itil_tasks).and_return(itil_tasks_assoc)
      allow(itil_tasks_assoc).to receive(:by_module).with('Helpdesk::Ticket').and_return(by_module_scope)
      allow(by_module_scope).to receive(:in_batches).and_yield(task_batch)
      allow(task_batch).to receive(:select).with(:id).and_return(task_batch)

      allow(Itil::ItTaskAdditionalData).to receive(:where).and_return(additional_data_scope)
      allow(additional_data_scope).to receive(:where).and_return(additional_data_scope)
      allow(additional_data_scope).to receive(:update_all_in_batches)
    end

    it 'iterates tasks in_batches scoped to taskable_type' do
      itil_tasks_assoc = double('itil_tasks_assoc')
      by_module_scope = double('by_module_scope')
      allow(account).to receive(:itil_tasks).and_return(itil_tasks_assoc)
      allow(itil_tasks_assoc).to receive(:by_module).with('Helpdesk::Ticket').and_return(by_module_scope)
      allow(by_module_scope).to receive(:in_batches).and_yield(task_batch)

      worker.send(:nullify_task_formula_field, account, mod, column_name)

      expect(itil_tasks_assoc).to have_received(:by_module).with('Helpdesk::Ticket')
      expect(by_module_scope).to have_received(:in_batches)
    end

    it 'filters additional_data by account and bounded task batch' do
      worker.send(:nullify_task_formula_field, account, mod, column_name)

      expect(Itil::ItTaskAdditionalData).to have_received(:where)
        .with(account_id: account.id, task_id: task_batch)
    end

    it 'calls JSON_REMOVE via update_all_in_batches with correct options' do
      worker.send(:nullify_task_formula_field, account, mod, column_name)

      expect(additional_data_scope).to have_received(:update_all_in_batches).with(
        "formulas = JSON_REMOVE(formulas, '$.#{column_name}')",
        nil,
        hash_including(
          exec_method_name: { push_to_central_v2: nil },
          exec_method_relation: :task,
          exec_method_class: Itil::ItTask,
          select: %w[id task_id]
        )
      )
    end

    it 'filters records where the formula key exists in JSON' do
      worker.send(:nullify_task_formula_field, account, mod, column_name)

      expect(additional_data_scope).to have_received(:where).with(
        "JSON_EXTRACT(formulas, '$.#{column_name}') IS NOT NULL"
      )
    end

    it 'maps problem_task mod to Itil::Problem taskable_type' do
      itil_tasks_assoc = double('itil_tasks_assoc')
      by_module_scope = double('by_module_scope')
      allow(account).to receive(:itil_tasks).and_return(itil_tasks_assoc)
      allow(itil_tasks_assoc).to receive(:by_module).with('Itil::Problem').and_return(by_module_scope)
      allow(by_module_scope).to receive(:in_batches).and_yield(task_batch)

      worker.send(:nullify_task_formula_field, account, :problem_task, column_name)

      expect(itil_tasks_assoc).to have_received(:by_module).with('Itil::Problem')
    end
  end

  describe '#delete_multi_table_data for formula fields' do
    let(:worker) { described_class.new }
    let(:account) { Account.current }
    let(:mod) { 'ticket_task' }
    let(:column_name) { 'gf_formula_str_01' }
    let(:klass) { Itil::ItTaskFieldData }
    let(:args) { { mod: mod, column_name: column_name, klass: 'Itil::ItTaskFieldData' } }

    it 'routes gf_formula columns to nullify_task_formula_field' do
      expect(worker).to receive(:nullify_task_formula_field).with(account, :ticket_task, column_name)
      expect(worker).to receive(:handle_task_custom_filters).with(:ticket_task, column_name)

      worker.send(:delete_multi_table_data, account, klass, args)
    end

    it 'does not fall through to standard column nullification for formula columns' do
      allow(worker).to receive(:nullify_task_formula_field)
      allow(worker).to receive(:handle_task_custom_filters)

      expect(worker).not_to receive(:scoper)
      expect(worker).not_to receive(:get_default_value)

      worker.send(:delete_multi_table_data, account, klass, args)
    end
  end

  describe '#delete_multi_table_data for task blob fields' do
    let(:worker) { described_class.new }
    let(:account) { Account.current }
    let(:klass) { Itil::ItTaskFieldData }
    let(:klass_text_field) { Itil::ItTaskTextFieldData }
    let(:mod) { 'ticket_task' }
    let(:column_name) { 'gf_blob_01' }
    let(:args) { { mod: mod, column_name: column_name, klass: klass.to_s, klass_text_field: klass_text_field.to_s } }
    let(:scope) { double('scope') }

    it 'routes task gf_blob columns to blob deletion path with JSON_REMOVE' do
      allow(worker).to receive(:scoper).with(account, klass_text_field, :ticket_task).and_return(scope)
      allow(scope).to receive(:update_all_in_batches)
      allow(worker).to receive(:handle_task_custom_filters)

      worker.send(:delete_multi_table_data, account, klass, args)

      field_table = klass_text_field.table_name
      expect(scope).to have_received(:update_all_in_batches).with(
        "#{field_table}.blob = JSON_REMOVE(#{field_table}.blob, '$.#{column_name}')",
        "JSON_EXTRACT(`blob`,'$.#{column_name}') IS NOT NULL",
        hash_including(exec_method_name: { push_to_central_v2: nil })
      )
    end
  end
end
