# frozen_string_literal: true
require_relative '../../spec_helper'

module Csat
  RSpec.describe FilterContacts, type: :model do
    include GroupHelper
    include Itil::RequesterGroupHelper
    include DepartmentsTestHelper
    include ContactFieldsHelper
    let(:scheduled_survey_trigger) { FactoryBot.create(:csat_scheduled_trigger) }
    let(:filter_contacts) { described_class.new(scheduled_survey_trigger) }

    let(:group) { create_group(@account) }

    before(:each) do
      @agent.make_current
    end

    describe '# initialize' do
      it 'initializes with params and sets filter trigger' do
        expect(filter_contacts.survey_trigger).to eq(scheduled_survey_trigger)
      end
    end

    describe '# filter_records' do
      it 'should verify scoper with users data' do
        scheduled_survey_trigger.config = { 'condition_data': {} }
        scheduled_survey_trigger.audience = 'users'
        scheduled_survey_trigger.save
        result = filter_contacts.filter_records
        expect(result.length).to be_eql(current_account.users.length)
      end

      it 'should verify users data filters with agent group_ids' do
        scheduled_survey_trigger.config = {
          'condition_data': {
            'any': [
              { 'name': 'group_ids', 'operator': 'includes', 'value': [group.id] }
            ]
          }
        }
        scheduled_survey_trigger.audience = 'agents'
        scheduled_survey_trigger.save
        group_agent = add_test_agent(@account)
        group_agent.group_ids = [group.id]
        group_agent.save
        add_test_agent(@account)
        result = filter_contacts.filter_records
        expect(result.length).to be_eql(1)
        expect(result[0].id).to eql(group_agent.id)
      end

      it 'should verify users data filters with requester group_ids' do
        group_requester = add_new_user(@account)
        requester_group = add_manual_requester_group(@account, requester_id: ([group_requester.id]))
        add_new_user(@account)
        scheduled_survey_trigger.config = {
          'condition_data': {
            'all': [
              { 'name': 'group_ids', 'operator': 'includes', 'value': [requester_group.id] }
            ]
          }
        }
        scheduled_survey_trigger.audience = 'requesters'
        scheduled_survey_trigger.save
        result = filter_contacts.filter_records
        expect(result.length).to be_eql(1)
        expect(result[0].id).to eql(group_requester.id)
      end

      it 'should verify users data filters with agent group_ids includes operator using all condition' do
        group_agent = add_test_agent(@account)
        group_agent.group_ids = [group.id]
        group_agent.save
        add_test_agent(@account)
        scheduled_survey_trigger.config = {
          'condition_data': {
            'all': [
              { 'name': 'group_ids', 'operator': 'includes', 'value': [group.id] }
            ]
          }
        }
        scheduled_survey_trigger.audience = 'agents'
        scheduled_survey_trigger.save
        result = filter_contacts.filter_records
        expect(result.length).to be_eql(1)
        expect(result[0].id).to eql(group_agent.id)
      end

      it 'should verify users data filters with requester group_ids includes operator using any condition' do
        group_requester = add_new_user(@account)
        requester_group = add_manual_requester_group(@account, requester_id: ([group_requester.id]))
        add_new_user(@account)
        scheduled_survey_trigger.config = {
          'condition_data': {
            'any': [
              { 'name': 'group_ids', 'operator': 'includes', 'value': [requester_group.id] }
            ]
          }
        }
        scheduled_survey_trigger.audience = 'requesters'
        scheduled_survey_trigger.save
        result = filter_contacts.filter_records
        expect(result.length).to be_eql(1)
        expect(result[0].id).to eql(group_requester.id)
      end

      it 'should verify users data filters with agent group_ids does_not_include operator using all condition' do
        group_agent = add_test_agent(@account)
        group_agent.group_ids = [group.id]
        group_agent.save
        non_group_agent = add_test_agent(@account)
        scheduled_survey_trigger.config = {
          'condition_data': {
            'all': [
              { 'name': 'group_ids', 'operator': 'does_not_include', 'value': [group.id] }
            ]
          }
        }
        scheduled_survey_trigger.audience = 'agents'
        scheduled_survey_trigger.save
        result = filter_contacts.filter_records
        expect(result.map(&:id)).not_to include(group_agent.id)
        expect(result.map(&:id)).to include(non_group_agent.id)
      end

      it 'should verify users data filters with agent group_ids does_not_include operator using any condition' do
        group_agent = add_test_agent(@account)
        group_agent.group_ids = [group.id]
        group_agent.save
        non_group_agent = add_test_agent(@account)
        scheduled_survey_trigger.config = {
          'condition_data': {
            'any': [
              { 'name': 'group_ids', 'operator': 'does_not_include', 'value': [group.id] }
            ]
          }
        }
        scheduled_survey_trigger.audience = 'agents'
        scheduled_survey_trigger.save
        result = filter_contacts.filter_records
        expect(result.map(&:id)).not_to include(group_agent.id)
        expect(result.map(&:id)).to include(non_group_agent.id)
      end

      it 'should verify users data filters with requester group_ids does_not_include operator using all condition' do
        group_requester = add_new_user(@account)
        requester_group = add_manual_requester_group(@account, requester_id: ([group_requester.id]))
        non_group_requester = add_new_user(@account)
        scheduled_survey_trigger.config = {
          'condition_data': {
            'all': [
              { 'name': 'group_ids', 'operator': 'does_not_include', 'value': [requester_group.id] }
            ]
          }
        }
        scheduled_survey_trigger.audience = 'requesters'
        scheduled_survey_trigger.save
        result = filter_contacts.filter_records
        expect(result.map(&:id)).not_to include(group_requester.id)
        expect(result.map(&:id)).to include(non_group_requester.id)
      end

      it 'should verify users data filters with requester group_ids does_not_include operator using any condition' do
        group_requester = add_new_user(@account)
        requester_group = add_manual_requester_group(@account, requester_id: ([group_requester.id]))
        non_group_requester = add_new_user(@account)
        scheduled_survey_trigger.config = {
          'condition_data': {
            'any': [
              { 'name': 'group_ids', 'operator': 'does_not_include', 'value': [requester_group.id] }
            ]
          }
        }
        scheduled_survey_trigger.audience = 'requesters'
        scheduled_survey_trigger.save
        result = filter_contacts.filter_records
        expect(result.map(&:id)).not_to include(group_requester.id)
        expect(result.map(&:id)).to include(non_group_requester.id)
      end

      it 'should verify users data filters with agent group_ids includes and does_not_include operators using all condition' do
        group1 = create_group(@account)
        group2 = create_group(@account)
        agent_in_group1 = add_test_agent(@account)
        agent_in_group1.group_ids = [group1.id]
        agent_in_group1.save
        agent_in_both_groups = add_test_agent(@account)
        agent_in_both_groups.group_ids = [group1.id, group2.id]
        agent_in_both_groups.save
        agent_in_group2 = add_test_agent(@account)
        agent_in_group2.group_ids = [group2.id]
        agent_in_group2.save
        scheduled_survey_trigger.config = {
          'condition_data': {
            'all': [
              { 'name': 'group_ids', 'operator': 'includes', 'value': [group1.id] },
              { 'name': 'group_ids', 'operator': 'does_not_include', 'value': [group2.id] }
            ]
          }
        }
        scheduled_survey_trigger.audience = 'agents'
        scheduled_survey_trigger.save
        result = filter_contacts.filter_records
        expect(result.map(&:id)).to include(agent_in_group1.id)
        expect(result.map(&:id)).not_to include(agent_in_both_groups.id)
        expect(result.map(&:id)).not_to include(agent_in_group2.id)
      end

      it 'should verify users data filters with agent group_ids includes and does_not_include operators using any condition' do
        group1 = create_group(@account)
        group2 = create_group(@account)
        agent_in_group1 = add_test_agent(@account)
        agent_in_group1.group_ids = [group1.id]
        agent_in_group1.save
        agent_in_group2 = add_test_agent(@account)
        agent_in_group2.group_ids = [group2.id]
        agent_in_group2.save
        agent_no_group = add_test_agent(@account)
        scheduled_survey_trigger.config = {
          'condition_data': {
            'any': [
              { 'name': 'group_ids', 'operator': 'includes', 'value': [group1.id] },
              { 'name': 'group_ids', 'operator': 'does_not_include', 'value': [group2.id] }
            ]
          }
        }
        scheduled_survey_trigger.audience = 'agents'
        scheduled_survey_trigger.save
        result = filter_contacts.filter_records
        expect(result.map(&:id)).to include(agent_in_group1.id)
        expect(result.map(&:id)).not_to include(agent_in_group2.id)
        expect(result.map(&:id)).to include(agent_no_group.id)
      end

      it 'should verify users data filters with requester group_ids includes and does_not_include operators using all condition' do
        requester1 = add_new_user(@account)
        requester_group1 = add_manual_requester_group(@account, requester_id: ([requester1.id]))
        requester2 = add_new_user(@account)
        requester_group2 = add_manual_requester_group(@account, requester_id: ([requester2.id]))
        requester_in_both = add_new_user(@account)
        requester_group1.requester_ids = requester_group1.requester_ids + [requester_in_both.id]
        requester_group1.save
        requester_group2.requester_ids = requester_group2.requester_ids + [requester_in_both.id]
        requester_group2.save
        scheduled_survey_trigger.config = {
          'condition_data': {
            'all': [
              { 'name': 'group_ids', 'operator': 'includes', 'value': [requester_group1.id] },
              { 'name': 'group_ids', 'operator': 'does_not_include', 'value': [requester_group2.id] }
            ]
          }
        }
        scheduled_survey_trigger.audience = 'requesters'
        scheduled_survey_trigger.save
        result = filter_contacts.filter_records
        expect(result.map(&:id)).to include(requester1.id)
        expect(result.map(&:id)).not_to include(requester_in_both.id)
        expect(result.map(&:id)).not_to include(requester2.id)
      end

      it 'should verify users data filters with requester group_ids includes and does_not_include operators using any condition' do
        requester1 = add_new_user(@account)
        requester_group1 = add_manual_requester_group(@account, requester_id: ([requester1.id]))
        requester2 = add_new_user(@account)
        requester_group2 = add_manual_requester_group(@account, requester_id: ([requester2.id]))
        requester_no_group = add_new_user(@account)
        scheduled_survey_trigger.config = {
          'condition_data': {
            'any': [
              { 'name': 'group_ids', 'operator': 'includes', 'value': [requester_group1.id] },
              { 'name': 'group_ids', 'operator': 'does_not_include', 'value': [requester_group2.id] }
            ]
          }
        }
        scheduled_survey_trigger.audience = 'requesters'
        scheduled_survey_trigger.save
        result = filter_contacts.filter_records
        expect(result.map(&:id)).to include(requester1.id)
        expect(result.map(&:id)).not_to include(requester2.id)
        expect(result.map(&:id)).to include(requester_no_group.id)
      end

      it 'should verify users data filters with requester department ids' do
        department = create_department
        requester = add_new_user(@account, department_users_attributes: ({ department_id: department.id }))
        scheduled_survey_trigger.config = {
          'condition_data': {
            'all': [
              { 'name': 'department_ids', 'operator': 'includes', 'value': [{ 'id': department.id, 'value': department.name }] }
            ]
          }
        }
        scheduled_survey_trigger.audience = 'requesters'
        scheduled_survey_trigger.save
        result = filter_contacts.filter_records
        expect(result.length).to be_eql(1)
        expect(result[0]).to eql(requester.id)
      end

      it 'should verify users data filters with agents department ids is empty' do
        scheduled_survey_trigger.config = {
          'condition_data': {
            'all': [
              { 'name': 'department_ids', 'operator': 'is_empty' }
            ]
          }
        }
        scheduled_survey_trigger.audience = 'agents'
        scheduled_survey_trigger.save
        result = filter_contacts.filter_records
        expect(result.length).to be_eql(@account.agents.length)
      end

      it 'should verify users data filters with default field params' do
        requester = add_new_user(@account)
        requester.job_title = 'Manager'
        requester.save
        requester_group = add_manual_requester_group(@account, requester_id: ([requester.id]))
        add_new_user(@account)
        scheduled_survey_trigger.config = {
          'condition_data': {
            'all': [
              { 'name': 'group_ids', 'operator': 'includes', 'value': [requester_group.id] },
              { 'name': 'first_name', 'operator': 'is', 'value': requester.first_name },
              { 'name': 'last_name', 'operator': 'is_not', 'value': Faker::Name.first_name[0, 10] },
              { 'name': 'job_title', 'operator': 'contains', 'value': 'Manager' },
              { 'name': 'email', 'operator': 'does_not_contain', 'value': Faker::Internet.email },
              { 'name': 'phone', 'operator': 'starts_with', 'value': requester.phone.first(3) },
              { 'name': 'mobile', 'operator': 'ends_with', 'value': requester.mobile.last(3) },
              { 'name': 'time_zone', 'operator': 'is_not_empty' },
              { 'name': 'time_format', 'operator': 'is', 'value': requester.time_format },
              { 'name': 'vip_user', 'operator': 'is', 'value': 'not_selected' },
              { 'name': 'change_department_head', 'operator': 'is', 'value': 'not_selected' },
              { 'name': 'department_head', 'operator': 'is', 'value': 'not_selected' }
            ]
          }
        }
        scheduled_survey_trigger.audience = 'requesters'
        scheduled_survey_trigger.save
        result = filter_contacts.filter_records
        expect(result.length).to be_eql(1)
        expect(result[0]).to eql(requester.id)
      end

      it 'should verify users data filters with workspace param' do
        scheduled_survey_trigger.config = {
          'condition_data': {
            'all': [
              { 'name': 'workspace_ids', 'operator': 'includes', 'value': [@primary_workspace.display_id] }
            ]
          }
        }
        scheduled_survey_trigger.audience = 'agents'
        scheduled_survey_trigger.save
        result = filter_contacts.filter_records
        expect(result.length).to be > 0
        user = User.find(result[0])
        expect(user.workspace_ids.include?(@primary_workspace.display_id)).to be_truthy
      end

      it 'should verify users data filters with reporting manager empty' do
        scheduled_survey_trigger.config = {
          'condition_data': {
            'all': [
              { 'name': 'reporting_manager_id', 'operator': 'is_empty' }
            ]
          }
        }
        scheduled_survey_trigger.audience = 'agents'
        scheduled_survey_trigger.save
        result = filter_contacts.filter_records
        expect(result.length).to be_eql(@account.agents.length)
      end

      it "should verify users data filters with reporting manager operator 'is'" do
        agent = add_test_agent(@account)
        agent.reporting_manager_id = @agent.id
        agent.save!
        scheduled_survey_trigger.config = {
          'condition_data': {
            'all': [
              { 'name': 'reporting_manager_id', 'operator': 'is', value: { 'id' => @agent.id, 'value' => @agent.name } }
            ]
          }
        }
        scheduled_survey_trigger.audience = 'agents'
        scheduled_survey_trigger.save
        result = filter_contacts.filter_records
        expect(result.length).to be_eql(1)
      end

      it 'should verify users data filters with reporting manager operator includes' do
        agent = add_test_agent(@account)
        agent.reporting_manager_id = @agent.id
        agent.save!
        scheduled_survey_trigger.config = {
          'condition_data': {
            'all': [
              { 'name': 'reporting_manager_id', 'operator': 'includes', value: [{ 'id' => @agent.id, 'value' => @agent.name }] }
            ]
          }
        }
        scheduled_survey_trigger.audience = 'agents'
        scheduled_survey_trigger.save
        result = filter_contacts.filter_records
        expect(result.length).to be_eql(1)
      end

      it 'should verify user data filters with custom field params' do
        create_custom_contact_fields
        agent = add_test_agent(@account)
        scheduled_survey_trigger.config = {
          'condition_data': {
            'all': [
              { 'name': 'cf_trigger_custom_text', 'operator': 'is', 'value': 'support' },
              { 'name': 'cf_trigger_custom_paragraph', 'operator': 'is_not', 'value': 'man' },
              { 'name': 'cf_trigger_custom_checkbox', 'operator': 'is', 'value': 'selected' },
              { 'name': 'cf_trigger_custom_dropdown', 'operator': 'includes', 'value': ['choice2'] },
              { 'name': 'cf_trigger_custom_phone', 'operator': 'starts_with', 'value': '12' },
              { 'name': 'cf_trigger_custom_url', 'operator': 'contains', 'value': 'google' },
              { 'name': 'cf_trigger_custom_number', 'operator': 'is', 'value': '12' }
            ]
          }
        }
        scheduled_survey_trigger.audience = 'agents'
        scheduled_survey_trigger.save
        agent.cf_trigger_custom_text = 'support'
        agent.cf_trigger_custom_checkbox = true
        agent.cf_trigger_custom_number = '12'
        agent.cf_trigger_custom_paragraph = 'test'
        agent.cf_trigger_custom_phone = '123456789'
        agent.cf_trigger_custom_url = "http://www.google.com"
        agent.cf_trigger_custom_dropdown = "choice2"
        agent.save
        result = filter_contacts.filter_records
        expect(result.length).to be_eql(1)
        expect(result[0]).to eql(agent.id)
      ensure
        clear_custom_contact_fields
      end

      it 'should verify user data filters with custom invalid field params' do
        add_test_agent(@account)
        scheduled_survey_trigger.config = {
          'condition_data': {
            'all': [
              { 'name': "cf_#{Time.now.to_i}", 'operator': 'is', 'value': 'support' }
            ]
          }
        }
        scheduled_survey_trigger.audience = 'agents'
        scheduled_survey_trigger.save
        result = filter_contacts.filter_records
        expect(result.length).to be_eql(@account.agents.length)
      end

      it 'should return only active contacts when itsm_csat_filter_contacts feature flag is enabled' do
        allow_any_instance_of(Account).to receive(:itsm_csat_filter_contacts?).and_return(true)
        active_requester = add_new_user(@account)
        inactive_requester = add_new_user(@account)
        inactive_requester.update!(active: false)
        scheduled_survey_trigger.config = { 'condition_data': {} }
        scheduled_survey_trigger.audience = 'requesters'
        scheduled_survey_trigger.save
        result = filter_contacts.filter_records
        expect(result).to include(active_requester)
        expect(result).not_to include(inactive_requester)
      end
    end

    private

    def create_custom_contact_fields
      @custom_text = create_contact_field(cf_params( field_type: 'custom_text', label: 'trigger_custom_text'))
      @custom_checkbox = create_contact_field(cf_params( field_type: 'custom_checkbox', label: 'trigger_custom_checkbox'))
      @custom_number = create_contact_field(cf_params( field_type: 'custom_number', label: 'trigger_custom_number'))
      @custom_paragraph = create_contact_field(cf_params( field_type: 'custom_paragraph', label: 'trigger_custom_paragraph'))
      @custom_phone_number = create_contact_field(cf_params( field_type: 'custom_phone_number', label: 'trigger_custom_phone'))
      @custom_url = create_contact_field(cf_params( field_type: 'custom_url', label: 'trigger_custom_url'))
      @custom_dropdown = create_contact_field(cf_params({ field_type: 'custom_dropdown', label: 'trigger_custom_dropdown', custom_field_choices_attributes:
                                               [ { 'value': 'choice1', 'position': 1, '_destroy': 0 },
                                                 { 'value': 'choice2', 'position': 2, '_destroy': 0 },
                                                 { 'value': 'choice3', 'position': 3, '_destroy': 0 },
                                                 { 'value': 'choice4', 'position': 4, '_destroy': 0 }] }))
      @account.contact_form.clear_contact_fields_cache
    end

    def clear_custom_contact_fields
      @custom_text.destroy
      @custom_checkbox.destroy
      @custom_number.destroy
      @custom_paragraph.destroy
      @custom_phone_number.destroy
      @custom_url.destroy
      @custom_dropdown.destroy
      @account.contact_form.clear_contact_fields_cache
    end
  end
end
