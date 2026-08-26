# frozen_string_literal: true
require 'spec_helper'
# rubocop:disable all
RSpec.describe Itil::SchedulesHelper, type: :helper do
  include TicketHelper
  include Ticket::TicketFieldsSpecHelper
  include Itil::RouteHelper
  include Rails.application.routes.url_helpers
  include ApplicationHelper
  include WorkspaceHelper
  include ScheduleHelper
  include ContactFieldsHelper
  include ClientHelper

  before(:each) do
    allow(controller).to receive(:controller_name).and_return('tickets')
    allow(helper).to receive(:current_user).and_return(nil)
    allow(helper).to receive(:current_account).and_return(Account.current)
    allow(helper).to receive(:department_search_enabled?).and_return(false)
    allow(helper).to receive(:add_cc_field_tag).and_return('')
    allow(helper).to receive(:add_name_field).and_return('')
    allow(helper).to receive(:add_requester_field).and_return('Add Requester')
    allow(helper).to receive(:gsub_id).and_return('test_id')
    allow(helper).to receive(:lookup_field_values).and_return('test_value')
    allow(helper).to receive(:nested_field_tag).and_return('nested_field')
    allow(helper).to receive(:select).and_return('<select>test</select>')
    allow(helper).to receive(:text_field).and_return('<input type="text">test</input>')
    allow(I18n).to receive(:t).and_return('test message')
    allow(helper).to receive(:render).and_return('rendered_content')
    
    # Mock constants and methods used in location_lookup?
    stub_const('LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY', { 1 => :locations })
  end

  before(:each) do
    @schedule = create_weekly_schedule(every: 0)
  end

  describe 'Helpdesk::TicketField#html_unescaped_choices for MSP', account_mode: :msp do
    let(:client) { create_client }
    let(:agent_data_role) { create_role({ name: Faker::Name.name, role_type: Role::ROLE_TYPES[:data]}) }
    let!(:agent) { add_test_agent(@account, { role: agent_data_role.id, user_roles_attributes: [{ role_id: agent_data_role.id, workspace_id: client.display_id }], workspace_info: [{ workspace_id: client.display_id, roles: [] }] }) }
    let!(:agent_without_access) { add_test_agent(@account, { role: agent_data_role.id, user_roles_attributes: [{ role_id: agent_data_role.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }], workspace_info: [{ workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, roles: [] }] }) }
    let!(:global_agent) { add_test_agent(@account, { role: agent_data_role.id, user_roles_attributes: [{ role_id: agent_data_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }], workspace_info: [{ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, roles: [] }] }) }

    context 'when msp_client_acl flag is enabled' do
      before do
        allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
        Workspace.global_workspace.clear_workspace_agents_from_cache
      end

      it 'returns all groups for default_group by delegating to default_group_choices' do
        @ticket_field = Account.current.ticket_fields.where(field_type: :default_group).first
        choices = @ticket_field.html_unescaped_choices(nil, nil, workspace: client)
        expect(choices.size).to eq(Account.current.groups_from_cache.size)
      end

      it 'returns workspace-scoped agents along with global agents for default_agent by delegating to default_agent_choices' do
        @ticket_field = Account.current.ticket_fields.where(field_type: :default_agent).first
        choices = @ticket_field.html_unescaped_choices(nil, nil, workspace: client)
        expect(choices).to include([CGI.unescapeHTML(agent.name), agent.id], [CGI.unescapeHTML(global_agent.name), global_agent.id])
        expect(choices).to_not include([CGI.unescapeHTML(agent_without_access.name), agent_without_access.id])
      end
    end

    context 'when msp_client_acl flag is disabled' do
      it 'returns all groups for default_group by delegating to default_group_choices' do
        @ticket_field = Account.current.ticket_fields.where(field_type: :default_group).first
        choices = @ticket_field.html_unescaped_choices(nil, nil, workspace: client)
        expect(choices.size).to eq(Account.current.groups_from_cache.size)
      end

      it 'returns all agents for default_agent by delegating to default_agent_choices' do
        @ticket_field = Account.current.ticket_fields.where(field_type: :default_agent).first
        choices = @ticket_field.html_unescaped_choices(nil, nil, workspace: client)
        expect(choices).to include([CGI.unescapeHTML(agent.name), agent.id], [CGI.unescapeHTML(global_agent.name), global_agent.id], [CGI.unescapeHTML(agent_without_access.name), agent_without_access.id])
      end
    end
  end

  describe 'testing section fields' do
    before(:each) do
      @ticket_field = create_section_field
    end
    it 'should test section ticket field' do
      response = custom_ticket_field(@ticket_field, {custom_field: @ticket_field.name})
      expect(response).to eql(@ticket_field.name)
    end
    it 'should test section field' do
      response = construct_schedule_section_fields(nil, @ticket_field, {custom_field: @ticket_field.name}, false, nil)
      expect(response).to include('textarea')
    end
  end

  describe 'Testing custom_ticket_field method' do
    it 'should test nested field' do
      @ticket_field, _child_field = create_ticket_nested_field
      response = custom_ticket_field(@ticket_field, {custom_field: @ticket_field.name})
      expect(response.keys).to include(:category_val)
    end
    it 'should test date field' do
      @ticket_field = create_custom_field_ticket('date', :date)
      response = custom_ticket_field(@ticket_field, {custom_field: @ticket_field.name})
      expect(response).to be(nil)
    end
  end

  describe 'Testing construct_schedule_ticket_component method' do
    it 'should test date field construction with pl value' do
      @ticket_field = create_custom_field_ticket('date', :date, required_for_closure:true)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'date', true, Time.zone.now, '', false, false, 'pl_value')
      expect(response).to include('custom_date')
    end
    it 'should test date field construction' do
      @ticket_field = create_custom_field_ticket('date', :date, required_for_closure:true)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'date', true, Time.zone.now)
      expect(response).to include('custom_date')
    end
    describe 'testing with date field' do
      before(:each) do
        @ticket_field = create_custom_field_ticket('date', :date)
      end
      it 'should test date field construction with required_for_closure as false' do
        response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'date', false, Time.zone.now)
        expect(response).to include('custom_date')
      end
      it 'should test date field construction with field_name' do
        response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'date', false, Time.zone.now, 'date_1')
        expect(response).to include('custom_date')
      end
    end
    it 'should test date field construction with section field as true' do
      @ticket_field = create_custom_field_ticket('date', :date , section: true)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'date', true, Time.zone.now)
      expect(response).to include('custom_date')
    end
    describe 'testing with date_only field to true' do
      before(:each) do
        @ticket_field = create_custom_field_ticket('date', :date , date_only: true)
      end
      it 'should test date field construction with section field as true' do
        response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'date', true, Time.zone.now)
        expect(response).to include('custom_date')
      end
      it 'should test date field construction with field value empty' do
        response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'date', true, nil)
        expect(response).to include('custom_date')
      end
    end
    it 'should test decimal field construction' do
      @ticket_field = create_custom_field_ticket('decimal', :decimal)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'decimal', false)
      expect(response).to include('custom_decimal')
    end
    it 'should test para field construction' do
      @ticket_field = create_custom_field_ticket('paragraph', :paragraph)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'paragraph', false)
      expect(response).to include('textarea')
    end
    it 'should test dropdown field construction' do
      @ticket_field = Account.current.ticket_fields.where(field_type: :default_status).first
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'dropdown', false)
      expect(response).to include('status')
    end
    it 'should test hidden field construction' do
      @ticket_field = create_custom_field_ticket('paragraph', :paragraph)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'hidden', false)
      expect(response).to include('hidden')
    end
    it 'should test checkbox field construction' do
      @ticket_field = create_custom_field_ticket('checkbox', :checkbox)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'checkbox', false)
      expect(response).to include('checkbox')
    end
  end

  describe '#prepare_schedule_arrays' do
    it 'prepares arrays for months, days, and dates' do
      result = helper.prepare_schedule_arrays
      expect(result[:month_array].size).to eq(12)
      expect(result[:day_array].size).to eq(7)
      expect(result[:date_array].size).to eq(32)
    end
  end

  describe '#formatted_start_date' do
    let(:schedule) { double('Schedule', schedule_data: { start_date: '2025-01-25', one_time_schedule_date: nil }, created_at: Time.zone.now) }

    it 'returns formatted start date when edit is true and start_date is present' do
      result = helper.formatted_start_date(schedule, true)
      expect(result).to eq('25-01-2025')
    end

    it 'returns formatted one_time_schedule_date when edit is true and one_time_schedule_date is present' do
      allow(schedule).to receive(:schedule_data).and_return({ start_date: nil, one_time_schedule_date: '2025-02-25' })
      result = helper.formatted_start_date(schedule, true)
      expect(result).to eq('25-02-2025')
    end

    it 'returns created_at date when edit is true and both start_date and one_time_schedule_date are not present' do
      allow(schedule).to receive(:schedule_data).and_return({ start_date: nil, one_time_schedule_date: nil })
      allow(schedule).to receive(:created_at).and_return(Time.zone.parse('2025-03-25'))
      result = helper.formatted_start_date(schedule, true)
      expect(result).to eq('25-03-2025')
    end

    it 'returns current date when edit is false' do
      result = helper.formatted_start_date(schedule, false)
      expect(result).to eq(Time.zone.now.strftime('%d-%m-%Y'))
    end
  end

  describe '#update_schedule_data' do
    let(:schedule) { double('Schedule', schedule_data: { hour: 10, min: 30, start_hour: nil, start_min: nil }) }

    it 'updates schedule data with start_hour and start_min' do
      helper.update_schedule_data(schedule)
      expect(schedule.schedule_data[:start_hour]).to eq(10)
      expect(schedule.schedule_data[:start_min]).to eq(30)
    end

    it 'does not update start_hour and start_min if start_hour is present' do
      allow(schedule).to receive(:schedule_data).and_return({ hour: 10, min: 30, start_hour: 9, start_min: 15 })
      helper.update_schedule_data(schedule)
      expect(schedule.schedule_data[:start_hour]).to eq(9)
      expect(schedule.schedule_data[:start_min]). to eq(15)
    end
  end

  describe '#migrate_old_schedule' do
    it 'frequency remains the same if frequency is 1 and months are 12' do
      schedule = create_old_monthly_schedule(months: ["january", "february", "march", "april", "may", "june", "july", "august", "september", "october", "november", "december"])
      helper.migrate_old_schedule(schedule)
      expect(schedule.frequency).to eq(1)
      expect(schedule.schedule_data[:monthly_schedule_type]).to eq("specific_day")
      schedule.destroy
    end

    it 'updates frequency to 6 if months are < 12' do
      schedule = create_old_monthly_schedule
      helper.migrate_old_schedule(schedule)
      expect(schedule.frequency).to eq(6)
      schedule.destroy
    end

    it 'frequency remains the same if frequency != 1' do
      schedule = create_weekly_schedule(every: 0)
      helper.migrate_old_schedule(schedule)
      expect(schedule.frequency).to eq(2)
      schedule.destroy
    end

    it 'frequency remains the same if months is set as nil' do
      schedule = create_old_monthly_schedule
      schedule.schedule_data[:months] = nil
      helper.migrate_old_schedule(schedule)
      expect(schedule.frequency).to eq(1)
      schedule.destroy
    end

    it 'does not update frequency if every is present' do
      schedule = create_old_monthly_schedule
      allow(schedule).to receive(:schedule_data).and_return({ every: 1, hour: 10, min: 30 })
      helper.migrate_old_schedule(schedule)
      expect(schedule.frequency).to eq(1)
      schedule.destroy
    end

    it 'does not update frequency if frequency != 1' do
      schedule = create_old_monthly_schedule
      schedule.frequency = 2
      helper.migrate_old_schedule(schedule)
      expect(schedule.frequency).to eq(2)
      schedule.destroy
    end
  end

  describe 'Testing build_requester_component method' do
    before(:each) do
      @schedule = double('Schedule', handler_data: { helpdesk_ticket: { requester_id: 123 } })
      allow(helper).to receive(:@schedule).and_return(@schedule)
      allow(@schedule).to receive(:requester_info).and_return({})
    end

    it 'should test requester element with is_edit true' do
      @ticket_field = create_custom_field_ticket('requester', :text)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'requester', false, '', '', false, true)
      expect(response).to include('requester-email')
    end

    it 'should test requester element with is_edit false' do
      @ticket_field = create_custom_field_ticket('requester', :text)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'requester', false, '', '', false, false)
      expect(response).to include('requester-email')
    end
  end

  describe 'Testing build_email_component method' do
    it 'should test email element with portal_cc_field true and not edit' do
      @ticket_field = create_custom_field_ticket('email', :text)
      allow(@ticket_field).to receive(:portal_cc_field?).and_return(true)
      allow(controller).to receive(:controller_name).and_return('tickets')
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'email', false)
      expect(response).to include('email')
    end

    it 'should test email element with portal_cc_field false' do
      @ticket_field = create_custom_field_ticket('email', :text)
      allow(@ticket_field).to receive(:portal_cc_field?).and_return(false)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'email', false)
      expect(response).to include('email')
    end

    it 'should test email element with portal_cc_field true and edit mode' do
      @ticket_field = create_custom_field_ticket('email', :text)
      allow(@ticket_field).to receive(:portal_cc_field?).and_return(true)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'email', false, '', '', false, true)
      expect(response).to include('email')
    end

    it 'should test email element with feedback_widget controller' do
      @ticket_field = create_custom_field_ticket('email', :text)
      allow(@ticket_field).to receive(:portal_cc_field?).and_return(true)
      allow(controller).to receive(:controller_name).and_return('feedback_widget')
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'email', false)
      expect(response).to include('email')
    end

    it 'should test email element with current_user present' do
      @ticket_field = create_custom_field_ticket('email', :text)
      @ticket_field.field_options.merge!({ 'portalcc' => true, 'portalcc_to' => 'all' })
      @ticket_field.save
      allow(helper).to receive(:current_user).and_return(double('User'))
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'email', false)
      expect(response).to include('email')
    end

    it 'should test email element with portal_cc_field false' do
      @ticket_field = create_custom_field_ticket('email', :text)
      allow(@ticket_field).to receive(:portal_cc_field?).and_return(false)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'email', false)
      expect(response).to include('email')
    end

    it 'should test email element with portal_cc_field true, not edit, and non-feedback_widget controller' do
      @ticket_field = create_custom_field_ticket('email', :text)
      allow(@ticket_field).to receive(:portal_cc_field?).and_return(true)
      allow(controller).to receive(:controller_name).and_return('tickets')
      allow(helper).to receive(:add_cc_field_tag).and_return('cc_field_added')
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'email', false)
      expect(response).to include('email')
    end

    it 'should test email element with portal_cc_field true, not edit, but feedback_widget controller' do
      @ticket_field = create_custom_field_ticket('email', :text)
      allow(@ticket_field).to receive(:portal_cc_field?).and_return(true)
      allow(controller).to receive(:controller_name).and_return('feedback_widget')
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'email', false)
      expect(response).to include('email')
    end

    it 'should test email element with add_name_field when not edit and no current_user' do
      @ticket_field = create_custom_field_ticket('email', :text)
      allow(@ticket_field).to receive(:portal_cc_field?).and_return(false)
      allow(helper).to receive(:current_user).and_return(nil)
      allow(helper).to receive(:add_name_field).and_return('name_field_added')
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'email', false)
      expect(response).to include('email')
    end

    it 'should test email element without add_name_field when is_edit is true' do
      @ticket_field = create_custom_field_ticket('email', :text)
      allow(@ticket_field).to receive(:portal_cc_field?).and_return(false)
      allow(helper).to receive(:current_user).and_return(nil)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'email', false, '', '', false, true)
      expect(response).to include('email')
    end

    it 'should test email element without add_name_field when current_user exists' do
      @ticket_field = create_custom_field_ticket('email', :text)
      allow(@ticket_field).to receive(:portal_cc_field?).and_return(false)
      allow(helper).to receive(:current_user).and_return(double('user'))
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'email', false)
      expect(response).to include('email')
    end

    it 'should test email element with portal_cc_field true, is_edit true' do
      @ticket_field = create_custom_field_ticket('email', :text)
      allow(@ticket_field).to receive(:portal_cc_field?).and_return(true)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'email', false, '', '', false, true)
      expect(response).to include('email')
    end

    it 'should test email element with portal_cc_field true, is_edit false, feedback_widget controller' do
      @ticket_field = create_custom_field_ticket('email', :text)
      allow(@ticket_field).to receive(:portal_cc_field?).and_return(true)
      allow(controller).to receive(:controller_name).and_return('feedback_widget')
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'email', false)
      expect(response).to include('email')
    end

    it 'should test email element with portal_cc_field true, not edit, non-feedback_widget controller, and add_cc_field_tag called' do
      @ticket_field = create_custom_field_ticket('email', :text)
      allow(@ticket_field).to receive(:portal_cc_field?).and_return(true)
      allow(controller).to receive(:controller_name).and_return('tickets')
      allow(helper).to receive(:add_cc_field_tag).and_return('cc_field_added')
      allow(helper).to receive(:add_name_field).and_return('name_field_added')
      
      response = helper.send(:build_email_component, 'label', 'object_name', 'field_name', @ticket_field, 'value', 'class', 'workspace_id', false, 'pl_value_id')
      
      expect(response).to include('cc_field_added')
      expect(response).to include('name_field_added')
    end
  end

  describe 'Testing build_text_component method' do
    it 'should test text element with default_planned_effort field type' do
      @ticket_field = create_custom_field_ticket('text', :text)
      allow(@ticket_field).to receive(:field_type).and_return('default_planned_effort')
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'text', false)
      expect(response).to include('text')
    end
  end

  describe 'Testing build_paragraph_component method' do
    it 'should test paragraph element with mini_para_field true' do
      @ticket_field = create_custom_field_ticket('paragraph', :paragraph)
      allow(@ticket_field).to receive(:mini_para_field?).and_return(true)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'paragraph', false, 'test content')
      expect(response).to include('textarea')
    end

    it 'should test paragraph element with mini_para_field false' do
      @ticket_field = create_custom_field_ticket('paragraph', :paragraph)
      allow(@ticket_field).to receive(:mini_para_field?).and_return(false)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'paragraph', false)
      expect(response).to include('textarea')
    end
  end

  describe 'Testing build_dropdown_component method' do
    it 'should test dropdown element with default_priority field type' do
      @ticket_field = Account.current.ticket_fields.where(field_type: :default_priority).first
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'dropdown', false, '0')
      expect(response).to include('select')
    end

    it 'should test dropdown element with default_ticket_type field type' do
      @ticket_field = Account.current.ticket_fields.where(field_type: :default_ticket_type).first
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'dropdown', false)
      expect(response).to include('select')
    end

    it 'should test dropdown element with default_ticket_type field type ensuring first condition is false' do
      @ticket_field = create_custom_field_ticket('dropdown', :text)
      allow(@ticket_field).to receive(:field_type).and_return('default_ticket_type')
      allow(@ticket_field).to receive(:html_unescaped_choices).and_return(['choice1', 'choice2'])
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'dropdown', false)
      expect(response).to include('select')
    end

    it 'should test dropdown element with other field types' do
      @ticket_field = create_custom_field_ticket('dropdown', :text)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'dropdown', false, '0')
      expect(response).to include('select')
    end

    it 'should test dropdown element with non-special field type' do
      @ticket_field = create_custom_field_ticket('dropdown', :text)
      allow(@ticket_field).to receive(:field_type).and_return('custom_dropdown')
      allow(@ticket_field).to receive(:html_unescaped_choices).and_return([['Option 1', 1], ['Option 2', 2]])
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'dropdown', false, '0')
      expect(response).to include('select')
    end

    it 'should test dropdown element with default_urgency field type' do
      @ticket_field = Account.current.ticket_fields.where(field_type: :default_urgency).first
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'dropdown', false, '0')
      expect(response).to include('select')
    end

    it 'should test dropdown element with default_impact field type' do
      @ticket_field = Account.current.ticket_fields.where(field_type: :default_impact).first
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'dropdown', false, '0')
      expect(response).to include('select')
    end

    it 'should test dropdown element with default_source field type' do
      @ticket_field = Account.current.ticket_fields.where(field_type: :default_source).first
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'dropdown', false, '0')
      expect(response).to include('select')
    end

    it 'should test dropdown element with default_status field type' do
      @ticket_field = Account.current.ticket_fields.where(field_type: :default_status).first
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'dropdown', false, '0')
      expect(response).to include('select')
    end

    it 'should test dropdown element with default_priority field type and non-zero field_value' do
      @ticket_field = Account.current.ticket_fields.where(field_type: :default_priority).first
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'dropdown', false, '5')
      expect(response).to include('select')
    end

    it 'should test dropdown element with other field types and non-zero field_value' do
      @ticket_field = create_custom_field_ticket('dropdown', :text)
      allow(@ticket_field).to receive(:field_type).and_return('custom_dropdown')
      allow(@ticket_field).to receive(:html_unescaped_choices).and_return([['Option 1', 1], ['Option 2', 2]])
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'dropdown', false, '3')
      expect(response).to include('select')
    end
  end

  describe 'Testing build_dropdown_blank_component method' do
    it 'should test dropdown blank element with default_department field type' do
      @ticket_field = Account.current.ticket_fields.where(field_type: :default_department).first
      allow(helper).to receive(:department_search_enabled?).and_return(true)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'dropdown_blank', false)
      expect(response).to include('li')
    end

    it 'should test dropdown blank element with all_lookup_field true' do
      @ticket_field = create_custom_field_ticket('dropdown', :text)
      allow(@ticket_field).to receive(:all_lookup_field?).and_return(true)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'dropdown_blank', false)
      expect(response).to include('li')
    end

    it 'should test dropdown blank element with multi_select_field true' do
      @ticket_field = create_custom_field_ticket('dropdown', :text)
      allow(@ticket_field).to receive(:multi_select_field?).and_return(true)
      allow(@ticket_field).to receive(:html_unescaped_choices).and_return([['Option 1', 1], ['Option 2', 2]])
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'dropdown_blank', false)
      expect(response).to include('select')
    end

    it 'should test dropdown blank element with string field value' do
      @ticket_field = create_custom_field_ticket('dropdown', :text)
      allow(@ticket_field).to receive(:html_unescaped_choices).and_return([['Option 1', 1], ['Option 2', 2]])
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'dropdown_blank', false, '123')
      expect(response).to include('select')
    end
  end

  describe 'Testing build_department_component method' do
    it 'should test department element with field_value present' do
      @ticket_field = Account.current.ticket_fields.where(field_type: :default_department).first
      allow(helper).to receive(:department_search_enabled?).and_return(true)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'dropdown_blank', false, 1)
      expect(response).to include('li')
    end

    it 'should test department element with field_value nil' do
      @ticket_field = Account.current.ticket_fields.where(field_type: :default_department).first
      allow(helper).to receive(:department_search_enabled?).and_return(true)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'dropdown_blank', false, nil)
      expect(response).to include('li')
    end
  end

  describe 'Testing build_department_component method for msp', account_mode: :msp do
    it 'should test department element with field_value present' do
      @ticket_field = Account.current.ticket_fields.where(field_type: :default_department).first
      allow(helper).to receive(:department_search_enabled?).and_return(true)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'dropdown_blank', false, 1)
      expect(response).not_to include('select')
    end

    it 'should test department element with field_value nil' do
      @ticket_field = Account.current.ticket_fields.where(field_type: :default_department).first
      allow(helper).to receive(:department_search_enabled?).and_return(true)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'dropdown_blank', false, nil)
      expect(response).not_to include('select')
    end
  end

  describe 'Testing location lookup for esm' do
    it 'should test location element with field_value present' do
      @ticket_field = create_custom_field_ticket('text', :text)
      allow(@ticket_field).to receive(:multi_lookup_field?).and_return(false)
      allow(@ticket_field).to receive(:all_lookup_field?).and_return(true)
      allow(@ticket_field).to receive(:data_source).and_return(1)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'dropdown_blank', false, {})
      expect(response).not_to include('autocomplete_dropdown')
    end
  end

  describe 'Testing location lookup for msp', account_mode: :msp do
    it 'should test location element with field_value present' do
      @ticket_field = create_custom_field_ticket('text', :text)
      allow(@ticket_field).to receive(:multi_lookup_field?).and_return(false)
      allow(@ticket_field).to receive(:all_lookup_field?).and_return(true)
      allow(@ticket_field).to receive(:data_source).and_return(1)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'dropdown_blank', false, { id: 1 })
      expect(response).to include('li')
    end
  end

  describe 'Testing build_content_component method' do
    it 'should test content element' do
      @ticket_field = create_custom_field_ticket('content', :text)
      allow(@ticket_field).to receive(:field_options).and_return({ 'content_details' => '<p>Test content</p>' })
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'content', false)
      expect(response).to include('Test content')
    end
  end

  describe 'Testing build_checkbox_component method' do
    it 'should test checkbox element with pl_value_id present' do
      @ticket_field = create_custom_field_ticket('checkbox', :checkbox)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'checkbox', false, '', '', false, false, 'pl_value')
      expect(response).to include('checkbox')
    end

    it 'should test checkbox element with field required true' do
      @ticket_field = create_custom_field_ticket('checkbox', :checkbox, required: true)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'checkbox', false, '1')
      expect(response).to include('checkbox')
    end

    it 'should test checkbox element with field_value 1' do
      @ticket_field = create_custom_field_ticket('checkbox', :checkbox)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'checkbox', false, '1')
      expect(response).to include('checkbox')
    end

    it 'should test checkbox element with field_value not 1' do
      @ticket_field = create_custom_field_ticket('checkbox', :checkbox)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'checkbox', false, '0')
      expect(response).to include('checkbox')
    end

    it 'should test checkbox element without pl_value_id' do
      @ticket_field = create_custom_field_ticket('checkbox', :checkbox)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'checkbox', false, '1')
      expect(response).to include('checkbox')
    end

    it 'should test checkbox element with field_value 0' do
      @ticket_field = create_custom_field_ticket('checkbox', :checkbox)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'checkbox', false, '0')
      expect(response).to include('checkbox')
    end

    it 'should test checkbox element with field_value nil' do
      @ticket_field = create_custom_field_ticket('checkbox', :checkbox)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'checkbox', false, nil)
      expect(response).to include('checkbox')
    end
  end

  describe 'Testing build_html_paragraph_component method' do
    it 'should test html paragraph element with field required true' do
      @ticket_field = create_custom_field_ticket('paragraph', :paragraph, required: true)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'html_paragraph', false)
      expect(response).to include('textarea')
    end

    it 'should test html paragraph element with field required false' do
      @ticket_field = create_custom_field_ticket('paragraph', :paragraph, required: false)
      response = helper.construct_schedule_ticket_component(nil, @schedule, 'helpdesk_ticket', @ticket_field, @ticket_field.label, 'html_paragraph', false)
      expect(response).to include('textarea')
    end
  end

  describe 'Testing determine_section_field_value method' do
    it 'should test with field is_default_field true' do
      @ticket_field = create_custom_field_ticket('text', :text)
      allow(@ticket_field).to receive(:is_default_field?).and_return(true)
      response = determine_section_field_value(@ticket_field, @ticket_field, { department_id: 1 }, nil)
      expect(response).to be_nil
    end

    it 'should test with ticket_hash custom_field present' do
      @ticket_field = create_custom_field_ticket('text', :text)
      allow(@ticket_field).to receive(:is_default_field?).and_return(false)
      response = determine_section_field_value(@ticket_field, @ticket_field, { custom_field: { "#{@ticket_field.field_name}" => 'test' } }, nil)
      expect(response).to eq('test')
    end

    it 'should test with ticket_hash custom_field not present' do
      @ticket_field = create_custom_field_ticket('text', :text)
      allow(@ticket_field).to receive(:is_default_field?).and_return(false)
      response = determine_section_field_value(@ticket_field, @ticket_field, { other_field: 'test' }, nil)
      expect(response).to be_nil
    end
  end

  describe 'Testing should_include_section_field method' do
    it 'should test with custom_content field type and visible_to_agents true' do
      @ticket_field = create_custom_field_ticket('text', :text)
      allow(@ticket_field).to receive(:field_type).and_return('custom_content')
      allow(@ticket_field).to receive(:field_options).and_return({ 'visible_to_agents' => true })
      response = should_include_section_field?(@ticket_field)
      expect(response).to be true
    end

    it 'should test with custom_content field type and visible_to_agents false' do
      @ticket_field = create_custom_field_ticket('text', :text)
      allow(@ticket_field).to receive(:field_type).and_return('custom_content')
      allow(@ticket_field).to receive(:field_options).and_return({ 'visible_to_agents' => false })
      response = should_include_section_field?(@ticket_field)
      expect(response).to be false
    end

    it 'should test with non-custom_content field type' do
      @ticket_field = create_custom_field_ticket('text', :text)
      allow(@ticket_field).to receive(:field_type).and_return('text')
      response = should_include_section_field?(@ticket_field)
      expect(response).to be true
    end

    it 'should test with field_options nil' do
      @ticket_field = create_custom_field_ticket('text', :text)
      allow(@ticket_field).to receive(:field_type).and_return('custom_content')
      allow(@ticket_field).to receive(:field_options).and_return(nil)
      response = should_include_section_field?(@ticket_field)
      expect(response).to be_nil
    end
  end

  describe 'Testing default_ticket_field method' do
    let(:schedule) { double('Schedule', handler: double('Handler', description_html: 'Test description')) }

    it 'should test default_department field type' do
      @ticket_field = Account.current.ticket_fields.where(field_type: :default_department).first
      response = default_ticket_field(@ticket_field, { department_id: 123 }, schedule)
      expect(response).to eq(123)
    end

    it 'should test default_description field type' do
      @ticket_field = Account.current.ticket_fields.where(field_type: :default_description).first
      response = default_ticket_field(@ticket_field, {}, schedule)
      expect(response).to eq('Test description')
    end

    it 'should test default_source field type' do
      @ticket_field = Account.current.ticket_fields.where(field_type: :default_source).first
      response = default_ticket_field(@ticket_field, {}, schedule)
      expect(response).to eq(TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal])
    end

    it 'should test default_ticket_type field type with ticket_type present' do
      @ticket_field = Account.current.ticket_fields.where(field_type: :default_ticket_type).first
      response = default_ticket_field(@ticket_field, { ticket_type: 'Problem' }, schedule)
      expect(response).to eq('Problem')
    end

    it 'should test default_ticket_type field type with ticket_type not present' do
      @ticket_field = Account.current.ticket_fields.where(field_type: :default_ticket_type).first
      response = default_ticket_field(@ticket_field, {}, schedule)
      expect(response).to eq('Incident')
    end

    it 'should test default_category field type' do
      @ticket_field, _child_field = create_ticket_nested_field
      response = default_ticket_field(@ticket_field, { "#{@ticket_field.field_name}" => 'Test Category' }, schedule)
      expect(response).to eq('Test Category')
    end

    it 'should test default_planned_start_date field type' do
      @ticket_field = Account.current.ticket_fields.where(field_type: :default_planned_start_date).first
      response = default_ticket_field(@ticket_field, { 'planned_start_date_date' => '2025-01-25', 'planned_end_date_date' => '2025-01-26' }, schedule)
      expect(response).to be_a(DateTime)
    end

    it 'should test default_planned_start_date field type with no date' do
      @ticket_field = Account.current.ticket_fields.where(field_type: :default_planned_start_date).first
      response = default_ticket_field(@ticket_field, {}, schedule)
      expect(response).to be_nil
    end

    it 'should test other field types' do
      @ticket_field = create_custom_field_ticket('text', :text)
      response = default_ticket_field(@ticket_field, { custom_field: 'test' }, schedule)
      expect(response).to be_nil
    end

    it 'should test other field types with ticket_data_hash present' do
      @ticket_field = create_custom_field_ticket('text', :text)
      response = default_ticket_field(@ticket_field, { @ticket_field.field_name => 'test_value' }, schedule)
      expect(response).to eq('test_value')
    end

    it 'should test other field types with ticket_data_hash nil' do
      @ticket_field = create_custom_field_ticket('text', :text)
      response = default_ticket_field(@ticket_field, nil, schedule)
      expect(response).to be_nil
    end
  end

  describe 'Testing handle_default_department_field method' do
    it 'should test with department_id present' do
      response = handle_default_department_field({ department_id: 123 })
      expect(response).to eq(123)
    end

    it 'should test with department_id not present' do
      response = handle_default_department_field({ other_field: 'test' })
      expect(response).to be_nil
    end

    it 'should test with ticket_data_hash nil' do
      response = handle_default_department_field(nil)
      expect(response).to be_nil
    end
  end

  describe 'Testing handle_default_ticket_type_field method' do
    it 'should test with ticket_type present' do
      response = handle_default_ticket_type_field({ ticket_type: 'Problem' })
      expect(response).to eq('Problem')
    end

    it 'should test with ticket_type not present' do
      response = handle_default_ticket_type_field({ other_field: 'test' })
      expect(response).to eq('Incident')
    end

    it 'should test with ticket_data_hash nil' do
      response = handle_default_ticket_type_field(nil)
      expect(response).to eq('Incident')
    end
  end

  describe 'Testing handle_default_category_field method' do
    it 'should test with ticket_data_hash present' do
      @ticket_field, _child_field = create_ticket_nested_field
      response = handle_default_category_field(@ticket_field, { category: 'Test Category' })
      expect(response).to be_a(Hash)
    end

    it 'should test with ticket_data_hash present and level 1 field' do
      @ticket_field, _child_field = create_ticket_nested_field
      allow(@ticket_field).to receive(:nested_levels).and_return([
        { level: 1, name: 'level1_field' },
        { level: 2, name: 'level2_field' }
      ])
      
      ticket_data = { 'level1_field' => 'Level 1 Value', 'level2_field' => 'Level 2 Value', "#{@ticket_field.field_name}" => 'Test Category' }
      
      response = handle_default_category_field(@ticket_field, ticket_data)
      
      expect(response).to be_a(Hash)
      expect(response[:item_val]).to eq('Level 1 Value')
      expect(response[:subcategory_val]).to eq('Level 2 Value')
      expect(response[:category_val]).to eq('Test Category')
    end

    it 'should test with only level 1 fields to ensure else branch coverage' do
      @ticket_field, _child_field = create_ticket_nested_field
      allow(@ticket_field).to receive(:nested_levels).and_return([
        { level: 1, name: 'level1_field' },
        { level: 1, name: 'level1_field2' }
      ])
      ticket_data = { 'level1_field' => 'Level 1 Value', 'level1_field2' => 'Level 1 Value 2', "#{@ticket_field.field_name}" => 'Test Category' }
      response = handle_default_category_field(@ticket_field, ticket_data)
      expect(response).to be_a(Hash)
      expect(response[:item_val]).to eq('Level 1 Value 2') # Last one wins
      expect(response[:subcategory_val]).to be_nil # No level 2 fields
      expect(response[:category_val]).to eq('Test Category')
    end

    it 'should test with ticket_data_hash nil' do
      @ticket_field, _child_field = create_ticket_nested_field
      response = handle_default_category_field(@ticket_field, nil)
      expect(response).to be_nil
    end
  end

  describe 'Testing handle_default_planned_date_field method' do
    it 'should test with date_value present' do
      @ticket_field = Account.current.ticket_fields.where(field_type: :default_planned_start_date).first
      response = handle_default_planned_date_field(@ticket_field, { 'planned_start_date_date' => '2025-01-25', 'planned_start_date_time' => '10:30' })
      expect(response).to be_a(DateTime)
    end

    it 'should test with date_value not present' do
      @ticket_field = Account.current.ticket_fields.where(field_type: :default_planned_start_date).first
      response = handle_default_planned_date_field(@ticket_field, { other_field: 'test' })
      expect(response).to be_nil
    end

    it 'should test with ticket_data_hash nil' do
      @ticket_field = Account.current.ticket_fields.where(field_type: :default_planned_start_date).first
      response = handle_default_planned_date_field(@ticket_field, nil)
      expect(response).to be_nil
    end
  end

  describe 'Testing custom_ticket_field method' do
    it 'should test nested_field field type' do
      @ticket_field, _child_field = create_ticket_nested_field
      response = custom_ticket_field(@ticket_field, { custom_field: { name: 'test' } })
      expect(response).to be_a(Hash)
    end

    it 'should test custom_date field type' do
      @ticket_field = create_custom_field_ticket('date', :date)
      response = custom_ticket_field(@ticket_field, { custom_field: { custom_date_date: '2025-01-25' } })
      expect(response).to be_nil
    end

    it 'should test other field types' do
      @ticket_field = create_custom_field_ticket('text', :text)
      response = custom_ticket_field(@ticket_field, { custom_field: { "#{@ticket_field.field_name}" => 'test' } })
      expect(response).to eq('test')
    end

    it 'should test other field types with all_lookup_field false' do
      @ticket_field = create_custom_field_ticket('text', :text)
      allow(@ticket_field).to receive(:all_lookup_field?).and_return(false)
      response = custom_ticket_field(@ticket_field, { custom_field: { "#{@ticket_field.field_name}" => 'test' } })
      expect(response).to eq('test')
    end

    it 'should test other field types with all_lookup_field true' do
      @ticket_field = create_custom_field_ticket('text', :text)
      allow(@ticket_field).to receive(:all_lookup_field?).and_return(true)
      allow(@ticket_field).to receive(:multi_lookup_field?).and_return(false)
      allow(LookupFields::ViewHandler).to receive(:get_datasource_value).and_return('lookup_value')
      response = custom_ticket_field(@ticket_field, { custom_field: { "#{@ticket_field.field_name}" => 'test' } })
      expect(response).to eq({:id => "test", :value => "lookup_value"})
    end
  end

  describe 'Testing handle_custom_nested_field method' do
    it 'should test nested field processing' do
      @ticket_field, _child_field = create_ticket_nested_field
      response = handle_custom_nested_field(@ticket_field, { custom_field: { name: 'test' } })
      expect(response).to be_a(Hash)
    end

    it 'should test nested field processing with level 1 fields to cover else branch' do
      @ticket_field, _child_field = create_ticket_nested_field
      allow(@ticket_field).to receive(:nested_levels).and_return([
        { level: 1, name: 'level1_field' },
        { level: 1, name: 'level1_field2' }
      ])
      ticket_data = { custom_field: { 'level1_field' => 'Level 1 Value', 'level1_field2' => 'Level 1 Value 2', "#{@ticket_field.field_name}" => 'Test Category' } }
      response = handle_custom_nested_field(@ticket_field, ticket_data)
      expect(response).to be_a(Hash)
      expect(response[:item_val]).to eq('Level 1 Value 2') # Last one wins
      expect(response[:subcategory_val]).to be_nil # No level 2 fields
      expect(response[:category_val]).to eq('Test Category')
    end
  end

  describe 'Testing handle_custom_date_field method' do
    it 'should test with date_value present and date_only true' do
      @ticket_field = create_custom_field_ticket('date', :date, date_only: true)
      response = handle_custom_date_field(@ticket_field, { custom_field: { "#{@ticket_field.field_name}_date" => '2025-01-25' } })
      expect(response).to be_a(Date)
    end

    it 'should test with date_value present and date_only false' do
      @ticket_field = create_custom_field_ticket('date', :date, date_only: false)
      response = handle_custom_date_field(@ticket_field, { custom_field: { "#{@ticket_field.field_name}_date" => '2025-01-25', "#{@ticket_field.field_name}_time" => '10:30' } })
      expect(response).to be_a(DateTime)
    end

    it 'should test with date_value present and date_only false' do
      @ticket_field = create_custom_field_ticket('date', :date, date_only: false)
      response = handle_custom_date_field(@ticket_field, { custom_field: { "#{@ticket_field.field_name}_date" => '2025-01-25', "#{@ticket_field.field_name}_time" => '10:30' } })
      expect(response).to be_a(DateTime)
    end

    it 'should test with date_value not present' do
      @ticket_field = create_custom_field_ticket('date', :date)
      response = handle_custom_date_field(@ticket_field, { custom_field: { other_field: 'test' } })
      expect(response).to be_nil
    end

    it 'should test with date_value present and date_only false ensuring else branch is covered' do
      @ticket_field = create_custom_field_ticket('date', :date, date_only: false)
      response = handle_custom_date_field(@ticket_field, { custom_field: { "#{@ticket_field.field_name}_date" => '2025-01-25', "#{@ticket_field.field_name}_time" => '14:45' } })
      expect(response).to be_a(DateTime)
      expect(response.strftime('%Y-%m-%d %H:%M')).to eq('2025-01-25 14:45')
    end
  end

  describe 'Testing handle_custom_default_field method' do
    it 'should test with all_lookup_field true' do
      @ticket_field = create_custom_field_ticket('text', :text)
      allow(@ticket_field).to receive(:all_lookup_field?).and_return(true)
      response = handle_custom_default_field(@ticket_field, { custom_field: { name: 'test' } })
      expect(response).to be_nil
    end

    it 'should test with all_lookup_field false' do
      @ticket_field = create_custom_field_ticket('text', :text)
      allow(@ticket_field).to receive(:all_lookup_field?).and_return(false)
      response = handle_custom_default_field(@ticket_field, { custom_field: { "#{@ticket_field.field_name}" => 'test' } })
      expect(response).to eq('test')
    end

    it 'should test with all_lookup_field true' do
      @ticket_field = create_custom_field_ticket('text', :text)
      allow(@ticket_field).to receive(:all_lookup_field?).and_return(true)
      allow(@ticket_field).to receive(:multi_lookup_field?).and_return(false)
      allow(@ticket_field).to receive(:field_name).and_return('test_field')
      # Test the method directly to avoid complex internal logic
      response = helper.send(:handle_custom_default_field, @ticket_field, { custom_field: { 'test_field' => 'test' } })
      # Since lookup_field_values is mocked to return 'test_value', we expect that
      expect(response).to eq('test_value')
    end

    it 'should test with all_lookup_field true ensuring then branch is covered' do
      @ticket_field = create_custom_field_ticket('text', :text)
      allow(@ticket_field).to receive(:all_lookup_field?).and_return(true)
      allow(@ticket_field).to receive(:multi_lookup_field?).and_return(false)
      allow(@ticket_field).to receive(:field_name).and_return('test_field')
      allow(helper).to receive(:lookup_field_values).and_return('lookup_result')
      
      response = helper.send(:handle_custom_default_field, @ticket_field, { custom_field: { 'test_field' => 'test_value' } })
      expect(response).to eq('lookup_result')
      expect(helper).to have_received(:lookup_field_values).once
    end
  end

  describe 'Testing handle_custom_lookup_field method' do
    it 'should test the split branch without triggering lookup_field_values' do
      @ticket_field = create_custom_field_ticket('text', :text)
      allow(@ticket_field).to receive(:multi_lookup_field?).and_return(true)
      allow(@ticket_field).to receive(:field_name).and_return(:name)
      
      ticket_data = { custom_field: { name: '' } }
      response = handle_custom_lookup_field(@ticket_field, ticket_data)
      
      expect(response).to be_nil
    end

    it 'should test with multi_lookup_field false and data present' do
      @ticket_field = create_custom_field_ticket('text', :text)
      allow(@ticket_field).to receive(:multi_lookup_field?).and_return(false)
      response = handle_custom_lookup_field(@ticket_field, { custom_field: { name: 'test' } })
      expect(response).to be_nil
    end

    it 'should test with data not present' do
      @ticket_field = create_custom_field_ticket('text', :text)
      allow(@ticket_field).to receive(:multi_lookup_field?).and_return(false)
      response = handle_custom_lookup_field(@ticket_field, { custom_field: { other_field: 'test' } })
      expect(response).to be_nil
    end

    it 'should test with data empty' do
      @ticket_field = create_custom_field_ticket('text', :text)
      allow(@ticket_field).to receive(:multi_lookup_field?).and_return(false)
      response = handle_custom_lookup_field(@ticket_field, { custom_field: { name: '' } })
      expect(response).to be_nil
    end
  end

  describe 'Testing ci_fields method' do
    before(:each) do
      @schedule = double('Schedule', handler_data: { helpdesk_ticket: { cmdb_requests_attributes: { item_ids: '1,2,3' } } })
      allow(helper).to receive(:@schedule).and_return(@schedule)
    end

    it 'should test ci_fields with handler_data present' do
      response = helper.__send__(:ci_fields)
      expect(response).to include('add_ci')
    end

    it 'should test ci_fields with handler_data nil' do
      allow(@schedule).to receive(:handler_data).and_return(nil)
      response = helper.__send__(:ci_fields)
      expect(response).to include('add_ci')
    end
  end

  describe 'Testing element_builder_for_dom_type method' do
    it 'should raise error for unknown dom_type' do
      expect { element_builder_for_dom_type('unknown_type') }.to raise_error(ArgumentError, 'Unknown dom_type: unknown_type')
    end
  end

  describe 'Testing construct_lookup_field method for ITSM account' do
    before(:each) do
      @ticket_field = create_custom_field_ticket('text', :text)
      allow(@ticket_field).to receive(:data_source).and_return(2)
      allow(@ticket_field).to receive(:name).and_return('test_field')
      allow(@ticket_field).to receive(:dom_type).and_return('text')
      allow(@ticket_field).to receive(:data_source_label).and_return('test_source')
      allow(@ticket_field).to receive(:lookup_condition_fields).and_return([])
      allow(@ticket_field).to receive(:bo_lookup?).and_return(false)
      allow(helper).to receive(:@ticket).and_return(nil)
      allow(@ticket_field).to receive(:placeholder).and_return('Test placeholder')
      allow(helper).to receive(:@item).and_return(nil)
    end

    it 'should test construct_lookup_field with location lookup' do
      allow(@ticket_field).to receive(:data_source).and_return(1)
      response = helper.construct_lookup_field(@ticket_field, 'test_obj', 'test_field', 'test_class', { id: 123 }, false, nil, false)
      expect(response).to include('select')
    end
  end

  describe 'Testing construct_lookup_field method for MSP account', account_mode: :msp do
    before(:each) do
      @ticket_field = create_custom_field_ticket('text', :text)
      allow(@ticket_field).to receive(:data_source).and_return(2)
      allow(@ticket_field).to receive(:name).and_return('test_field')
      allow(@ticket_field).to receive(:dom_type).and_return('text')
      allow(@ticket_field).to receive(:data_source_label).and_return('test_source')
      allow(@ticket_field).to receive(:lookup_condition_fields).and_return([])
      allow(@ticket_field).to receive(:bo_lookup?).and_return(false)
      allow(helper).to receive(:@ticket).and_return(nil)
      allow(@ticket_field).to receive(:placeholder).and_return('Test placeholder')
      allow(helper).to receive(:@item).and_return(nil)
    end

    it 'should test construct_lookup_field with non-location lookup' do
      allow(@ticket_field).to receive(:data_source).and_return(1)
      response = helper.construct_lookup_field(@ticket_field, 'test_obj', 'test_field', 'test_class', { id: 123 }, false, nil, false)
      expect(response).to include('input')
    end

    it 'should test construct_lookup_field with multiple selection' do
      allow(@ticket_field).to receive(:data_source).and_return(1)
      response = helper.construct_lookup_field(@ticket_field, 'test_obj', 'test_field', 'test_class', [{ id: 123 }, { id: 456 }], true, nil, false)
      expect(response).to include('input')
    end

    it 'should test construct_lookup_field with workspace scoped' do
      allow(@ticket_field).to receive(:data_source).and_return(1)
      response = helper.construct_lookup_field(@ticket_field, 'test_obj', 'test_field', 'test_class', { id: 123 }, false, 123, true)
      expect(response).to include('input')
    end

    it 'should test construct_lookup_field with unknown field type (returns nil for module_name)' do
      # Create a field that is neither Itil::ChangeField nor Helpdesk::TicketField
      unknown_field = double('UnknownField')
      allow(unknown_field).to receive(:data_source).and_return(1)
      allow(unknown_field).to receive(:name).and_return('unknown_field')
      allow(unknown_field).to receive(:dom_type).and_return('text')
      allow(unknown_field).to receive(:data_source_label).and_return('unknown_source')
      allow(unknown_field).to receive(:lookup_condition_fields).and_return([])
      allow(unknown_field).to receive(:bo_lookup?).and_return(false)
      allow(unknown_field).to receive(:placeholder).and_return('Unknown placeholder')
      
      response = helper.construct_lookup_field(unknown_field, 'test_obj', 'unknown_field', 'test_class', { id: 123 }, false, nil, false)
      expect(response).to include('input')
    end

    it 'should test construct_lookup_field with field that is neither ChangeField nor TicketField' do
      unknown_field = create_contact_field(cf_params(field_type: 'custom_text', label: 'Test Contact Field', editable_in_signup: 'true'))
      allow(unknown_field).to receive(:data_source).and_return(1)
      allow(unknown_field).to receive(:name).and_return('unknown_field')
      allow(unknown_field).to receive(:dom_type).and_return('text')
      allow(unknown_field).to receive(:data_source_label).and_return('unknown_source')
      allow(unknown_field).to receive(:lookup_condition_fields).and_return([])
      allow(unknown_field).to receive(:bo_lookup?).and_return(false)
      allow(unknown_field).to receive(:placeholder).and_return('Unknown placeholder')
      response = helper.construct_lookup_field(unknown_field, 'test_obj', 'unknown_field', 'test_class', { id: 123 }, false, nil, false)
      expect(response).to include('input')
    end
  end
end
# rubocop:enable all
