# frozen_string_literal: true

require 'spec_helper'
describe AuditLog::Transformers::FormTemplate do
  include Ticket::TicketFieldsSpecHelper
  include Ticket::TicketFieldsTestHelper
  before_all do
    workspace_id = Workspace.primary_workspace.display_id
    create_custom_field_ticket('tft_text_field', :text, { workspace_id: workspace_id })
    create_custom_field_ticket('tft_paragraph_field', :paragraph)
    create_custom_field_ticket("tft_number_field", :number, { workspace_id: workspace_id })
    create_custom_field_ticket("tft_decimal_field", :decimal, { workspace_id: workspace_id })
    create_custom_field_ticket("tft_checkbox_field", :checkbox, { workspace_id: workspace_id })
    create_custom_field_ticket('tft_date_field', :date, { workspace_id: workspace_id })
    create_custom_field_dropdown('tft_dropdown_field', %w[Choice1 Choice2], true, workspace_id)
    create_multiselect_dropdown_field(%w[Choice1 Choice2 Choice3 Choice4], workspace_id, field_alias: 'tft_multiselect_dropdown_test')
    options = {
      field_choices: [
      {
        'label' => 'choice 1',
        'position' => '0',
        'nested_options' => [
          {
            'label' => 'sub choice 1',
            'position' => '0',
            'nested_options' => [{ 'label' => 'item choice 1', 'position' => '0' }]
          }
        ]
      },
      {
        'label' => 'choice 2',
        'position' => '0',
        'nested_options' => [
          {
            'label' => 'sub choice 1',
            'position' => '0',
            'nested_options' => [{ 'label' => 'item choice 1', 'position' => '0' }]
          }
        ]
      }
      ]
    }
    create_dependent_custom_field(%w(tft_dependent_1 tft_dependent_2 tft_dependent_3), options, workspace_id)
    archived_field = create_custom_field_ticket('tft_archived_text_field', :text, { workspace_id: workspace_id })
    archived_field.state = Helpdesk::TicketField::FIELD_STATES[:archived]
    archived_field.save!
    deleted_field = create_custom_field_ticket('tft_deleted_text_field', :text, { workspace_id: workspace_id })
    deleted_field.state = Helpdesk::TicketField::FIELD_STATES[:inactive]
    deleted_field.save!
    @single_lookup_field = create_lookup_field(workspace_id, LookupFields::Constants::DATA_SOURCES[5][0].to_s, {field_alias: 'tft_single_lookup_field'})
    create_multi_lookup_field(workspace_id, {field_alias: 'tft_multi_lookup_field', data_source: 5, account: Account.current })
  end

  shared_examples :form_templates do |action|
    let(:case_inputs) { JSON.parse(File.read(Rails.root.join('spec', 'audit_log', 'form_templates', 'input', "#{action}.json"))) }
    let(:expected_result) { JSON.parse(File.read(Rails.root.join('spec', 'audit_log', 'form_templates', 'output', "#{action}.json"))) }

    it "should match the transformation" do
      form_templates = described_class.new(case_inputs.deep_symbolize_keys!)
      actual_result = form_templates.transform_description
      expect(actual_result).to match_array(expected_result)
    end
  end

  describe "create" do
    it_behaves_like :form_templates, 'ticket_form_create_with_all_agents'
    it_behaves_like :form_templates, 'ticket_form_create_with_group_access'
    it_behaves_like :form_templates, 'change_form_template'
  end

  describe "update" do
    it_behaves_like :form_templates, 'ticket_form_update'
    it_behaves_like :form_templates, 'ticket_form_invalid_workspace'
    it_behaves_like :form_templates, 'ticket_form_single_update'
  end

  describe 'destroy' do
    it_behaves_like :form_templates, 'ticket_form_destroy'
  end

  describe '#process_attribute?' do
    let(:ht_response) { JSON.parse(File.read(Rails.root.join('spec', 'audit_log', 'form_templates', 'input', "change_form_template.json"))) }
    let(:form_template_transformer) { described_class.new(ht_response.deep_symbolize_keys!) }

    it 'get_value_from_choices_hash should return None in case of invalid input' do
      ticket_field = Account.current.ticket_fields.find_by(field_type: 'default_source')
      expect(form_template_transformer.get_value_from_choices_hash(ticket_field: ticket_field, field_value: nil, workspace: Workspace.primary_workspace)).to eq('None')
    end

    it 'custom_ticket_field_value should return value for custom lookup field' do
      department = Account.current.departments.first
      actual_value = form_template_transformer.custom_ticket_field_value(@single_lookup_field, department.id.to_s)
      expect(actual_value).to eq(department.name)
    end

    it 'get_translated_field_name should return field name if ticket_field is empty' do
      allow(form_template_transformer).to receive(:get_ticket_field).and_return(nil)
      field_name = 'unavailable_field'
      expect(form_template_transformer.send(:get_translated_field_name, field_name)).to eq(field_name)
    end

    it 'ticket_field_label should return translated label for custom field' do
      expect(CustomTranslate).to receive(:label).with(@single_lookup_field.label).and_call_original
      form_template_transformer.ticket_field_label(@single_lookup_field)
    end

    it 'process_helpdesk_access_for_create should return nil for invalid es_access_type' do
      expect(form_template_transformer.send(:process_helpdesk_access_for_create, nil, nil)).to be_nil
    end

    it 'returns true for :es_access_type, es_group_accesses with :create action' do
      expect(form_template_transformer.send(:process_attribute?, :es_access_type, :create)).to be_truthy
      expect(form_template_transformer.send(:process_attribute?, :es_group_accesses, :create)).to be_truthy
    end

    it 'translated_ticket_field_label returns translated label' do
      nested_field = Account.current.nested_ticket_fields.first
      expect(form_template_transformer.send(:translated_ticket_field_label, nested_field)).to eq(nested_field.translated_label)
    end

    it 'translated_ticket_field_label returns nil for non ticket field' do
      change_field = Account.current.change_fields.first
      expect(form_template_transformer.send(:translated_ticket_field_label, change_field)).to eq(nil)
    end

    it 'get_ticket_field_values should return values for non-ticket field' do
      ticket_field = double('Helpdesk::TicketField', field_type: 'non_matching_type', default?: true, all_lookup_field?: false, nested_field?: false)
      expect(form_template_transformer.send(:get_ticket_field_values, ticket_field, 'value', current_workspace: Workspace.current)).to be_nil
    end
  end

end
