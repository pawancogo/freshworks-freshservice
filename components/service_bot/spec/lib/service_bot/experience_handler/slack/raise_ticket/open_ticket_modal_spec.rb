# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal do
  include WorkspaceHelper
  include GroupHelper
  include RolesHelper

  def open_ticket_params(state_values: {})
    {
      "app_users": [
        {
          "role": 1,
          "user_id": 7839866231326643084,
          "profile": {
            "is_oauth_done": 1,
            "timezone": "Asia/Kolkata",
            "bot": false,
            "profile_id": 7839866231326643004,
            "name": "sample@freshservice.com",
            "is_bot": false,
            "profile_unique_id": "sample@freshservice.com",
            "external_user_id": "U029VB1PUSF"
          }
        }
      ],
      "client": {
        "channel_unique_id": "T029NCQJDAA",
        "account_id": 1,
        "account_domain": "surya-servicebot-staging-aug-2.freshmrr.com",
        "account_cname": "",
        "org_id": 342181577263614195,
        "name": "surya-freshmrr-service-bot-staging",
        "owner_application_id": 3,
        "channel_id": 7839866231326566167,
        "application_id": 15
      },
      "action_block": {
        "payload_type": "block_actions",
        "payload": {
          "container": {
            "ephemeral": true,
            "attachmentId": nil,
            "text": nil,
            "type": "message",
            "messageTs": "1628573961.001800",
            "app_unfurl": false,
            "channelId": "C029S4GA5M3"
          },
          "apiAppId": "A01JPL1QGSK",
          "enterprise": nil,
          "triggerId": "2369930122116.2328432625350.8b172cf9cfe082817656f36a9b290a1b",
          "channel": {
            "name": "va-for-slack-channels",
            "id": "C029S4GA5M3"
          },
          "team": {
            "domain": "suryafreshmrr-gvh1315",
            "id": "T029NCQJDAA",
            "enterpriseId": nil,
            "enterpriseName": nil
          },
          "type": "block_actions",
          "message": nil,
          "token": "dummy",
          "responseUrl": "https://hooks.slack.com/actions/T029NCQJDAA/2376349494481/6aWPDbSX3LRkX3uUDv6FFbsS",
          "view": {
            "state": {
              "values": state_values
            }
          },
          "enterpriseInstall": false,
          "state": {
            "values": {
            }
          },
          "hash": "1690448534.rhx74hUj",
          "user": {
            "teamId": "T029NCQJDAA",
            "name": "gnanasuriyan.gnanaoli",
            "id": "U029VB1PUSF",
            "username": "gnanasuriyan.gnanaoli"
          },
          "actions": [
            {
              "initialOption": nil,
              "initialConversations": nil,
              "selectedChannel": nil,
              "type": "button",
              "selectedDate": nil,
              "selectedConversations": nil,
              "initialChannel": nil,
              "selectedConversation": nil,
              "selectedOptions": nil,
              "text": {
                "emoji": true,
                "text": "Raise a Ticket",
                "type": "plain_text"
              },
              "placeholder": nil,
              "value": "{\"action_id\":\"FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP\",\"group_id\":7839866231326582371,\"parent_thread_id\":\"1628573950.001500\",\"trace_id\":null,\"query_text\":\" printer issues\"}",
              "actionTs": "1628574380.033307",
              "selectedTime": nil,
              "minQueryLength": nil,
              "selectedUsers": nil,
              "initialConversation": nil,
              "selectedChannels": nil,
              "selectedUser": nil,
              "initialUser": nil,
              "selectedOption": nil,
              "url": nil,
              "initialDate": nil,
              "initialUsers": nil,
              "blockId": "jbv",
              "confirm": nil,
              "initialTime": nil,
              "initialChannels": nil,
              "initialOptions": nil,
              "actionId": "FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP"
            }
          ]
        },
        "action_id": "FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP",
        "scope": "GROUP"
      },
      "action_id": state_values[:action_id] || 'FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP',
      "channel_type": "SLACK",
      "request_id": "37ad6944-b47e-4357-8aab-f805febb53b1",
      "version": "channel",
      "id": "slack"
    }.with_indifferent_access
  end

  # rubocop:enable Style/StringLiterals, Layout/SpaceAroundOperators, Metrics/MethodLength

  def default_response
    { type: 'VIEW_UPDATE', view: { 'blocks' => [], 'callback_id' => 'FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_GROUP', 'close' => { 'emoji' => true, 'text' => 'Cancel', 'type' => 'plain_text' }, 'private_metadata' => '{\'group_id\':7839866231326582371,\'parent_thread_id\':\'1628573950.001500\',\'trace_id\':null,\'response_url\':\'https://hooks.slack.com/actions/T029NCQJDAA/2376349494481/6aWPDbSX3LRkX3uUDv6FFbsS\',\'is_helpful\':null,\'ts\':null,\'channel_id\':7839866231326566167,\'channel_unique_id\':null,\'is_conversation\':false,\'external_group_id\':\'C029S4GA5M3\',\'ask_feedback\':null,\'query_text\':\'printer issues\',\'conversation_id\':null,\'ext_channel_id\':null}', 'submit' => { 'emoji' => true, 'text' => 'Submit', 'type' => 'plain_text' }, 'title' => { 'emoji' => true, 'text' => 'Raise a Ticket', 'type' => 'plain_text' }, 'type' => 'modal' } }
  end

  def group_ticket_field_primary_ws_response(options)
    {type: 'VIEW_UPDATE', view: {'type' => 'modal', 'callback_id' => 'FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_GROUP', 'private_metadata' => '{"group_id":7839866231326582371,"parent_thread_id":"1628573950.001500","trace_id":null,"response_url":"https://hooks.slack.com/actions/T029NCQJDAA/2376349494481/6aWPDbSX3LRkX3uUDv6FFbsS","is_helpful":null,"ts":null,"channel_id":7839866231326566167,"is_conversation":false,"external_group_id":"C029S4GA5M3","ask_feedback":null,"query_text":"printer issues","conversation_id":null,"channel_unique_id":null,"ext_channel_id":null}', 'title' => {'type' => 'plain_text', 'text' => 'Raise a Ticket', 'emoji' => true}, 'submit' => {'type' => 'plain_text', 'text' => 'Submit', 'emoji' => true}, 'close' => {'type' => 'plain_text', 'text' => 'Cancel', 'emoji' => true}, 'blocks' => [{'type' => 'section', 'text' => {'type' => 'mrkdwn', 'text' => ':warning: I wasn’t able to fill in all the required details. Can you please complete the form to proceed?'}}, {'type' => 'input', 'block_id' => 'group', 'dispatch_action' => true, 'label' => {'type' => 'plain_text', 'text' => 'Group'}, 'element' => {'type' => 'static_select', 'placeholder' => {'type' => 'plain_text', 'text' => 'Pick an option', 'emoji' => true}, 'option_groups' => [{'label' => {'type' => 'plain_text', 'text' => 'All Groups'}, 'options' => [{'text' => {'type' => 'plain_text', 'text' => 'group 2', 'emoji' => true}, 'value' => "#{options[:group2].id.to_s}"}]}], 'action_id' => "{\"action_id\":\"FS_SERVICE_BOT_TICKET_GROUP_FIELD_CHANGED_IN_GROUP\",\"hash\":#{options[:current_time].to_i},\"field_type\":\"static_select-action\"}"}}]}}
  end

  def group_ticket_field_global_ws_response(options)
    { type: 'VIEW_UPDATE', view: { 'blocks' => [{ 'block_id' => 'group', 'dispatch_action' => true, 'element' => { 'action_id' => "{\"action_id\":\"FS_SERVICE_BOT_TICKET_GROUP_FIELD_CHANGED_IN_GROUP\",\"hash\":#{options[:current_time].to_i},\"field_type\":\"static_select-action\"}", 'option_groups' => [{ 'label' => { 'text' => 'All Groups', 'type' => 'plain_text' }, 'options' => [{ 'text' => { 'emoji' => true, 'text' => 'group 1', 'type' => 'plain_text' }, 'value' => options[:group1].id.to_s }, { 'text' => { 'emoji' => true, 'text' => 'group 2', 'type' => 'plain_text' }, 'value' => options[:group2].id.to_s }] }], 'placeholder' => { 'emoji' => true, 'text' => 'Pick an option', 'type' => 'plain_text' }, 'type' => 'static_select' }, 'label' => { 'text' => 'Group', 'type' => 'plain_text' }, 'type' => 'input' }], 'callback_id' => 'FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_GROUP', 'close' => { 'emoji' => true, 'text' => 'Cancel', 'type' => 'plain_text' }, 'private_metadata' => '{"group_id":7839866231326582371,"parent_thread_id":"1628573950.001500","trace_id":null,"response_url":"https://hooks.slack.com/actions/T029NCQJDAA/2376349494481/6aWPDbSX3LRkX3uUDv6FFbsS","is_helpful":null,"ts":null,"channel_id":7839866231326566167,"is_conversation":false,"external_group_id":"C029S4GA5M3","ask_feedback":null,"query_text":"printer issues","conversation_id":null}', 'submit' => { 'emoji' => true, 'text' => 'Submit', 'type' => 'plain_text' }, 'title' => { 'emoji' => true, 'text' => 'Raise a Ticket', 'type' => 'plain_text' }, 'type' => 'modal' } }
  end

  before { @agent.make_current }

  describe 'Agent Studio guardrails on Freddy hooks (#send_freddy_feedback / #conv_summary_from_freddy)' do
    before do
      allow(Account.current).to receive(:complex_incident_form?).and_return(false)
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView).to receive(:call).and_return('modal-view')
    end

    it 'skips Feedback + ConvSummary when chat_ai_agent_studio_enabled?' do
      allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?).and_return(true)
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal)
        .to receive(:chat_ai_agent_deployed_in_account_level?).and_return(true)

      expect(ServiceBot::Freddy::Feedback).not_to receive(:new)
      expect(ServiceBot::Freddy::ConvSummary).not_to receive(:new)

      ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal.new(params: open_ticket_params).call
    end

    it 'invokes ConvSummary for admissions actions when Agent Studio is off' do
      allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(false)

      summary_double = instance_double(ServiceBot::Freddy::ConvSummary, call: true)
      expect(ServiceBot::Freddy::ConvSummary).to receive(:new).with(hash_including(params: anything)).and_return(summary_double)

      ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal.new(
        params: open_ticket_params(state_values: { action_id: 'FS_SERVICE_BOT_RAISE_ADMISSIONS_TICKET_IN_DM' })
      ).call
    end
  end

  context 'when inc form have simple fields' do
    it 'returns simple form for inc ticket in slack' do
      @agent.make_current
      # stub
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView).to receive(:call).and_return('success')
      allow(Account.current).to receive(:complex_incident_form?).and_return(false)

      expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal.new(params: open_ticket_params).call.keys).to match_array([:type, :view])
    end

    it 'returns simple form for inc ticket in slack' do
      @agent.make_current
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView).to receive(:call).and_return('success')
      allow(Account.current).to receive(:complex_incident_form?).and_return(false)
      expect(ServiceBot::Freddy::ConvSummary).to receive(:new).once.and_call_original
      expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal.new(params: open_ticket_params(state_values: { action_id: 'FS_SERVICE_BOT_RAISE_ADMISSIONS_TICKET_IN_DM' })).call.keys).to match_array([:type, :view])
    end

    it 'returns complex form for inc ticket in slack' do
      @agent.make_current
      # stub
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::RaiseTicket::ComplexView).to receive(:call).and_return('success')
      allow(Account.current).to receive(:complex_incident_form?).and_return(true)

      expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal.new(params: open_ticket_params).call.keys).to match_array([:type, :view])
    end

    it 'returns simple form for inc ticket in slack for agents with department field' do
      @agent.make_current
      dep_field = Account.current.ticket_fields.find_by(field_type: 'default_department')
      dep_field.required = true
      dep_field.save
      fields = Account.current.ticket_fields.where(required: true)
      template_params_data = { parent_thread_id: 12345678123, group_id: 123, trace_id: 1234, scope: 'DM', ticket_fields: fields }

      # stub
      allow(Account.current).to receive(:complex_incident_form?).and_return(false)
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView).to receive(:template_params).and_return(template_params_data)
      expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal.new(params: open_ticket_params).call.keys).to match_array([:type, :view])
    end

    it 'returns simple form for inc ticket in slack for requester with department field' do
      requester = add_new_user(@account)
      requester.helpdesk_agent = false
      requester.save!
      requester.make_current
      dep_field = Account.current.ticket_fields.find_by(field_type: 'default_department')
      dep_field.required_in_portal = true
      dep_field.save
      template_params_data = { parent_thread_id: 12345678123, group_id: 123, trace_id: 1234, scope: 'GROUP', ticket_fields: Account.current.ticket_fields.where(required_in_portal: true) }
      # stub
      allow(Account.current).to receive(:complex_incident_form?).and_return(false)
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView).to receive(:template_params).and_return(template_params_data)
      expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal.new(params: open_ticket_params).call.keys).to match_array([:type, :view])
    end
  end

  context 'when esm enabled' do
    let(:time_now) { Time.zone.now }
    before do
      @account.make_current
      @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @primary_ws = Workspace.primary_workspace
      Workspace.current.ticket_fields.reload
      Workspace.current.clear_ticket_fields_from_cache
      Timecop.freeze(time_now)
      @account.clear_ticket_fields_from_cache
    end

    after do
      Timecop.return
    end

    context 'when account has multiple workspaces' do
      context 'workspace is selected' do
        it 'sets the workspace from the state values ' do
          begin
            @secondary_ws = create_workspaces({ primary: false, name: 'HR' })
            populate_default_workspace_field
            allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
            incident_fields_double = instance_double('ServiceBot::IncidentFields')
            allow(ServiceBot::IncidentFields).to receive(:new).and_return(incident_fields_double)
            allow(incident_fields_double).to receive(:call).and_return([])
            allow_any_instance_of(Account).to receive(:complex_incident_form?).with(channel: :slack, workspace_id: 'T029NCQJDAA').and_return(false)
            workspace_state = { "workspace_id": { "FS_SERVICE_BOT_TICKET_WORKSPACE_FIELD_CHANGED_IN_GROUP": { "selectedOption": { "text": { "emoji": true, "text": 'HR', "type": 'plain_text' }, "value": @secondary_ws.display_id } } } }
            obj = ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal.new(params: open_ticket_params(state_values: workspace_state))
            expect(obj.call).to eq({ type: 'VIEW_UPDATE', view: { 'type' => 'modal', 'callback_id' => 'FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_GROUP', 'private_metadata' => '{"group_id":7839866231326582371,"parent_thread_id":"1628573950.001500","trace_id":null,"response_url":"https://hooks.slack.com/actions/T029NCQJDAA/2376349494481/6aWPDbSX3LRkX3uUDv6FFbsS","is_helpful":null,"ts":null,"channel_id":7839866231326566167,"is_conversation":false,"external_group_id":"C029S4GA5M3","ask_feedback":null,"query_text":"printer issues","conversation_id":null,"channel_unique_id":null,"ext_channel_id":null}', 'title' => { 'type' => 'plain_text', 'text' => 'Raise a Ticket', 'emoji' => true }, 'submit' => { 'type' => 'plain_text', 'text' => 'Submit', 'emoji' => true }, 'close' => { 'type' => 'plain_text', 'text' => 'Cancel', 'emoji' => true }, 'blocks' => [{ 'type' => 'input', 'block_id' => 'workspace_id', 'dispatch_action' => true, 'optional' => true, 'element' => { 'type' => 'static_select', 'placeholder' => { 'type' => 'plain_text', 'text' => 'Pick an option', 'emoji' => true }, 'options' => [{ 'text' => { 'type' => 'plain_text', 'text' => "#{@primary_ws.name}", 'emoji' => true }, 'value' => "#{@primary_ws.display_id}" }, { 'text' => { 'type' => 'plain_text', 'text' => "#{@secondary_ws.name}", 'emoji' => true }, 'value' => "#{@secondary_ws.display_id}" }], 'action_id' => 'FS_SERVICE_BOT_TICKET_WORKSPACE_FIELD_CHANGED_IN_GROUP' }, 'label' => { 'type' => 'plain_text', 'text' => 'Workspace', 'emoji' => true } }] } })
          ensure
            destroy_default_workspace
            @secondary_ws.destroy!
          end
        end
      end
      context 'when workspace field is hidden with workspace preview flag enabled' do
        it 'returns primary workspace ticket fields' do
          begin
            allow_any_instance_of(Account).to receive(:complex_incident_form?).with(channel: :slack, workspace_id: 'T029NCQJDAA').and_return(false)
            @secondary_ws = create_workspaces({ primary: false, name: 'HR', state: Workspace::WORKSPACE_STATE[:draft] })
            populate_default_workspace_field(visible_in_portal: true)
            allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
            allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return([])
            allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView).to receive(:workspace_field_visible?).and_return(false)
            ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal.new(params: open_ticket_params)
            expect(Workspace.current.id).to eq(2)
          ensure
            destroy_default_workspace
            @secondary_ws
          end
        end
      end

      context 'when workspace is not selected' do
        context 'when workspace editable in portal is true' do
          it 'returns global workspace ticket fields' do
            begin
              allow_any_instance_of(Account).to receive(:complex_incident_form?).with(channel: :slack, workspace_id: 'T029NCQJDAA').and_return(false)
              manage_user_role = create_role(name: Faker::Name.name, privilege_list: %w(work_on_projects view_manage_project_task_reports manage_own_projects admin_tasks manage_tickets reply_ticket view_admin create_changes edit_changes))
              @agent = add_test_agent(@account, role: manage_user_role.id).make_current
              @secondary_ws = create_workspaces({ primary: false, name: 'HR' })
              populate_default_workspace_field(visible_in_portal: true, editable_in_portal: true)
              allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
              allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return([])
              obj = ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal.new(params: open_ticket_params)
              expect(obj.call).to eq({ type: 'VIEW_UPDATE', view: { 'blocks' => [{ 'block_id' => 'workspace_id', 'dispatch_action' => true, 'element' => { 'action_id' => '{"action_id":"FS_SERVICE_BOT_TICKET_WORKSPACE_FIELD_CHANGED_IN_GROUP","field_type":"static_select-action"}', 'options' => [{ 'text' => { 'emoji' => true, 'text' => "#{@primary_ws.name}", 'type' => 'plain_text' }, 'value' => "#{@primary_ws.display_id}" }, { 'text' => { 'emoji' => true, 'text' => "#{@secondary_ws.name}", 'type' => 'plain_text' }, 'value' => "#{@secondary_ws.display_id}" }], 'placeholder' => { 'emoji' => true, 'text' => 'Pick an option', 'type' => 'plain_text' }, 'type' => 'static_select' }, 'label' => { 'emoji' => true, 'text' => 'Workspace', 'type' => 'plain_text' }, 'optional' => true, 'type' => 'input' }], 'callback_id' => 'FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_GROUP', 'close' => { 'emoji' => true, 'text' => 'Cancel', 'type' => 'plain_text' }, 'private_metadata' => '{"group_id":7839866231326582371,"parent_thread_id":"1628573950.001500","trace_id":null,"response_url":"https://hooks.slack.com/actions/T029NCQJDAA/2376349494481/6aWPDbSX3LRkX3uUDv6FFbsS","is_helpful":null,"ts":null,"channel_id":7839866231326566167,"is_conversation":false,"external_group_id":"C029S4GA5M3","ask_feedback":null,"query_text":"printer issues","conversation_id":null,"channel_unique_id":null,"ext_channel_id":null}', 'submit' => { 'emoji' => true, 'text' => 'Submit', 'type' => 'plain_text' }, 'title' => { 'emoji' => true, 'text' => 'Raise a Ticket', 'type' => 'plain_text' }, 'type' => 'modal' } })
            ensure
              destroy_default_workspace
              @secondary_ws.destroy!
            end
          end
        end

        context 'when workspace editable in portal is false' do
          it 'returns primary workspace ticket fields without workspace dropdown field' do
            begin
              @secondary_ws = create_workspaces({ primary: false, name: 'HR' })
              populate_default_workspace_field(visible_in_portal: true, editable_in_portal: false)
              allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
              allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return([]) # assuming no fields are returned
              allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView).to receive(:workspace_field_visible?).and_return(false)
              allow_any_instance_of(Account).to receive(:complex_incident_form?).with(channel: :slack, workspace_id: 'T029NCQJDAA').and_return(false)
              response = ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal.new(params: open_ticket_params).call
              expected = default_response.dup
              actual = response.dup
              expected[:view]['private_metadata'] = JSON.parse(expected[:view]['private_metadata'].tr("'", '"'))
              actual[:view]['private_metadata'] = JSON.parse(actual[:view]['private_metadata'])
              expect(actual).to eq(expected)
            ensure
              destroy_default_workspace
              @secondary_ws.destroy!
            end
          end
        end

        context 'when workspace visible_in_portal is false' do
          it 'returns primary workspace ticket fields without workspace dropdown field' do
            begin
              @secondary_ws = create_workspaces({ primary: false, name: 'HR' })
              populate_default_workspace_field(visible_in_portal: false, editable_in_portal: true)
              allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::RaiseTicket::SimpleView).to receive(:workspace_field_visible?).and_return(false)
              allow_any_instance_of(Workspace).to receive(:multi_workspace_mode?).and_return(true)
              allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return([]) # assuming no fields are returned
              allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal).to receive(:complex_form?).and_return(false)
              allow_any_instance_of(Account).to receive(:complex_incident_form?).with(channel: :slack, workspace_id: 'T029NCQJDAA').and_return(false)
              response = ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal.new(params: open_ticket_params).call
              expected = default_response.dup
              actual = response.dup
              expected[:view]['private_metadata'] = JSON.parse(expected[:view]['private_metadata'].tr("'", '"'))
              actual[:view]['private_metadata'] = JSON.parse(actual[:view]['private_metadata'])
              expect(actual).to eq(expected)
            ensure
              destroy_default_workspace
              @secondary_ws.destroy!
            end
          end
        end
      end
    end

    context 'when account has single workspace' do
      it 'returns primary workspace ticket fields' do
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
        allow(Workspace).to receive(:single_workspace_mode).and_return(true)
        allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return([]) # assuming no fields are returned
        allow_any_instance_of(Account).to receive(:complex_incident_form?).with(channel: :slack, workspace_id: 'T029NCQJDAA').and_return(false)
        response = ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal.new(params: open_ticket_params).call
        expected = default_response.dup
        actual = response.dup
        expected[:view]['private_metadata'] = JSON.parse(expected[:view]['private_metadata'].tr("'", '"'))
        actual[:view]['private_metadata'] = JSON.parse(actual[:view]['private_metadata'])
        expect(actual).to eq(expected)
      end
    end

    context 'when account has single workspace mode false' do
      it 'returns primary workspace ticket fields' do
        allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(false)
        allow_any_instance_of(Account).to receive(:single_workspace_mode).and_return(false)
        allow_any_instance_of(ServiceBot::IncidentFields).to receive(:call).and_return([]) # assuming no fields are returned
        allow_any_instance_of(Account).to receive(:complex_incident_form?).with(channel: :slack, workspace_id: 'T029NCQJDAA').and_return(false)
        response = ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal.new(params: open_ticket_params).call
        expected = default_response.dup
        actual = response.dup
        expected[:view]['private_metadata'] = JSON.parse(expected[:view]['private_metadata'].tr("'", '"'))
        actual[:view]['private_metadata'] = JSON.parse(actual[:view]['private_metadata'])
        expect(actual).to eq(expected)
      end
    end

    before do
      @account.clear_ticket_fields_from_cache
    end
  end

  context 'when ticket fields label has special characters' do
    context 'when department ticket field has special characters' do
      it 'returns simple form for inc ticket in slack for agents with department field' do
        add_new_user(@account).make_current
        expected_output = { type: 'VIEW_UPDATE', view: { 'blocks' => [{ 'block_id' => 'department', 'element' => { 'action_id' => 'static_select-action', 'option_groups' => [{ 'label' => { 'text' => 'All Departments', 'type' => 'plain_text' }, 'options' => [] }], 'placeholder' => { 'emoji' => true, 'text' => 'Pick an option', 'type' => 'plain_text' }, 'type' => 'static_select' }, 'label' => { 'emoji' => true, 'text' => "Department //\\//\\%,,''''or 'I dont know'", 'type' => 'plain_text' }, 'optional' => false, 'type' => 'input' }], 'callback_id' => 'FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_GROUP', 'close' => { 'emoji' => true, 'text' => 'Cancel', 'type' => 'plain_text' }, 'private_metadata' => '{"group_id":7839866231326582371,"parent_thread_id":"1628573950.001500","trace_id":null,"response_url":"https://hooks.slack.com/actions/T029NCQJDAA/2376349494481/6aWPDbSX3LRkX3uUDv6FFbsS","is_helpful":null,"ts":null,"channel_id":7839866231326566167,"is_conversation":false,"external_group_id":"C029S4GA5M3","ask_feedback":null,"query_text":"printer issues","conversation_id":null,"channel_unique_id":null,"ext_channel_id":null}', 'submit' => { 'emoji' => true, 'text' => 'Submit', 'type' => 'plain_text' }, 'title' => { 'emoji' => true, 'text' => 'Raise a Ticket', 'type' => 'plain_text' }, 'type' => 'modal' } }
        dep_field = Account.current.ticket_fields.find_by(field_type: 'default_department')
        dep_field.required = true
        dep_field.label_in_portal = "Department //\\\//\\%%,,''''or 'I dont know'"
        dep_field.save
        Account.current.ticket_fields.custom_fields.destroy_all
        allow_any_instance_of(Account).to receive(:complex_incident_form?).and_return(false)
        allow(ServiceBot::IncidentFields).to receive(:new).with(requester_scope: anything, skipped_fields: anything, default_fields: anything, channel: anything).and_return(double('Fields', call: [dep_field]))
        expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal.new(params: open_ticket_params).call).to eq(expected_output)
      end
    end

    context 'when group ticket field has special characters' do
      it 'returns simple form for inc ticket in slack for agents with group field' do
        current_time = Time.zone.now
        add_new_user(@account).make_current
        @account.groups.reload.destroy
        @account.groups.destroy_all
        group = create_group_with_agents(@account, { name: "group name with special characters ///||\\\ " " '''" })
        Timecop.freeze(current_time)
        expected_output = { type: 'VIEW_UPDATE', view: { 'blocks' => [{ 'block_id' => 'group', 'dispatch_action' => true, 'element' => { 'action_id' => "{\"action_id\":\"FS_SERVICE_BOT_TICKET_GROUP_FIELD_CHANGED_IN_GROUP\",\"hash\":#{current_time.to_i},\"field_type\":\"static_select-action\"}", 'option_groups' => [{ 'label' => { 'text' => 'All Groups', 'type' => 'plain_text' }, 'options' => [{ 'text' => { 'emoji' => true, 'text' => "group name with special characters ///||\\  '''", 'type' => 'plain_text' }, 'value' => group.id.to_s }] }], 'placeholder' => { 'emoji' => true, 'text' => 'Pick an option', 'type' => 'plain_text' }, 'type' => 'static_select' }, 'label' => { 'text' => "Group //\\//\\%,,''''or 'I dont know'", 'type' => 'plain_text' }, 'type' => 'input' }], 'callback_id' => 'FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_GROUP', 'close' => { 'emoji' => true, 'text' => 'Cancel', 'type' => 'plain_text' }, 'private_metadata' => '{"group_id":7839866231326582371,"parent_thread_id":"1628573950.001500","trace_id":null,"response_url":"https://hooks.slack.com/actions/T029NCQJDAA/2376349494481/6aWPDbSX3LRkX3uUDv6FFbsS","is_helpful":null,"ts":null,"channel_id":7839866231326566167,"is_conversation":false,"external_group_id":"C029S4GA5M3","ask_feedback":null,"query_text":"printer issues","conversation_id":null,"channel_unique_id":null,"ext_channel_id":null}', 'submit' => { 'emoji' => true, 'text' => 'Submit', 'type' => 'plain_text' }, 'title' => { 'emoji' => true, 'text' => 'Raise a Ticket', 'type' => 'plain_text' }, 'type' => 'modal' } }
        field = Account.current.ticket_fields.find_by(field_type: 'default_group')
        field.required = true
        field.label_in_portal = "Group //\\\//\\%%,,''''or 'I dont know'"
        field.save
        @account.ticket_fields.custom_fields.destroy_all
        allow_any_instance_of(Account).to receive(:complex_incident_form?).and_return(false)
        allow(ServiceBot::IncidentFields).to receive(:new).with(requester_scope: anything, skipped_fields: anything, default_fields: anything, channel: anything).and_return(double('Fields', call: [field]))
        ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal.new(params: open_ticket_params).call
        expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal.new(params: open_ticket_params).call).to eq(expected_output)
      ensure
        Timecop.return
      end
    end

    context 'when group ticket field is present and current workspace is set to global' do
      it 'returns simple form for incident ticket with group ticket field having current account groups' do
        current_time = Time.zone.now
        @agent.make_current
        @account.groups.reload.destroy
        @account.groups.destroy_all
        allow_any_instance_of(Account).to receive_messages(multi_workspace_mode?: true, complex_incident_form?: false)
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
        allow(Workspace).to receive(:fetch_accessible_workspace_ids).and_return([2, 3])
        workspace1 = Account.current.workspaces.where({ template_type: Workspace::TEMPLATE_TYPE[:global], display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }).first.make_current
        group1 = create_group_with_agents(@account, { name: 'group 1', workspace_id: workspace1.display_id })
        group2 = create_group_with_agents(@account, { name: 'group 2', workspace_id: workspace1.display_id })
        Timecop.freeze(current_time)
        field = Account.current.ticket_fields.find_by(field_type: 'default_group')
        field.required = true
        field.save
        @account.ticket_fields.custom_fields.destroy_all
        allow(ServiceBot::IncidentFields).to receive(:new).with(requester_scope: anything, skipped_fields: anything, default_fields: anything, channel: anything).and_return(double('Fields', call: [field]))
        ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal.new(params: open_ticket_params).call
        expect([group1, group2]).to eq(Workspace.current.groups_from_cache)
      ensure
        Timecop.return
      end
    end

    context 'when group field is present and current workspace is set to primary' do
      it 'returns simple form for incident ticket with group ticket field having current workspace groups' do
        current_time = Time.zone.now
        add_new_user(@account).make_current
        @account.groups.reload.destroy
        @account.groups.destroy_all
        workspace1 = create_workspaces({ name: 'HR' })
        workspace2 = Workspace.primary_workspace.make_current
        allow_any_instance_of(Account).to receive_messages(multi_workspace_mode?: false, complex_incident_form?: false, workspaces_from_cache_by_display_ids: workspace2.display_id)
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
        allow_any_instance_of(Account).to receive(:complex_incident_form?).with(channel: :slack, workspace_id: 'T029NCQJDAA').and_return(false)
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        create_group_with_agents(@account, { name: 'group 1', workspace_id: workspace1.display_id })
        group2 = create_group_with_agents(@account, { name: 'group 2', workspace_id: workspace2.display_id })
        Timecop.freeze(current_time)
        field = Account.current.ticket_fields.find_by(field_type: 'default_group')
        field.required = true
        field.save
        @account.ticket_fields.custom_fields.destroy_all
        allow(ServiceBot::IncidentFields).to receive(:new).with(requester_scope: anything, skipped_fields: anything, default_fields: anything, channel: anything).and_return(double('ServiceBot::IncidentFields', call: [field]))
        expect(ServiceBot::ExperienceHandler::Slack::RaiseTicket::OpenTicketModal.new(params: open_ticket_params).call).to eq(group_ticket_field_primary_ws_response({current_time: current_time, group2: group2 }))
      ensure
        Timecop.return
      end
    end
  end

  describe '#thread_incident_view' do
    let(:servicebot_thread) { double('ServicebotThread', present?: true, threadable: double('Threadable', human_display_id: '#INC-1', support_url: 'https://localhost.freshservice-dev.com/support/tickets/1')) }
    let(:open_ticket_modal) { described_class.new(params: open_ticket_params) }
    it 'calls thread_incident_view when servicebot_thread is present' do
      @agent.make_current
      allow(open_ticket_modal).to receive(:servicebot_thread).and_return(servicebot_thread)
      allow(servicebot_thread).to receive(:present?).and_return(true)
      expect(open_ticket_modal).to receive(:thread_incident_view)
      open_ticket_modal.send(:incident_view)
    end
    it 'returns the expected hash when servicebot_thread is present' do
      @agent.make_current
      allow(open_ticket_modal).to receive(:servicebot_thread).and_return(servicebot_thread)
      expected_hash = {type: 'VIEW_UPDATE', view: {'type' => 'modal', 'title' => {'type' => 'plain_text', 'text' => 'Create Ticket', 'emoji' => true}, 'close' => {'type' => 'plain_text', 'text' => 'Close', 'emoji' => true}, 'blocks' => [{'type' => 'section', 'text' => {'type' => 'mrkdwn', 'text' => 'Ticket is already created for following thread: <https://localhost.freshservice-dev.com/support/tickets/1|#INC-1>'}}]}}
      expect(open_ticket_modal.send(:thread_incident_view)).to eq(expected_hash)
    end
  end

  def populate_default_workspace_field(visible_in_portal: true, editable_in_portal: true)
    ws_field = seed_workspace_field(Account.current, { type: 'ticket' })
    ws_field.visible_in_portal = visible_in_portal
    ws_field.editable_in_portal = editable_in_portal
    ws_field.save
  end

  def destroy_default_workspace
    @account.ticket_fields.find_by(field_type: 'default_workspace').destroy!
  end
end
