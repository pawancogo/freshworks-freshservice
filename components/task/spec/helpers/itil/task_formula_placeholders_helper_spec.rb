# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Itil::TaskFormulaPlaceholdersHelper, type: :helper do
  let(:helper_object) do
    obj = Object.new.extend(described_class)
    allow(obj).to receive(:params).and_return({ module_name: 'ticket' })
    obj
  end

  let(:task_form) do
    double('Itil::ItTaskForm', active_fields: [])
  end

  before do
    allow(Account.current).to receive(:ticket_task_form).and_return(task_form)
  end

  describe '#formula_placeholders_for_task' do
    context 'when task form has no custom fields' do
      it 'returns only default placeholders' do
        result = helper_object.formula_placeholders_for_task
        expect(result).to be_a(Hash)
        expect(result).to have_key(:task_fields)
        expect(result[:task_fields].length).to eq(Itil::ItTaskFormField::DEFAULT_FORMULA_OPERANDS.length)
      end

      it 'includes all default operands as placeholders' do
        result = helper_object.formula_placeholders_for_task
        placeholder_ids = result[:task_fields].map { |p| p[3] }
        Itil::ItTaskFormField::DEFAULT_FORMULA_OPERANDS.each do |operand|
          expect(placeholder_ids).to include(operand)
        end
      end

      it 'formats default placeholders with correct structure' do
        result = helper_object.formula_placeholders_for_task
        title_placeholder = result[:task_fields].detect { |p| p[3] == 'title' }
        expect(title_placeholder[0]).to eq('{{title}}')
        expect(title_placeholder[1]).to be_a(String)
        expect(title_placeholder[2]).to eq('')
        expect(title_placeholder[4][:field_type]).to eq('text')
      end

      it 'maps date fields to date_time type' do
        result = helper_object.formula_placeholders_for_task
        due_date_placeholder = result[:task_fields].detect { |p| p[3] == 'due_date' }
        expect(due_date_placeholder[4][:field_type]).to eq('date_time')
      end

      it 'maps dropdown fields to dropdown type' do
        result = helper_object.formula_placeholders_for_task
        status_placeholder = result[:task_fields].detect { |p| p[3] == 'status' }
        expect(status_placeholder[4][:field_type]).to eq('dropdown')
      end
    end

    context 'when task form has custom fields' do
      let(:text_field) do
        double('TextField',
               name: 'cf_custom_text', label: 'Custom Text', custom: true, deleted: false,
               field_type: :custom_text,
               formula_field?: false, rich_text_field?: false, attachment_field?: false)
      end

      let(:formula_field) do
        double('FormulaField',
               name: 'cf_formula', label: 'Formula', custom: true, deleted: false,
               field_type: :custom_text,
               formula_field?: true, rich_text_field?: false, attachment_field?: false)
      end

      let(:rte_field) do
        double('RTEField',
               name: 'cf_rte', label: 'Rich Text', custom: true, deleted: false,
               field_type: :custom_rich_text,
               formula_field?: false, rich_text_field?: true, attachment_field?: false)
      end

      let(:attachment_field) do
        double('AttachmentField',
               name: 'cf_attach', label: 'Attachment', custom: true, deleted: false,
               field_type: :custom_attachment,
               formula_field?: false, rich_text_field?: false, attachment_field?: true)
      end

      let(:default_field) do
        double('DefaultField',
               name: 'title', label: 'Title', custom: false, deleted: false,
               field_type: :custom_text,
               formula_field?: false, rich_text_field?: false, attachment_field?: false)
      end

      before do
        allow(text_field).to receive(:respond_to?).and_return(false)
        allow(text_field).to receive(:respond_to?).with(:field_type).and_return(true)
        allow(text_field).to receive(:respond_to?).with(:dependent?).and_return(false)
      end

      it 'includes eligible custom fields in placeholders' do
        allow(task_form).to receive(:active_fields).and_return([text_field])
        result = helper_object.formula_placeholders_for_task
        labels = result[:task_fields].map { |p| p[1] }
        expect(labels).to include('Custom Text')
      end

      it 'excludes formula fields from placeholders' do
        allow(task_form).to receive(:active_fields).and_return([formula_field])
        result = helper_object.formula_placeholders_for_task
        labels = result[:task_fields].map { |p| p[1] }
        expect(labels).not_to include('Formula')
      end

      it 'excludes rich text fields from placeholders' do
        allow(task_form).to receive(:active_fields).and_return([rte_field])
        result = helper_object.formula_placeholders_for_task
        labels = result[:task_fields].map { |p| p[1] }
        expect(labels).not_to include('Rich Text')
      end

      it 'excludes attachment fields from placeholders' do
        allow(task_form).to receive(:active_fields).and_return([attachment_field])
        result = helper_object.formula_placeholders_for_task
        labels = result[:task_fields].map { |p| p[1] }
        expect(labels).not_to include('Attachment')
      end

      it 'excludes non-custom (default) fields from custom placeholders' do
        allow(task_form).to receive(:active_fields).and_return([default_field])
        result = helper_object.formula_placeholders_for_task
        custom_placeholders = result[:task_fields].select { |p| p[3].to_s.start_with?('custom_field_') }
        expect(custom_placeholders).to be_empty
      end

      it 'formats custom field placeholders correctly' do
        allow(task_form).to receive(:active_fields).and_return([text_field])
        result = helper_object.formula_placeholders_for_task
        custom = result[:task_fields].detect { |p| p[3] == 'custom_field_cf_custom_text' }
        expect(custom).not_to be_nil
        expect(custom[0]).to eq('{{cf_custom_text}}')
        expect(custom[1]).to eq('Custom Text')
        expect(custom[4][:field_type]).to eq('text')
      end
    end

    context 'when task form is nil' do
      before do
        allow(Account.current).to receive(:ticket_task_form).and_return(nil)
      end

      it 'returns only default placeholders' do
        result = helper_object.formula_placeholders_for_task
        expect(result[:task_fields].length).to eq(Itil::ItTaskFormField::DEFAULT_FORMULA_OPERANDS.length)
      end
    end

    context 'with different module names' do
      it 'fetches the correct task form for problem module' do
        allow(helper_object).to receive(:params).and_return({ module_name: 'problem' })
        expect(Account.current).to receive(:problem_task_form).and_return(task_form)
        helper_object.formula_placeholders_for_task
      end
    end
  end
end
