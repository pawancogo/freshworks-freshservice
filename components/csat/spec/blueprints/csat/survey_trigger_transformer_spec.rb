# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Csat::SurveyTriggerTransformer, type: :blueprint do
  include ::Ticket::TicketFieldsTestHelper
  include Itil::BoLegoHelper
  include TicketHelper
  subject(:transformer) { described_class.new }

  let(:user) { add_test_agent(@account) }

  context '#transform_value_to_api_name - transform_workspace' do
    it 'should return workspace api name' do
      transformer.integer_field_api_names = []
      workspace = Account.current.workspaces_from_cache.first
      expect(transformer.transform_value_to_api_name(:workspace_id, workspace.display_id, ::Csat::SurveyTrigger.trigger_types[:transactional], workspace.api_name)).to eq(workspace.api_name)
    end

    it 'should not return workspace api name - when invalid workspace id is sent' do
      workspace_display_id = Time.now.to_i
      expect(transformer.transform_workspace(workspace_display_id)).to eq(workspace_display_id)
    end
  end

  context '#transform_value_to_api_name - transform_lookup_value' do
    it 'should return workspace api name' do
      transformer.integer_field_api_names = []
      department = @account.contact_form.contact_fields_from_cache.detect { |field| field.name.eql?('reporting_manager') }
      user = User.first
      expect(transformer.transform_value_to_api_name(:reporting_manager_id, { id: user.id }, ::Csat::SurveyTrigger.trigger_types[:scheduled], department.api_name)).to eq(user.api_name)
    end
  end

  describe '#transform_field_value - transform_event_dependent_field_value' do
    let(:trigger_type) { Csat::SurveyTrigger.trigger_types[:transactional] }
    let(:field) { @account.ticket_fields.find_by(api_name: 'major_incident_type') }
    let(:picklist) { field.picklist_values.first }

    context 'when event is true' do
      it 'calls transform_picklist_id' do
        expect(transformer).to receive(:transform_picklist_id).with(field, picklist.id.to_s, trigger_type).and_call_original
        transformer.transform_field_value(field.name, picklist.id.to_s, trigger_type, event: true)
      end
    end

    context 'when event is false' do
      it 'calls transform_picklist_value' do
        expect(transformer).to receive(:transform_picklist_value).with(field, picklist.value, trigger_type).and_call_original
        transformer.transform_field_value(field.name, picklist.value, trigger_type)
      end
    end
  end

  context '#transform_field_value - transform_picklist_value' do
    it 'should verify ticket type api name when picklist value is sent' do
      ticket_custom_dropdown_field = create_custom_field_dropdown
      picklist = ticket_custom_dropdown_field.picklist_values.first
      expect(transformer.transform_field_value(ticket_custom_dropdown_field.name, picklist.value, ::Csat::SurveyTrigger.trigger_types[:transactional])).to eq(picklist.api_name)
    end
  end

  context '#transform_field_value - transform_picklist_id' do
    it 'should verify ticket type api name when picklist id is sent' do
      ticket_type_field = @account.ticket_fields.find_by(field_type: 'default_ticket_type')
      picklist = ticket_type_field.picklist_values.first
      expect(transformer.transform_field_value(ticket_type_field.name, picklist.id, ::Csat::SurveyTrigger.trigger_types[:transactional])).to eq(picklist.api_name)
    end
  end

  context '#transform_field_value - transform_picklist_id' do
    it 'should verify ticket type api name when picklist id is sent' do
      ticket_type_field = @account.ticket_fields.find_by(field_type: 'default_ticket_type')
      picklist = ticket_type_field.picklist_values.first
      expect(transformer.transform_field_value(ticket_type_field.name, picklist.id, ::Csat::SurveyTrigger.trigger_types[:transactional])).to eq(picklist.api_name)
    end
  end

  context '#transform_field_value - transform_custom_lookup_value' do
    it 'should verify ticket custom lookup for bo scenario' do
      allow_any_instance_of(Account).to(receive(:ticket_custom_lookup?).and_return(true))
      test_bo, _lego_entitiy = create_test_bo
      custom_bo_lookup_field = create_ticket_lookup_field({ data_source: "bo_#{test_bo.id}", bo_id: test_bo.id })
      expect(transformer.transform_field_value(custom_bo_lookup_field.name, { id: 1, value: 'test' }, ::Csat::SurveyTrigger.trigger_types[:transactional])).to eq('test')
    end

    it 'should verify ticket custom lookup for location' do
      allow_any_instance_of(Account).to(receive(:ticket_custom_lookup?).and_return(true))
      custom_lookup_location_field = create_ticket_lookup_field
      user = User.first
      expect(transformer.transform_field_value(custom_lookup_location_field.name, { id: user.id }, ::Csat::SurveyTrigger.trigger_types[:transactional])).to eq(user.api_name)
    end
  end

  context '#get_lookup_field_value' do
    it 'should return location value' do
      expect(transformer.get_lookup_field_value(Cmdb::Location.name, 'America')).to eq('America')
    end
  end

  context '#transform_custom_object' do
    it 'should verify bo api name blank case' do
      allow(transformer).to receive(:construct_dependency).and_return(nil)
      expect(transformer.transform_custom_object('bo', { value: 'test'})).to eq('test')
    end
  end

  context '#transform_value_to_api_name - transform_source_value' do
    it 'should verify source api name for ticket source value' do
      transformer.integer_field_api_names = []
      source = Workspace.current.ticket_sources_from_cache.first
      expect(transformer.transform_value_to_api_name(:source, source.choice_id, ::Csat::SurveyTrigger.trigger_types[:transactional], source.api_name)).to eq(source.api_name)
    end
  end

  context '#transform_value_to_api_name - transform_picklist_value' do
    it 'should verify status api name for picklist value' do
      transformer.integer_field_api_names = []
      status = Account.current.ticket_statuses.first
      expect(transformer.transform_value_to_api_name(:status, status.status_id, ::Csat::SurveyTrigger.trigger_types[:transactional], status.api_name)).to eq(status.api_name)
    end
  end

  context '#transform_value, transform_event, transform_field_name_and_value, transform_conditions' do
    let(:st) { FactoryBot.create(:csat_survey_trigger, account: @account, workspace: Workspace.current, user: user, created_by: user.id, updated_by: user.id) }

    it 'should verify status api name for picklist value' do
      transformer.integer_field_api_names = []
      status = Account.current.ticket_statuses.first
      expect(transformer.transform_value(:status, [status.status_id], ::Csat::SurveyTrigger.trigger_types[:transactional], status.api_name, false)).to eq([status.api_name])
    end

    it 'should verify transform_event when even from and to is nil' do
      st.event = { 'name' => 'status'}
      st.save(validate: false)
      expect(transformer.transform_event(st)).to eq(st.event)
    end

    it 'should verify transform_field_name_and_value - for custom field' do
      ticket_custom_dropdown_field = create_custom_field_dropdown
      picklist = ticket_custom_dropdown_field.picklist_values.first
      expect(transformer.transform_field_name_and_value(ticket_custom_dropdown_field.name, picklist.value, Csat::SurveyTrigger.trigger_types[:transactional], false)).to eq([ticket_custom_dropdown_field.api_name, picklist.api_name])
    end

    it 'should verify transform_conditions - for survey trigger - when condition data is nil' do
      st.config['condition_data'] = nil
      st.save(validate: false)
      expect(transformer.transform_conditions(st)).to be_nil
    end

    it 'should verify transform_survey - with dependency' do
      st.survey_info['workspace_id'] = Workspace.current.display_id
      st.save(validate: false)
      result_hash = {}
      transformer = described_class.new({ dependency: true })
      result = transformer.transform(result_hash, st)
      expect(result[:dependencies].first[:entity_type]).to eq('Dynamic::Csat::Survey')
    end
  end
end
