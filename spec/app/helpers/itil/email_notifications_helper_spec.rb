# frozen_string_literal: true

require 'rails_helper'
require 'app/helpers/itil/expected_placeholders.rb'

RSpec.describe Itil::EmailNotificationsHelper, type: :helper do
  include ::Itil::AdminHelper
  include(Itil::ChangeHelper)
  setup :activate_authlogic

  before { @agent.make_current }
  describe '#journey_place_holders' do
    before(:each) do
      @account.reload
      allow(helper).to(receive(:current_account).and_return(@account))
      login_admin
      @agent.make_current
    end

    it 'returns journey place holders for stakeholder notification' do
      # Use real EmailNotification so journey_approval_notification? is not mocked (stakeholder but not approval).
      notification = Itil::EmailNotification.new(notification_type: Itil::EmailNotificationConstants::JRN_TASK_STATUS_CHANGED)
      helper.instance_variable_set(:@email_notification, notification)
      placeholders = helper.journey_place_holders
      expect(placeholders).to(eq(ExpectedPlaceholders::JOURNEY_TASK_STAKEHOLDER_NOTIFICATION_PLACEHOLDERS))
    end

    it 'returns journey place holders for requester notification' do
      email_notification_mock = double('EmailNotification')
      allow(email_notification_mock).to(receive(:stakeholder_notification?).and_return(false))
      allow(email_notification_mock).to(receive(:requester_notification).and_return(true))
      helper.instance_variable_set(:@email_notification, email_notification_mock)
      placeholders = helper.journey_place_holders
      expect(placeholders).to(eq(ExpectedPlaceholders::JOURNEY_REQUESTER_NOTIFICATION_PLACEHOLDERS))
    end

    it 'returns journey place holders for agent notification' do
      email_notification_mock = double('EmailNotification')
      allow(email_notification_mock).to(receive(:stakeholder_notification?).and_return(false))
      allow(email_notification_mock).to(receive(:requester_notification).and_return(false))
      allow(email_notification_mock).to(receive(:agent_notification).and_return(true))
      helper.instance_variable_set(:@email_notification, email_notification_mock)
      placeholders = helper.journey_place_holders
      expect(placeholders).to(eq(ExpectedPlaceholders::JOURNEY_OWNER_NOTIFICATION_PLACEHOLDERS))
    end

    it 'returns journey place holders for journey approval (stakeholder) notification' do
      # Use real EmailNotification so journey_approval_notification? is not mocked (JRN_ACTIVITY_APPROVAL => both stakeholder and approval).
      notification = Itil::EmailNotification.new(notification_type: Itil::EmailNotificationConstants::JRN_ACTIVITY_APPROVAL)
      helper.instance_variable_set(:@email_notification, notification)
      placeholders = helper.journey_place_holders
      expect(placeholders).to have_key(:approval)
      expect(placeholders[:approval]).to eq(helper.journey_approval_placeholders[:approval])
      expect(placeholders).to have_key(:requester)
      expect(placeholders).to have_key(:requested_for)
      expect(placeholders).to have_key(:helpdesk)
      approval_placeholder_keys = placeholders[:approval].map { |p| p[3] }
      expect(approval_placeholder_keys).to include('approval_url', 'approval_portal_url', 'approval_comments', 'last_approver_name', 'approval_group_name', 'approval_group_status')
    end
  end

  describe '#journey_approval_placeholders' do
    before do
      allow(I18n).to receive(:t).and_return('translated_text')
    end

    it 'returns a hash with :approval key containing approval and task.journey placeholders' do
      result = helper.journey_approval_placeholders
      expect(result).to be_a(Hash)
      expect(result).to have_key(:approval)
      expect(result[:approval]).to be_an(Array)
    end

    it 'includes the six approval placeholders with correct placeholder strings and keys' do
      result = helper.journey_approval_placeholders
      approval = result[:approval]
      placeholder_strings = approval.map { |p| p[0] }
      keys = approval.map { |p| p[3] }
      expect(placeholder_strings).to include('{{approval.url}}', '{{approval.portal_url}}', '{{approval.comments}}',
                                             '{{approval.last_approver_name}}', '{{approval.approval_group_name}}', '{{approval.approval_group_status}}')
      expect(keys).to include('approval_url', 'approval_portal_url', 'approval_comments', 'last_approver_name', 'approval_group_name', 'approval_group_status')
    end

    it 'includes task.journey parent placeholders in :approval' do
      result = helper.journey_approval_placeholders
      approval = result[:approval]
      placeholder_strings = approval.map { |p| p[0] }
      expect(placeholder_strings).to include('{{request.journey.id}}', '{{request.journey.title}}')
    end
  end

  describe '#oncall_scheduling_place_holders' do
    before do
      allow(I18n).to receive(:t).and_return('translated_text')
    end

    it 'returns default placeholders when no token is provided' do
      expected_result = {
        oncall_schedule: [
          ['{{oncall_schedule.name}}', 'translated_text', 'translated_text', 'oncall_schedule_name'],
          ['{{oncall_schedule.calendar_url}}', 'translated_text', 'translated_text', 'oncall_schedule_calendar_url'],
          ['{{oncall_schedule.shift.name}}', 'translated_text', 'translated_text', 'oncall_schedule_shift_name'],
          ['{{oncall_schedule.shift.start_time}}', 'translated_text', 'translated_text', 'oncall_schedule_shift_start_time'],
          ['{{oncall_schedule.shift.end_time}}', 'translated_text', 'translated_text', 'oncall_schedule_shift_end_time'],
          ['{{oncall_schedule.workspace_name}}', 'translated_text', 'translated_text', 'oncall_schedule_workspace_name']
        ],
        agent_group: [
          ['{{oncall_schedule.agent_group.name}}', 'translated_text', 'translated_text', 'oncall_schedule_agent_group_name']
        ],
        helpdesk: [
          ['{{service_desk_name}}', 'translated_text', 'translated_text', 'helpdesk_name']
        ]
      }
      expect(helper.oncall_scheduling_place_holders).to eq(expected_result)
    end

    it 'includes shift modified by placeholder when token is :ocs_shift_modification_notification' do
      expected_result = {
        oncall_schedule: [
          ['{{oncall_schedule.name}}', 'translated_text', 'translated_text', 'oncall_schedule_name'],
          ['{{oncall_schedule.shift.modified_by}}', 'translated_text', 'translated_text', 'oncall_schedule_modified_by'],
          ['{{oncall_schedule.calendar_url}}', 'translated_text', 'translated_text', 'oncall_schedule_calendar_url'],
          ['{{oncall_schedule.shift.name}}', 'translated_text', 'translated_text', 'oncall_schedule_shift_name'],
          ['{{oncall_schedule.shift.start_time}}', 'translated_text', 'translated_text', 'oncall_schedule_shift_start_time'],
          ['{{oncall_schedule.shift.end_time}}', 'translated_text', 'translated_text', 'oncall_schedule_shift_end_time'],
          ['{{oncall_schedule.workspace_name}}', 'translated_text', 'translated_text', 'oncall_schedule_workspace_name']
        ],
        agent_group: [
          ['{{oncall_schedule.agent_group.name}}', 'translated_text', 'translated_text', 'oncall_schedule_agent_group_name']
        ],
        helpdesk: [
          ['{{service_desk_name}}', 'translated_text', 'translated_text', 'helpdesk_name']
        ]
      }
      expect(helper.oncall_scheduling_place_holders(:ocs_shift_modification_notification)).to eq(expected_result)
    end

    it 'includes shift agent name placeholder when token is :ocs_shift_start_notification' do
      #         *([['{{oncall_schedule.shift.roster_type}}', I18n.t('itil.email_notifications.placeholders.oncall_schedule.shift.roster_type'), I18n.t('itil.email_notifications.tooltips.oncall_schedule.shift.roster_type'), 'oncall_schedule_shift_agent_roster_type']]
      expected_result = {
        oncall_schedule: [
          ['{{oncall_schedule.name}}', 'translated_text', 'translated_text', 'oncall_schedule_name'],
          ['{{oncall_schedule.shift.agent.name}}', 'translated_text', 'translated_text', 'oncall_schedule_shift_agent_name'],
          ['{{oncall_schedule.shift.roster_type}}', 'translated_text', 'translated_text', 'oncall_schedule_shift_agent_roster_type'],
          ['{{oncall_schedule.calendar_url}}', 'translated_text', 'translated_text', 'oncall_schedule_calendar_url'],
          ['{{oncall_schedule.shift.name}}', 'translated_text', 'translated_text', 'oncall_schedule_shift_name'],
          ['{{oncall_schedule.shift.start_time}}', 'translated_text', 'translated_text', 'oncall_schedule_shift_start_time'],
          ['{{oncall_schedule.shift.end_time}}', 'translated_text', 'translated_text', 'oncall_schedule_shift_end_time'],
          ['{{oncall_schedule.workspace_name}}', 'translated_text', 'translated_text', 'oncall_schedule_workspace_name']
        ],
        agent_group: [
          ['{{oncall_schedule.agent_group.name}}', 'translated_text', 'translated_text', 'oncall_schedule_agent_group_name']
        ],
        helpdesk: [
          ['{{service_desk_name}}', 'translated_text', 'translated_text', 'helpdesk_name']
        ]
      }
      expect(helper.oncall_scheduling_place_holders(:ocs_shift_start_notification)).to eq(expected_result)
    end

    it 'includes shift override agent name placeholder when token is :ocs_shift_override_notification' do
      expected_result = {
        oncall_schedule: [
          ['{{oncall_schedule.name}}', 'translated_text', 'translated_text', 'oncall_schedule_name'],
          ['{{oncall_schedule.shift.agent.name}}', 'translated_text', 'translated_text', 'oncall_schedule_shift_agent_name'],
          ['{{oncall_schedule.shift.roster_type}}', 'translated_text', 'translated_text', 'oncall_schedule_shift_agent_roster_type'],
          ['{{oncall_schedule.shift.override_agent.name}}', 'translated_text', 'translated_text', 'oncall_schedule_shift_override_agent_name'],
          ['{{oncall_schedule.calendar_url}}', 'translated_text', 'translated_text', 'oncall_schedule_calendar_url'],
          ['{{oncall_schedule.shift.name}}', 'translated_text', 'translated_text', 'oncall_schedule_shift_name'],
          ['{{oncall_schedule.shift.start_time}}', 'translated_text', 'translated_text', 'oncall_schedule_shift_start_time'],
          ['{{oncall_schedule.shift.end_time}}', 'translated_text', 'translated_text', 'oncall_schedule_shift_end_time'],
          ['{{oncall_schedule.workspace_name}}', 'translated_text', 'translated_text', 'oncall_schedule_workspace_name']
        ],
        agent_group: [
          ['{{oncall_schedule.agent_group.name}}', 'translated_text', 'translated_text', 'oncall_schedule_agent_group_name']
        ],
        helpdesk: [
          ['{{service_desk_name}}', 'translated_text', 'translated_text', 'helpdesk_name']
        ]
      }
      expect(helper.oncall_scheduling_place_holders(:ocs_shift_override_notification)).to eq(expected_result)
    end

    it 'includes incident placeholders when token is :ocs_ep_notification' do
      expected_result = {
        oncall_schedule: [
          ['{{oncall_schedule.name}}', 'translated_text', 'translated_text', 'oncall_schedule_name'],
          ['{{oncall_schedule.shift.agent.name}}', 'translated_text', 'translated_text', 'oncall_schedule_shift_agent_name'],
          ['{{oncall_schedule.shift.roster_type}}', 'translated_text', 'translated_text', 'oncall_schedule_shift_agent_roster_type'],
          ['{{oncall_schedule.calendar_url}}', 'translated_text', 'translated_text', 'oncall_schedule_calendar_url'],
          ['{{oncall_schedule.shift.name}}', 'translated_text', 'translated_text', 'oncall_schedule_shift_name'],
          ['{{oncall_schedule.shift.start_time}}', 'translated_text', 'translated_text', 'oncall_schedule_shift_start_time'],
          ['{{oncall_schedule.shift.end_time}}', 'translated_text', 'translated_text', 'oncall_schedule_shift_end_time'],
          ['{{oncall_schedule.workspace_name}}', 'translated_text', 'translated_text', 'oncall_schedule_workspace_name']
        ],
        agent_group: [
          ['{{oncall_schedule.agent_group.name}}', 'translated_text', 'translated_text', 'oncall_schedule_agent_group_name']
        ],
        helpdesk: [
          ['{{service_desk_name}}', 'translated_text', 'translated_text', 'helpdesk_name']
        ],
        major_incident: [
          ['{{incident.id}}', 'translated_text', 'translated_text', 'incident_id'],
          ['{{incident.subject}}', 'translated_text', 'translated_text', 'incident_subject'],
          ['{{incident.priority}}', 'translated_text', 'translated_text', 'incident_priority'],
          ['{{incident.url}}', 'translated_text', 'translated_text', 'incident_url']
        ],
        escalation_path: [
          ['{{incident.escalation_level}}', 'translated_text', 'translated_text', 'oncall_schedule_incident_escalation_level']
        ]
      }
      expect(helper.oncall_scheduling_place_holders(:ocs_ep_notification)).to eq(expected_result)
    end

    it 'includes escalation path placeholders when token is not :ocs_ep_notification' do
      expected_result = {
        oncall_schedule: [
          ['{{oncall_schedule.name}}', 'translated_text', 'translated_text', 'oncall_schedule_name'],
          ['{{oncall_schedule.calendar_url}}', 'translated_text', 'translated_text', 'oncall_schedule_calendar_url'],
          ['{{oncall_schedule.shift.name}}', 'translated_text', 'translated_text', 'oncall_schedule_shift_name'],
          ['{{oncall_schedule.shift.start_time}}', 'translated_text', 'translated_text', 'oncall_schedule_shift_start_time'],
          ['{{oncall_schedule.shift.end_time}}', 'translated_text', 'translated_text', 'oncall_schedule_shift_end_time'],
          ['{{oncall_schedule.workspace_name}}', 'translated_text', 'translated_text', 'oncall_schedule_workspace_name']
        ],
        agent_group: [
          ['{{oncall_schedule.agent_group.name}}', 'translated_text', 'translated_text', 'oncall_schedule_agent_group_name']
        ],
        helpdesk: [
          ['{{service_desk_name}}', 'translated_text', 'translated_text', 'helpdesk_name']
        ],
        major_incident: [
          ['{{incident.id}}', 'translated_text', 'translated_text', 'incident_id'],
          ['{{incident.subject}}', 'translated_text', 'translated_text', 'incident_subject'],
          ['{{incident.priority}}', 'translated_text', 'translated_text', 'incident_priority'],
          ['{{incident.url}}', 'translated_text', 'translated_text', 'incident_url']
        ],
        escalation_path: [
          ['{{incident.escalated_by_agent.name}}', 'translated_text', 'translated_text', 'oncall_schedule_incident_escalated_by_agent_name'],
          ['{{incident.escalated_by_agent.email}}', 'translated_text', 'translated_text', 'oncall_schedule_incident_escalated_by_agent_email'],
          ['{{incident.acknowledged_by_agent.name}}', 'translated_text', 'translated_text', 'oncall_schedule_incident_acknowledged_by_agent_name'],
          ['{{incident.acknowledged_by_agent.email}}', 'translated_text', 'translated_text', 'oncall_schedule_incident_acknowledged_by_agent_email']
        ]
      }
      expect(helper.oncall_scheduling_place_holders(:ocs_escalation_notification)).to eq(expected_result)
    end

  end

  context 'problem change release placeholder test cases' do

    before do
      @account.reload
      @account.make_current
      login_admin
      @agent.make_current
    end

    describe '#problem_place_holders' do

      it 'returns problem default placeholders with custom fields' do
        allow(helper).to receive(:msp_content_change).and_return('testing')
        allow(helper).to receive(:current_account).and_return(@account)
        allow_any_instance_of(Account).to receive(:problem_sla_policy_enabled?).and_return(false)

        # Create custom fields
        create_custom_field(
          'problem',
          field_type: 'nested_field',
          label: 'nested_field_label',
          workspace_id: Workspace.current.display_id
        )
        create_custom_field(
          'problem',
          field_type: 'custom_text',
          label: 'custom_text',
          workspace_id: Workspace.current.display_id
        )
        create_custom_field(
          'problem',
          account_id: Account.current.id,
          label: 'custom_dropdown',
          field_type: 'custom_dropdown',
          workspace_id: Workspace.current.display_id,
          picklist_values_attributes: [{ value: Faker::Name.name }]
        )
        create_custom_field(
          'problem',
          account_id: Account.current.id,
          label: 'type',
          field_type: 'custom_text',
          workspace_id: Workspace.current.display_id,
          picklist_values_attributes: [{ value: Faker::Name.name }]
        )

        # Expected field and placeholders
        expected_field = [
          '{{problem.custom_dropdown}}',
          'custom_dropdown',
          'custom_dropdown (Custom Field)',
          'problem_custom_dropdown'
        ]

        problem_fields = helper.problem_place_holders[:problem_fields]

        expect(problem_fields).to include(expected_field)

        # Verify the inclusion of custom fields
        custom_text_field = problem_fields.find { |field| field[1] == 'custom_text' }
        custom_dropdown_field = problem_fields.find { |field| field[1] == 'custom_dropdown' }
        nested_field = problem_fields.find { |field| field[1] == 'nested_field_label' }

        expect(custom_text_field).to eq(['{{problem.custom_text}}', 'custom_text', 'custom_text (Custom Field)', 'problem_custom_text'])
        expect(custom_dropdown_field).to eq(['{{problem.custom_dropdown}}', 'custom_dropdown', 'custom_dropdown (Custom Field)', 'problem_custom_dropdown'])
        expect(nested_field).to eq(['{{problem.nested_field_label}}', 'nested_field_label', 'nested_field_label (Custom Field)', 'problem_nested_field_label'])
      end
    end

    describe '#change_place_holders' do

      it 'returns change default placeholders with custom fields' do
        allow(helper).to receive(:current_account).and_return(@account)
        allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(false)

        # Create custom fields
        create_custom_field(
          'change',
          field_type: 'nested_field',
          label: 'nested_field_label',
          workspace_id: Workspace.current.display_id
        )
        create_custom_field(
          'change',
          field_type: 'custom_text',
          label: 'custom_text',
          workspace_id: Workspace.current.display_id
        )
        create_custom_field(
          'change',
          account_id: Account.current.id,
          label: 'custom_dropdown',
          field_type: 'custom_dropdown',
          workspace_id: Workspace.current.display_id,
          picklist_values_attributes: [{ value: Faker::Name.name }]
        )
        create_custom_field(
          'change',
          field_type: 'custom_text',
          label: 'type',
          workspace_id: Workspace.current.display_id
        )
        create_change_lookup_field({ data_source: 3})
        create_change_lookup_field({ data_source: 2})
        placeholders = helper.change_place_holders

        # Verify top-level keys
        expected_result_keys = %i[changes change_fields planning_details associated_incidents associated_problems helpdesk]
        expect(placeholders.keys.count).to eq(expected_result_keys.count)

        # Verify the inclusion of custom fields
        custom_text_field = placeholders[:change_fields].find { |field| field[1] == 'custom_text' }
        custom_dropdown_field = placeholders[:change_fields].find { |field| field[1] == 'custom_dropdown' }
        nested_field = placeholders[:change_fields].find { |field| field[1] == 'nested_field_label' }

        expect(custom_text_field).to eq(['{{change.custom_text}}', 'custom_text', 'custom_text (Custom Field)', 'change_custom_text', nil])
        expect(custom_dropdown_field).to eq(['{{change.custom_dropdown}}', 'custom_dropdown', 'custom_dropdown (Custom Field)', 'change_custom_dropdown', nil])
        expect(nested_field[0..3]).to contain_exactly('{{change.nested_field_label}}', 'nested_field_label', 'nested_field_label (Custom Field)', 'change_nested_field_label')
      end
    end

    describe '#release_place_holders' do

      it 'returns default placeholders' do
        allow(helper).to receive(:current_account).and_return(@account)
        expected_result_keys = [:releases, :release_fields, :associated_changes, :helpdesk]
        expect(helper.release_place_holders.keys.count).to eq(expected_result_keys.count)
      end

      it 'returns default custom field placeholders' do
        allow(helper).to receive(:current_account).and_return(@account)
        create_custom_field(
          'release',
          field_type: 'nested_field',
          label: 'nested_field_label',
          workspace_id: Workspace.current.display_id
        )
        create_custom_field(
          'release',
          field_type: 'custom_text',
          label: 'custom_text',
          workspace_id: Workspace.current.display_id
        )
        create_custom_field(
          'release',
          account_id: Account.current.id,
          label: 'custom_dropdown',
          field_type: 'custom_dropdown',
          workspace_id: Workspace.current.display_id,
          picklist_values_attributes: [{ value: Faker::Name.name }]
        )
        create_custom_field(
          'release',
          field_type: 'custom_text',
          label: 'type',
          workspace_id: Workspace.current.display_id
        )

        placeholders = helper.release_place_holders

        expected_result_keys = %i[releases release_fields associated_changes helpdesk]
        expect(placeholders.keys.count).to eq(expected_result_keys.count)

        custom_text_field = placeholders[:release_fields].find { |field| field[1] == 'custom_text' }
        custom_dropdown_field = placeholders[:release_fields].find { |field| field[1] == 'custom_dropdown' }
        nested_field = placeholders[:release_fields].find { |field| field[1] == 'nested_field_label' }

        expect(custom_text_field).to eq(['{{release.custom_text}}', 'custom_text', 'custom_text (Custom Field)', 'release_custom_text'])
        expect(custom_dropdown_field).to eq(['{{release.custom_dropdown}}', 'custom_dropdown', 'custom_dropdown (Custom Field)', 'release_custom_dropdown'])
        expect(nested_field).to eq(['{{release.nested_field_label}}', 'nested_field_label', 'nested_field_label (Custom Field)', 'release_nested_field_label'])
      end
    end

    describe '#status_page_place_holders' do
      before do
        allow(I18n).to receive(:t).and_return('translated_text')
        allow(helper).to receive(:current_account).and_return(@account)
      end

      it 'returns base placeholders for status_page and helpdesk' do
        result = helper.status_page_place_holders('random_token')
        expect(result[:status_page]).to include(
                                          %w[{{status_page.url}} translated_text translated_text status_page_url],
                                          %w[{{status_page.name}} translated_text translated_text status_page_name]
                                        )
        expect(result[:helpdesk]).to include(
                                       %w[{{service_desk_url}} translated_text translated_text helpdesk_url]
                                     )
      end

      it 'includes status_page_incident placeholders when token includes incident' do
        result = helper.status_page_place_holders('incident_token')
        expect(result[:status_page_incident]).to be_an(Array)
        expect(result[:status_page_incident].first).to include('{{status_page.incident.id}}')
      end

      it 'includes status_page_maintenance placeholders when token includes maintenance' do
        result = helper.status_page_place_holders('maintenance_token')
        expect(result[:status_page_maintenance]).to be_an(Array)
        expect(result[:status_page_maintenance].first).to include('{{status_page.maintenance.id}}')
      end

      it 'calls maintenance_reminder_placeholders for agent_template and maintenance token' do
        expect(helper).to receive(:maintenance_reminder_placeholders)
        helper.status_page_place_holders('maintenance_token', 'agent_template')
      end

      it 'calls external_ticket_placeholders and external_ticket_fields_placeholders for agent_template and incident token' do
        expect(helper).to receive(:external_ticket_placeholders)
        expect(helper).to receive(:external_ticket_fields_placeholders)
        helper.status_page_place_holders('incident_token', 'agent_template')
      end

      it 'includes resolution_update placeholder for incident tokens' do
        result = helper.status_page_place_holders('incident_token')
        resolution_update_placeholder = result[:status_page_incident].find { |placeholder| placeholder[0] == '{{status_page.incident.resolution_update}}' }
        expect(resolution_update_placeholder).not_to be_nil
      end

      it 'includes completion_update placeholder for maintenance tokens' do
        result = helper.status_page_place_holders('maintenance_token')
        completion_update_placeholder = result[:status_page_maintenance].find { |placeholder| placeholder[0] == '{{status_page.maintenance.completion_update}}' }
        expect(completion_update_placeholder).not_to be_nil
      end

      it 'includes autocomplete_email placeholder for agent_template maintenance tokens' do
        result = helper.status_page_place_holders('maintenance_token', 'agent_template')
        autocomplete_email_placeholder = result[:status_page_maintenance].find { |placeholder| placeholder[0] == '{{status_page.maintenance.autocomplete_email}}' }
        expect(autocomplete_email_placeholder).not_to be_nil
      end

      it 'does not include autocomplete_email placeholder for non-agent_template maintenance tokens' do
        result = helper.status_page_place_holders('maintenance_token', 'requester_template')
        autocomplete_email_placeholder = result[:status_page_maintenance].find { |placeholder| placeholder[0] == '{{status_page.maintenance.autocomplete_email}}' }
        expect(autocomplete_email_placeholder).to be_nil
      end

      it 'includes incident update_type placeholder for agent_template when itom_sp_asm is enabled', testId: %w(TC-61821026 TC-61821027 TC-61821028) do
        allow(Account.current).to receive(:itom_sp_asm?).and_return(true)
        result = helper.status_page_place_holders('incident_token', 'agent_template')
        update_type_placeholder = result[:status_page_incident].find { |placeholder| placeholder[0] == '{{status_page.incident.update_type}}' }
        expect(update_type_placeholder).not_to be_nil
      end

      it 'does not include incident update_type placeholder when itom_sp_asm is disabled' do
        allow(Account.current).to receive(:itom_sp_asm?).and_return(false)
        result = helper.status_page_place_holders('incident_token', 'agent_template')
        update_type_placeholder = result[:status_page_incident].find { |placeholder| placeholder[0] == '{{status_page.incident.update_type}}' }
        expect(update_type_placeholder).to be_nil
      end

      it 'does not include incident update_type placeholder for non-agent_template', testId: %w(TC-61821025) do
        allow(Account.current).to receive(:itom_sp_asm?).and_return(true)
        result = helper.status_page_place_holders('incident_token', 'requester_template')
        update_type_placeholder = result[:status_page_incident].find { |placeholder| placeholder[0] == '{{status_page.incident.update_type}}' }
        expect(update_type_placeholder).to be_nil
      end

      it 'includes maintenance update_type placeholder for agent_template when itom_sp_asm is enabled', testId: %w(TC-61821029 TC-61821030) do
        allow(Account.current).to receive(:itom_sp_asm?).and_return(true)
        result = helper.status_page_place_holders('maintenance_token', 'agent_template')
        update_type_placeholder = result[:status_page_maintenance].find { |placeholder| placeholder[0] == '{{status_page.maintenance.update_type}}' }
        expect(update_type_placeholder).not_to be_nil
      end

      it 'does not include maintenance update_type placeholder when itom_sp_asm is disabled' do
        allow(Account.current).to receive(:itom_sp_asm?).and_return(false)
        result = helper.status_page_place_holders('maintenance_token', 'agent_template')
        update_type_placeholder = result[:status_page_maintenance].find { |placeholder| placeholder[0] == '{{status_page.maintenance.update_type}}' }
        expect(update_type_placeholder).to be_nil
      end

      it 'does not include maintenance update_type placeholder for non-agent_template', testId: %w(TC-61821025) do
        allow(Account.current).to receive(:itom_sp_asm?).and_return(true)
        result = helper.status_page_place_holders('maintenance_token', 'requester_template')
        update_type_placeholder = result[:status_page_maintenance].find { |placeholder| placeholder[0] == '{{status_page.maintenance.update_type}}' }
        expect(update_type_placeholder).to be_nil
      end
    end
  end

  describe '#pir_placeholders' do

    let(:mock_email_notification) { double('email_notification') }

    before do
      allow(helper).to receive(:current_account).and_return(@account)
      allow(Account.current).to receive(:old_sandbox?).and_return(false)
      allow(helper).to receive(:ticket_placeholders).and_return({
        tickets: [['{{ticket.id}}', 'Ticket ID', '', 'ticket_id']],
        helpdesk: []
      })
    end

    context 'when email notification token is PIR approval' do
      before do
        helper.instance_variable_set(:@email_notification, mock_email_notification)
        allow(mock_email_notification).to receive(:token).and_return(:pir_approval)
      end

      it 'calls pir_placeholders and excludes attachments' do
        expect(helper).to receive(:pir_placeholders).and_call_original

        result = helper.ticket_place_holders

        expect(result).to have_key(:post_incident_report)
        expect(result[:post_incident_report]).not_to eq([])
        expect(result).not_to have_key(:attachments)
      end

      it 'excludes attachments placeholder for PIR approval notifications' do
        result = helper.ticket_place_holders
        expect(result).not_to have_key(:attachments)
      end

      it 'includes PIR-specific placeholders' do
        allow(Account.current).to receive(:is_sandbox?).and_return(false)
        allow(Account.current).to receive(:alert_management_enabled?).and_return(true)

        result = helper.ticket_place_holders

        expect(result).to have_key(:post_incident_report)
        expect(result).to have_key(:primary_alert)
      end
    end

    context 'when email notification token is NOT PIR approval' do
      before do
        helper.instance_variable_set(:@email_notification, mock_email_notification)
        allow(mock_email_notification).to receive(:token).and_return(:new_ticket_created)
      end

      it 'does not call pir_placeholders and includes attachments' do
        expect(helper).not_to receive(:pir_placeholders)

        result = helper.ticket_place_holders

        expect(result).not_to have_key(:post_incident_report)
        expect(result).not_to have_key(:primary_alert)
        expect(result).to have_key(:attachments)
      end
    end

    context 'when email notification token is PIR share' do
      before do
        helper.instance_variable_set(:@email_notification, mock_email_notification)
        allow(mock_email_notification).to receive(:token).and_return(:pir_share)
        allow(Account.current).to receive(:features_included?).with(:major_incident).and_return(true)
        allow(Workspace.current).to receive(:non_global_it_like_template?).and_return(true)
      end

      it 'returns pir_share_placeholders and executes early return on line 7' do
        expect(helper).to receive(:pir_share_placeholders).and_call_original
        expect(helper).not_to receive(:ticket_placeholders)

        result = helper.ticket_place_holders

        expect(result).to have_key(:helpdesk)
        expect(result).to have_key(:post_incident_report)
      end

      it 'returns early when token is :pir_share and does not call ticket_placeholders' do
        allow(helper).to receive(:pir_share_placeholders).and_return({ helpdesk: [], post_incident_report: [] })
        expect(helper).not_to receive(:ticket_placeholders)

        result = helper.ticket_place_holders

        expect(result).to have_key(:helpdesk)
        expect(result).to have_key(:post_incident_report)
      end
    end

    context 'when email notification is nil' do
      before do
        helper.instance_variable_set(:@email_notification, nil)
        allow(Account.current).to receive(:old_sandbox?).and_return(false)
        allow(Account.current).to receive(:parallel_approvals?).and_return(false)
        allow(Account.current).to receive(:email_bot_enabled?).and_return(false)
        allow(helper).to receive(:ticket_placeholders).and_return({
          tickets: [['{{ticket.id}}', 'Ticket ID', '', 'ticket_id']],
          helpdesk: []
        })
        allow(helper).to receive(:include_approval_placeholders?).and_return(false)
      end

      it 'does not execute early return on line 7 when @email_notification is nil' do
        expect(helper).to receive(:ticket_placeholders).and_call_original
        expect(helper).not_to receive(:pir_share_placeholders)
        expect { helper.ticket_place_holders }.to raise_error(NoMethodError, /token/)
      end
    end
    it 'returns array of PIR placeholders' do
      result = helper.pir_placeholders
      expect(result).to be_an(Array)
      expect(result).not_to be_empty
      expect(result.first).to be_an(Array)
      expect(result.length).to eq(5)
      expect(result.map { |p| p[0] }).to include('{{postincidentreport.id}}', '{{postincidentreport.title}}', '{{postincidentreport.url}}')
    end
  end

  describe '#ticket_place_holders (ITSM XLA placeholders)' do
    before do
      allow(helper).to receive(:current_account).and_return(@account)
      allow(Account.current).to receive(:old_sandbox?).and_return(false)
      allow(@account).to receive(:old_sandbox?).and_return(false)
      allow(@account).to receive(:parallel_approvals?).and_return(false)
      allow(@account).to receive(:email_bot_enabled?).and_return(false)
      allow(@account).to receive(:features_included?).with(:service_catalog).and_return(false)
      allow(@account).to receive(:itsm_ticket_xla_policy?).and_return(true)
      helper.instance_variable_set(:@email_notification, double('EmailNotification', token: :new_ticket_created))
      allow(helper).to receive(:ticket_placeholders).and_return({
        tickets: [['{{ticket.id}}', 'Ticket ID', '', 'ticket_id']],
        helpdesk: []
      })
      allow(helper).to receive(:include_approval_placeholders?).and_return(false)
    end

    it 'appends XLA score and XLA status ticket placeholders when ITSM ticket XLA policy is enabled' do
      result = helper.ticket_place_holders
      keys = result[:tickets].map { |p| p[3] }
      expect(keys).to include('ticket_xla_score', 'ticket_xla_status')

      score_ph = result[:tickets].find { |p| p[3] == 'ticket_xla_score' }
      status_ph = result[:tickets].find { |p| p[3] == 'ticket_xla_status' }

      expect(score_ph[0]).to eq('{{ticket.xla_score}}')
      expect(status_ph[0]).to eq('{{ticket.xla_status}}')
    end
  end

  describe '#pir_approval_placeholders' do
    before do
      allow(helper).to receive(:current_account).and_return(@account)
    end

    it 'calls pir_placeholders and assigns result to placeholders hash' do
      allow(Account.current).to receive(:is_sandbox?).and_return(false)
      allow(Account.current).to receive(:alert_management_enabled?).and_return(true)
      placeholders = { tickets: [] }
      expect(helper).to receive(:pir_placeholders).and_call_original

      helper.pir_approval_placeholders(placeholders)

      expect(placeholders).to have_key(:post_incident_report)
      expect(placeholders[:post_incident_report]).to be_an(Array)
      expect(placeholders[:post_incident_report]).not_to be_empty
    end

    it 'deletes :alert key when present' do
      # Disable primary_alert_placeholders to test the delete logic directly
      allow(Account.current).to receive(:is_sandbox?).and_return(true)
      placeholders = { tickets: [], alert: [%w[test test]] }

      helper.pir_approval_placeholders(placeholders)

      expect(placeholders).not_to have_key(:alert)
      expect(placeholders).to have_key(:primary_alert)
      expect(placeholders[:primary_alert]).to eq([%w[test test]])
    end

    it 'does not delete :alert key when not present' do
      allow(Account.current).to receive(:is_sandbox?).and_return(false)
      allow(Account.current).to receive(:alert_management_enabled?).and_return(true)
      placeholders = { tickets: [] }

      helper.pir_approval_placeholders(placeholders)

      expect(placeholders).not_to have_key(:alert)
    end
  end

  describe '#pir_share_placeholders' do
    before do
      allow(helper).to receive(:current_account).and_return(@account)
    end

    it 'returns empty hash when major_incident feature is not included' do
      allow(Account.current).to receive(:features_included?).with(:major_incident).and_return(false)
      allow(Workspace.current).to receive(:non_global_it_like_template?).and_return(true)

      result = helper.pir_share_placeholders

      expect(result).to eq({})
    end

    it 'returns empty hash when workspace is global' do
      allow(Account.current).to receive(:features_included?).with(:major_incident).and_return(true)
      allow(Workspace.current).to receive(:non_global_it_like_template?).and_return(false)

      result = helper.pir_share_placeholders

      expect(result).to eq({})
    end

    it 'returns placeholders when both conditions are met' do
      allow(Account.current).to receive(:features_included?).with(:major_incident).and_return(true)
      allow(Workspace.current).to receive(:non_global_it_like_template?).and_return(true)

      result = helper.pir_share_placeholders

      expect(result).to have_key(:helpdesk)
      expect(result).to have_key(:post_incident_report)
    end
  end

  describe '#get_link_name' do
    before do
      allow(helper).to receive(:current_account).and_return(@account)
      helper.instance_variable_set(:@email_notification, double(
        reply_template?: false,
        asset_notification?: false,
        contract_notification?: false,
        fr_project_notification?: false
      ))
    end

    context 'when @type is agent_template' do
      before do
        helper.instance_variable_set(:@type, 'agent_template')
      end

      context 'when notification_type is status_page and itom_sp_asm is enabled' do
        it 'returns agent_stakeholder_notification label' do
          helper.instance_variable_set(:@notification_type, 'status_page')
          allow(Account.current).to receive(:itom_sp_asm?).and_return(true)
          result = helper.get_link_name
          expect(result).to eq(CustomTranslate.by_strategy('itil.email_notifications.agent_stakeholder_notification'))
        end
      end

      context 'when notification_type is status_page and itom_sp_asm is disabled' do
        it 'returns default agent_notification label' do
          helper.instance_variable_set(:@notification_type, 'status_page')
          allow(Account.current).to receive(:itom_sp_asm?).and_return(false)
          result = helper.get_link_name
          expect(result).to eq(CustomTranslate.by_strategy('itil.email_notifications.agent_notification'))
        end
      end

      context 'when notification_type is not status_page' do
        it 'returns default agent_notification label' do
          helper.instance_variable_set(:@notification_type, 'ticket')
          result = helper.get_link_name
          expect(result).to eq(CustomTranslate.by_strategy('itil.email_notifications.agent_notification'))
        end
      end
    end

    context 'when @type is requester_template' do
      it 'returns user_notification label' do
        helper.instance_variable_set(:@type, 'requester_template')
        helper.instance_variable_set(:@notification_type, 'ticket')
        result = helper.get_link_name
        expect(result).to eq(CustomTranslate.by_strategy('itil.email_notifications.user_notification'))
      end
    end
  end
end
