# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Itil::ChangeField do
  describe '#translated_label' do

    context 'default fields' do
      context 'when change_fields_rename? flag is disabled and unescape_html flag is false' do
        before do
          RequestStore.clear!
          @account.reload.clear_change_fields_rename!
        end
        let(:requester_field) { Itil::ChangeField.new(name: 'requester', label: 'Requester', description: 'Change requester', field_type: :default_requester) }
        let(:subject_field) { Itil::ChangeField.new(name: 'subject', label: 'Subject', description: 'Change subject', field_type: :default_subject) }
        let(:group_field) { Itil::ChangeField.new(name: 'group', label: 'Group', description: 'Change Group', field_type: :default_group) }
        let(:agent_field) { Itil::ChangeField.new(name: 'agent', label: 'Assigned To', description: 'Assigned To', field_type: :default_agent) }
        let(:description_field) { Itil::ChangeField.new(name: 'description', label: 'Description', description: 'Change description', field_type: :default_description) }
        let(:department_field) { Itil::ChangeField.new(name: 'department', label: 'Department', description: 'Select the department, the change belongs to.', field_type: :default_department) }
        let(:category_field) { Itil::ChangeField.new(name: 'category', label: 'Category', description: 'Change category', field_type: :default_category) }
        let(:status_field) { Itil::ChangeField.new(name: 'status', label: 'Status', description: 'Change status', field_type: :default_status) }
        let(:risk_field) { Itil::ChangeField.new(name: 'risk', label: 'Risk', description: 'Change Risk', field_type: :default_risk) }
        let(:change_type) { Itil::ChangeField.new(name: 'change_type', label: 'Type', description: 'Change Type', field_type: :default_change_type) }
        let(:priority_field) { Itil::ChangeField.new(name: 'priority', label: 'Priority', description: 'Change priority', field_type: :default_priority) }
        let(:impact_field) { Itil::ChangeField.new(name: 'impact', label: 'Impact', description: 'Change impact', field_type: :default_impact) }
        let(:change_window) { Itil::ChangeField.new(name: 'change_window', label: 'Maintenance Window', description: 'Default Maintenance window', field_type: :default_change_window) }
        let(:planned_start_date) { Itil::ChangeField.new(name: 'planned_start_date', label: 'Planned Start Date', description: 'Planned Start Date', field_type: :default_planned_start_date) }
        let(:planned_end_date) { Itil::ChangeField.new(name: 'planned_end_date', label: 'Planned End Date', description: 'Planned End Date', field_type: :default_planned_end_date) }

        it 'requester_field returns default label' do
          expect(requester_field.translated_label).to eq(I18n.t("change_fields.fields.#{requester_field.name}"))
        end

        it 'subject_field returns default label' do
          expect(subject_field.translated_label).to eq(I18n.t("change_fields.fields.#{subject_field.name}"))
        end

        it 'group_field returns default label' do
          expect(group_field.translated_label).to eq(I18n.t("change_fields.fields.#{group_field.name}"))
        end

        it 'agent_field returns default label' do
          expect(agent_field.translated_label).to eq(I18n.t("change_fields.fields.#{agent_field.name}"))
        end

        it 'description_field returns default label' do
          expect(description_field.translated_label).to eq(I18n.t("change_fields.fields.#{description_field.name}"))
        end

        it 'department_field returns default label' do
          expect(department_field.translated_label).to eq(I18n.t("change_fields.fields.#{department_field.name}"))
        end

        it 'category_field returns default label' do
          expect(category_field.translated_label).to eq(I18n.t("change_fields.fields.#{category_field.name}"))
        end

        it 'status_field returns default label' do
          expect(status_field.translated_label).to eq(I18n.t("change_fields.fields.#{status_field.name}"))
        end

        it 'risk_field returns default label' do
          expect(risk_field.translated_label).to eq(I18n.t("change_fields.fields.#{risk_field.name}"))
        end

        it 'change_type returns default label' do
          expect(change_type.translated_label).to eq(I18n.t("change_fields.fields.#{change_type.name}"))
        end

        it 'priority_field returns default label' do
          expect(priority_field.translated_label).to eq(I18n.t("change_fields.fields.#{priority_field.name}"))
        end

        it 'impact_field returns default label' do
          expect(impact_field.translated_label).to eq(I18n.t("change_fields.fields.#{impact_field.name}"))
        end

        it 'change_window returns default label' do
          expect(change_window.translated_label).to eq(I18n.t("change_fields.fields.#{change_window.name}"))
        end

        it 'planned_start_date returns default label' do
          expect(planned_start_date.translated_label).to eq(I18n.t("change_fields.fields.#{planned_start_date.name}"))
        end

        it 'planned_end_date returns default label' do
          expect(planned_end_date.translated_label).to eq(I18n.t("change_fields.fields.#{planned_end_date.name}"))
        end
      end

      context 'when change_fields_rename? flag is disabled  and unescape_html flag is true' do
        before do
          RequestStore.clear!
          @account.reload.clear_change_fields_rename!
        end
        let(:requester_field) { Itil::ChangeField.new(name: 'requester', label: 'Requester', description: 'Change requester', field_type: :default_requester) }
        let(:subject_field) { Itil::ChangeField.new(name: 'subject', label: 'Subject', description: 'Change subject', field_type: :default_subject) }
        let(:group_field) { Itil::ChangeField.new(name: 'group', label: 'Group', description: 'Change Group', field_type: :default_group) }
        let(:agent_field) { Itil::ChangeField.new(name: 'agent', label: 'Assigned To', description: 'Assigned To', field_type: :default_agent) }
        let(:description_field) { Itil::ChangeField.new(name: 'description', label: 'Description', description: 'Change description', field_type: :default_description) }
        let(:department_field) { Itil::ChangeField.new(name: 'department', label: 'Department', description: 'Select the department, the change belongs to.', field_type: :default_department) }
        let(:category_field) { Itil::ChangeField.new(name: 'category', label: 'Category', description: 'Change category', field_type: :default_category) }
        let(:status_field) { Itil::ChangeField.new(name: 'status', label: 'Status', description: 'Change status', field_type: :default_status) }
        let(:risk_field) { Itil::ChangeField.new(name: 'risk', label: 'Risk', description: 'Change Risk', field_type: :default_risk) }
        let(:change_type) { Itil::ChangeField.new(name: 'change_type', label: 'Type', description: 'Change Type', field_type: :default_change_type) }
        let(:priority_field) { Itil::ChangeField.new(name: 'priority', label: 'Priority', description: 'Change priority', field_type: :default_priority) }
        let(:impact_field) { Itil::ChangeField.new(name: 'impact', label: 'Impact', description: 'Change impact', field_type: :default_impact) }
        let(:change_window) { Itil::ChangeField.new(name: 'change_window', label: 'Maintenance Window', description: 'Default Maintenance window', field_type: :default_change_window) }
        let(:planned_start_date) { Itil::ChangeField.new(name: 'planned_start_date', label: 'Planned Start Date', description: 'Planned Start Date', field_type: :default_planned_start_date) }
        let(:planned_end_date) { Itil::ChangeField.new(name: 'planned_end_date', label: 'Planned End Date', description: 'Planned End Date', field_type: :default_planned_end_date) }

        it 'requester_field returns default label' do
          expect(requester_field.translated_label(true)).to eq(I18n.t("change_fields.fields.#{requester_field.name}"))
        end

        it 'subject_field returns default label' do
          expect(subject_field.translated_label(true)).to eq(I18n.t("change_fields.fields.#{subject_field.name}"))
        end

        it 'group_field returns default label' do
          expect(group_field.translated_label(true)).to eq(I18n.t("change_fields.fields.#{group_field.name}"))
        end

        it 'agent_field returns default label' do
          expect(agent_field.translated_label(true)).to eq(I18n.t("change_fields.fields.#{agent_field.name}"))
        end

        it 'description_field returns default label' do
          expect(description_field.translated_label(true)).to eq(I18n.t("change_fields.fields.#{description_field.name}"))
        end

        it 'department_field returns default label' do
          expect(department_field.translated_label(true)).to eq(I18n.t("change_fields.fields.#{department_field.name}"))
        end

        it 'category_field returns default label' do
          expect(category_field.translated_label(true)).to eq(I18n.t("change_fields.fields.#{category_field.name}"))
        end

        it 'status_field returns default label' do
          expect(status_field.translated_label(true)).to eq(I18n.t("change_fields.fields.#{status_field.name}"))
        end

        it 'risk_field returns default label' do
          expect(risk_field.translated_label(true)).to eq(I18n.t("change_fields.fields.#{risk_field.name}"))
        end

        it 'change_type returns default label' do
          expect(change_type.translated_label(true)).to eq(I18n.t("change_fields.fields.#{change_type.name}"))
        end

        it 'priority_field returns default label' do
          expect(priority_field.translated_label(true)).to eq(I18n.t("change_fields.fields.#{priority_field.name}"))
        end

        it 'impact_field returns default label' do
          expect(impact_field.translated_label(true)).to eq(I18n.t("change_fields.fields.#{impact_field.name}"))
        end

        it 'change_window returns default label' do
          expect(change_window.translated_label(true)).to eq(I18n.t("change_fields.fields.#{change_window.name}"))
        end

        it 'planned_start_date returns default label' do
          expect(planned_start_date.translated_label(true)).to eq(I18n.t("change_fields.fields.#{planned_start_date.name}"))
        end

        it 'planned_end_date returns default label' do
          expect(planned_end_date.translated_label(true)).to eq(I18n.t("change_fields.fields.#{planned_end_date.name}"))
        end
      end

      context 'when change_fields_rename? flag is enabled and unescape_html flag is false' do
        before do
          RequestStore.clear!
          @account.reload.enable_change_fields_rename!
        end

        let(:status_field) do Itil::ChangeField.new(name: 'status', label: '&amp; Status',
                                                   description: 'Change status', field_type: :default_status,
                                                   field_options: { 'meta' => { 'label_changed' => true } }) end
        let(:risk_field) do Itil::ChangeField.new(name: 'risk', label: '&amp; Risk',
                                                 description: 'Change Risk', field_type: :default_risk,
                                                 field_options: { 'meta' => { 'label_changed' => true } }) end
        let(:change_type) do Itil::ChangeField.new(name: 'change_type', label: '&amp; Type',
                                                  description: 'Change Type', field_type: :default_change_type,
                                                  field_options: { 'meta' => { 'label_changed' => true } }) end
        let(:priority_field) do Itil::ChangeField.new(name: 'priority', label: '&amp; Priority',
                                                     description: 'Change priority', field_type: :default_priority,
                                                     field_options: { 'meta' => { 'label_changed' => true } }) end
        let(:impact_field) do Itil::ChangeField.new(name: 'impact', label: '&amp; Impact',
                                                   description: 'Change impact', field_type: :default_impact,
                                                   field_options: { 'meta' => { 'label_changed' => true } }) end

        let(:change_window) do Itil::ChangeField.new(name: 'change_window', label: '&amp; Maintenance Window',
                                                    description: 'Default Maintenance window', field_type: :default_change_window,
                                                    field_options: { 'meta' => { 'label_changed' => true } }) end

        let(:planned_start_date) do Itil::ChangeField.new(name: 'planned_start_date', label: '&amp; Planned Start Date',
                                                         description: 'Planned Start Date', field_type: :default_planned_start_date,
                                                         field_options: { 'meta' => { 'label_changed' => true } }) end

        let(:planned_end_date) do Itil::ChangeField.new(name: 'planned_end_date', label: '&amp; Planned End Date',
                                                       description: 'Planned End Date', field_type: :default_planned_end_date,
                                                       field_options: { 'meta' => { 'label_changed' => true } }) end

        it 'status_field returns escaped custom label' do
          allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([status_field])
          expect(status_field.translated_label).to eq('&amp; Status')
        end

        it 'risk_field returns escaped custom label' do
          allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([risk_field])
          expect(risk_field.translated_label).to eq('&amp; Risk')
        end

        it 'change_type returns escaped custom label' do
          allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([change_type])
          expect(change_type.translated_label).to eq('&amp; Type')
        end

        it 'priority_field returns escaped custom label' do
          allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([priority_field])
          expect(priority_field.translated_label).to eq('&amp; Priority')
        end

        it 'impact_field returns escaped custom label' do
          allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([impact_field])
          expect(impact_field.translated_label).to eq('&amp; Impact')
        end

        it 'change_window returns escaped custom label' do
          allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([change_window])
          expect(change_window.translated_label).to eq('&amp; Maintenance Window')
        end

        it 'planned_start_date returns escaped custom label' do
          allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([planned_start_date])
          expect(planned_start_date.translated_label).to eq('&amp; Planned Start Date')
        end

        it 'planned_end_date returns escaped custom label' do
          allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([planned_end_date])
          expect(planned_end_date.translated_label).to eq('&amp; Planned End Date')
        end
      end

      context 'when change_fields_rename? flag is enabled and unescape_html flag is true' do
        before do
          RequestStore.clear!
          @account.reload.enable_change_fields_rename!
        end

        let(:status_field) do Itil::ChangeField.new(name: 'status', label: '&amp; Status',
                                                    description: 'Change status', field_type: :default_status,
                                                    field_options: { 'meta' => { 'label_changed' => true } }) end
        let(:risk_field) do Itil::ChangeField.new(name: 'risk', label: '&amp; Risk',
                                                  description: 'Change Risk', field_type: :default_risk,
                                                  field_options: { 'meta' => { 'label_changed' => true } }) end
        let(:change_type) do Itil::ChangeField.new(name: 'change_type', label: '&amp; Type',
                                                   description: 'Change Type', field_type: :default_change_type,
                                                   field_options: { 'meta' => { 'label_changed' => true } }) end
        let(:priority_field) do Itil::ChangeField.new(name: 'priority', label: '&amp; Priority',
                                                      description: 'Change priority', field_type: :default_priority,
                                                      field_options: { 'meta' => { 'label_changed' => true } }) end
        let(:impact_field) do Itil::ChangeField.new(name: 'impact', label: '&amp; Impact',
                                                    description: 'Change impact', field_type: :default_impact,
                                                    field_options: { 'meta' => { 'label_changed' => true } }) end

        let(:change_window) do Itil::ChangeField.new(name: 'change_window', label: '&amp; Maintenance Window',
                                                     description: 'Default Maintenance window', field_type: :default_change_window,
                                                     field_options: { 'meta' => { 'label_changed' => true } }) end

        let(:planned_start_date) do Itil::ChangeField.new(name: 'planned_start_date', label: '&amp; Planned Start Date',
                                                          description: 'Planned Start Date', field_type: :default_planned_start_date,
                                                          field_options: { 'meta' => { 'label_changed' => true } }) end

        let(:planned_end_date) do Itil::ChangeField.new(name: 'planned_end_date', label: '&amp; Planned End Date',
                                                        description: 'Planned End Date', field_type: :default_planned_end_date,
                                                        field_options: { 'meta' => { 'label_changed' => true } }) end

        it 'status_field returns unescaped custom label' do
          allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([status_field])
          expect(status_field.translated_label(true)).to eq('& Status')
        end

        it 'risk_field returns unescaped custom label' do
          allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([risk_field])
          expect(risk_field.translated_label(true)).to eq('& Risk')
        end

        it 'change_type returns unescaped custom label' do
          allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([change_type])
          expect(change_type.translated_label(true)).to eq('& Type')
        end

        it 'priority_field returns unescaped custom label' do
          allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([priority_field])
          expect(priority_field.translated_label(true)).to eq('& Priority')
        end

        it 'impact_field returns unescaped custom label' do
          allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([impact_field])
          expect(impact_field.translated_label(true)).to eq('& Impact')
        end

        it 'change_window returns unescaped custom label' do
          allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([change_window])
          expect(change_window.translated_label(true)).to eq('& Maintenance Window')
        end

        it 'planned_start_date returns unescaped custom label' do
          allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([planned_start_date])
          expect(planned_start_date.translated_label(true)).to eq('& Planned Start Date')
        end

        it 'planned_end_date returns unescaped custom label' do
          allow_any_instance_of(Account).to receive(:change_fields_from_cache).and_return([planned_end_date])
          expect(planned_end_date.translated_label(true)).to eq('& Planned End Date')
        end
      end
    end

    context 'custom fields' do
      context 'when pcr_custom_field_translation? flag is disabled and unescape_html flag is false' do
        let(:custom_field) { Itil::ChangeField.new(name: 'custom_field_1', label: '&amp; Custom field', description: 'Custom field', field_type: :custom_text) }

        it 'custom_field returns escaped label' do
          expect(custom_field.translated_label).to eq('&amp; Custom field')
        end
      end

      context 'when pcr_custom_field_translation? flag is disabled and unescape_html flag is true' do
        let(:custom_field) { Itil::ChangeField.new(name: 'custom_field_1', label: '&amp; Custom field', description: 'Custom field', field_type: :custom_text) }

        it 'custom_field returns unescaped label' do
          expect(custom_field.translated_label(true, true)).to eq('& Custom field')
        end
      end

      context 'when pcr_custom_field_translation? flag is enabled and unescape_html flag is false' do
        let(:custom_field) { Itil::ChangeField.new(name: 'custom_field_1', label: '&amp; Custom field', description: 'Custom field', field_type: :custom_text) }

        it 'custom_field returns escaped label' do
          expect(custom_field.translated_label).to eq('&amp; Custom field')
        end
      end

      context 'when pcr_custom_field_translation? flag is enabled and unescape_html flag is true' do
        let(:custom_field) { Itil::ChangeField.new(name: 'custom_field_1', label: '&amp; Custom field', description: 'Custom field', field_type: :custom_text) }

        it 'custom_field returns unescaped label' do
          expect(custom_field.translated_label(true)).to eq('& Custom field')
        end
      end
    end
  end
end
