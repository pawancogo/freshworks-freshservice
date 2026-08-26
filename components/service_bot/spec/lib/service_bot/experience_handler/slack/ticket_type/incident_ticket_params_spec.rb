# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Slack::TicketType::IncidentTicketParams do
  include Ticket::TicketFieldsSpecHelper
  include TicketHelper
  include WorkspaceHelper

  def params
    { "app_users" => [{ "role" => 1, "user_id" => 7839866231326643084, "profile" => { "is_oauth_done" => 1, "timezone" => "Asia/Kolkata", "bot" => false, "profile_id" => 7839866231326643004, "name" => "gnanasuriyan.gnanaoli", "is_bot" => false, "profile_unique_id" => "sample@freshservice.com", "external_user_id" => "U029VB1PUSF" } }], "client" => { "channel_unique_id" => "T029NCQJDAA", "account_id" => 1, "account_domain" => "surya-servicebot-staging-aug-2.freshmrr.com", "account_cname" => "", "org_id" => 342181577263614195, "name" => "surya-freshmrr-service-bot-staging", "owner_application_id" => 3, "channel_id" => 7839866231326566167, "application_id" => 15 }, "action_block" => { "payload_type" => "block_actions", "payload" => { "container" => { "ephemeral" => false, "attachmentId" => nil, "text" => nil, "type" => "message", "messageTs" => "1629101975.001800", "app_unfurl" => false, "channelId" => "D029V5WR1AN" }, "apiAppId" => "A01JPL1QGSK", "enterprise" => nil, "triggerId" => "2368933637543.2328432625350.f4d2ffa0683fee38559c4bc5a0670799", "channel" => { "name" => "directmessage", "id" => "D029V5WR1AN" }, "team" => { "domain" => "suryafreshmrr-gvh1315", "id" => "T029NCQJDAA", "enterpriseId" => nil, "enterpriseName" => nil }, "type" => "block_actions", "message" => { "itemType" => nil, "attachments" => nil, "unfurlLinks" => false, "replyUsersCount" => nil, "hidden" => false, "upload" => false, "purpose" => nil, "channel" => nil, "replyUsers" => nil, "type" => "message", "displayAsBot" => false, "lastRead" => nil, "subscribed" => false, "file" => nil, "starred" => false, "subtype" => nil, "clientMsgId" => nil, "threadBroadcast" => false, "intro" => false, "pinnedTo" => nil, "root" => nil, "latestReply" => nil, "inviter" => nil, "text" => "This content can't be displayed.", "botId" => "B029EE5122K", "locked" => false, "wibblr" => false, "unfurlMedia" => false, "item" => nil, "edited" => nil, "blocks" => [{ "blockId" => "=fn", "text" => { "text" => "*Was this helpful?*", "type" => "mrkdwn", "verbatim" => false }, "type" => "section", "fields" => nil, "accessory" => nil }, { "blockId" => "dgV", "elements" => [{ "confirm" => nil, "actionId" => "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO", "style" => "danger", "text" => { "emoji" => true, "text" => ":thumbsdown: No", "type" => "plain_text" }, "type" => "button", "value" => "{\"action_id\":\"FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO\",\"group_id\":7839866231326582371,\"parent_thread_id\":\"1629101973.002100\",\"trace_id\":\"68f8e2a1-f6ad-4300-990c-02aafdeb9285\",\"query_text\":\" printer issues\"}", "url" => nil }, { "confirm" => nil, "actionId" => "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES", "style" => "primary", "text" => { "emoji" => true, "text" => ":thumbsup: Yes", "type" => "plain_text" }, "type" => "button", "value" => "{\"group_id\":7839866231326582371,\"parent_thread_id\":\"1629101973.002100\",\"trace_id\":\"68f8e2a1-f6ad-4300-990c-02aafdeb9285\",\"query_text\":\" printer issues\"}", "url" => nil }], "type" => "actions" }], "parentUserId" => nil, "team" => "T029NCQJDAA", "xfiles" => nil, "icons" => nil, "botLink" => nil, "replyCount" => nil, "replies" => nil, "files" => nil, "topic" => nil, "reactions" => nil, "botProfile" => nil, "comment" => nil, "threadTs" => nil, "user" => "U02AJQXTMPA", "username" => nil, "ts" => "1629101975.001800" }, "token" => "dummy", "responseUrl" => "https://hooks.slack.com/actions/T029NCQJDAA/2383861933587/ydTBSEoMCqxL3wfu7pFg2TQZ", "view" => nil, "enterpriseInstall" => false, "state" => { "values" => {} }, "user" => { "teamId" => "T029NCQJDAA", "name" => "gnanasuriyan.gnanaoli", "id" => "U029VB1PUSF", "username" => "gnanasuriyan.gnanaoli" }, "actions" => [{ "initialOption" => nil, "initialConversations" => nil, "selectedChannel" => nil, "type" => "button", "selectedDate" => nil, "selectedConversations" => nil, "initialChannel" => nil, "selectedConversation" => nil, "selectedOptions" => nil, "text" => { "emoji" => true, "text" => ":thumbsup: Yes", "type" => "plain_text" }, "placeholder" => nil, "value" => "{\"group_id\":7839866231326582371,\"parent_thread_id\":\"1629101973.002100\",\"trace_id\":\"68f8e2a1-f6ad-4300-990c-02aafdeb9285\",\"query_text\":\" printer issues\"}", "actionTs" => "1629102035.143435", "selectedTime" => nil, "minQueryLength" => nil, "selectedUsers" => nil, "initialConversation" => nil, "selectedChannels" => nil, "selectedUser" => nil, "initialUser" => nil, "selectedOption" => nil, "url" => nil, "initialDate" => nil, "initialUsers" => nil, "blockId" => "dgV", "confirm" => nil, "initialTime" => nil, "initialChannels" => nil, "initialOptions" => nil, "actionId" => "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES" }] }, "action_id" => "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES", "scope" => "DM" }, "channel_type" => "SLACK", "request_id" => "a24ec292-8808-4939-b3c4-bd08317d21f6", "version" => "channel", "id" => "slack", "format" => "json", "controller" => "channel/service_bot/experience", "action" => "create", "experience" => { "app_users" => [{ "role" => 1, "user_id" => 7839866231326643084, "profile" => { "is_oauth_done" => 1, "timezone" => "Asia/Kolkata", "bot" => false, "profile_id" => 7839866231326643004, "name" => "gnanasuriyan.gnanaoli", "is_bot" => false, "profile_unique_id" => "sample@freshservice.com", "external_user_id" => "U029VB1PUSF" } }], "client" => { "channel_unique_id" => "T029NCQJDAA", "account_id" => 1, "account_domain" => "surya-servicebot-staging-aug-2.freshmrr.com", "account_cname" => "", "org_id" => 342181577263614195, "name" => "surya-freshmrr-service-bot-staging", "owner_application_id" => 3, "channel_id" => 7839866231326566167, "application_id" => 15 }, "action_block" => { "payload_type" => "block_actions", "payload" => { "container" => { "ephemeral" => false, "attachmentId" => nil, "text" => nil, "type" => "message", "messageTs" => "1629101975.001800", "app_unfurl" => false, "channelId" => "D029V5WR1AN" }, "apiAppId" => "A01JPL1QGSK", "enterprise" => nil, "triggerId" => "2368933637543.2328432625350.f4d2ffa0683fee38559c4bc5a0670799", "channel" => { "name" => "directmessage", "id" => "D029V5WR1AN" }, "team" => { "domain" => "suryafreshmrr-gvh1315", "id" => "T029NCQJDAA", "enterpriseId" => nil, "enterpriseName" => nil }, "type" => "block_actions", "message" => { "itemType" => nil, "attachments" => nil, "unfurlLinks" => false, "replyUsersCount" => nil, "hidden" => false, "upload" => false, "purpose" => nil, "channel" => nil, "replyUsers" => nil, "type" => "message", "displayAsBot" => false, "lastRead" => nil, "subscribed" => false, "file" => nil, "starred" => false, "subtype" => nil, "clientMsgId" => nil, "threadBroadcast" => false, "intro" => false, "pinnedTo" => nil, "root" => nil, "latestReply" => nil, "inviter" => nil, "text" => "This content can't be displayed.", "botId" => "B029EE5122K", "locked" => false, "wibblr" => false, "unfurlMedia" => false, "item" => nil, "edited" => nil, "blocks" => [{ "blockId" => "=fn", "text" => { "text" => "*Was this helpful?*", "type" => "mrkdwn", "verbatim" => false }, "type" => "section", "fields" => nil, "accessory" => nil }, { "blockId" => "dgV", "elements" => [{ "confirm" => nil, "actionId" => "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO", "style" => "danger", "text" => { "emoji" => true, "text" => ":thumbsdown: No", "type" => "plain_text" }, "type" => "button", "value" => "{\"action_id\":\"FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO\",\"group_id\":7839866231326582371,\"parent_thread_id\":\"1629101973.002100\",\"trace_id\":\"68f8e2a1-f6ad-4300-990c-02aafdeb9285\",\"query_text\":\" printer issues\"}", "url" => nil }, { "confirm" => nil, "actionId" => "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES", "style" => "primary", "text" => { "emoji" => true, "text" => ":thumbsup: Yes", "type" => "plain_text" }, "type" => "button", "value" => "{\"group_id\":7839866231326582371,\"parent_thread_id\":\"1629101973.002100\",\"trace_id\":\"68f8e2a1-f6ad-4300-990c-02aafdeb9285\",\"query_text\":\" printer issues\"}", "url" => nil }], "type" => "actions" }], "parentUserId" => nil, "team" => "T029NCQJDAA", "xfiles" => nil, "icons" => nil, "botLink" => nil, "replyCount" => nil, "replies" => nil, "files" => nil, "topic" => nil, "reactions" => nil, "botProfile" => nil, "comment" => nil, "threadTs" => nil, "user" => "U02AJQXTMPA", "username" => nil, "ts" => "1629101975.001800" }, "token" => "dummy", "responseUrl" => "https://hooks.slack.com/actions/T029NCQJDAA/2383861933587/ydTBSEoMCqxL3wfu7pFg2TQZ", "view" => nil, "enterpriseInstall" => false, "state" => { "values" => {} }, "user" => { "teamId" => "T029NCQJDAA", "name" => "gnanasuriyan.gnanaoli", "id" => "U029VB1PUSF", "username" => "gnanasuriyan.gnanaoli" }, "actions" => [{ "initialOption" => nil, "initialConversations" => nil, "selectedChannel" => nil, "type" => "button", "selectedDate" => nil, "selectedConversations" => nil, "initialChannel" => nil, "selectedConversation" => nil, "selectedOptions" => nil, "text" => { "emoji" => true, "text" => ":thumbsup: Yes", "type" => "plain_text" }, "placeholder" => nil, "value" => "{\"group_id\":7839866231326582371,\"parent_thread_id\":\"1629101973.002100\",\"trace_id\":\"68f8e2a1-f6ad-4300-990c-02aafdeb9285\",\"query_text\":\" printer issues\"}", "actionTs" => "1629102035.143435", "selectedTime" => nil, "minQueryLength" => nil, "selectedUsers" => nil, "initialConversation" => nil, "selectedChannels" => nil, "selectedUser" => nil, "initialUser" => nil, "selectedOption" => nil, "url" => nil, "initialDate" => nil, "initialUsers" => nil, "blockId" => "dgV", "confirm" => nil, "initialTime" => nil, "initialChannels" => nil, "initialOptions" => nil, "actionId" => "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES" }] }, "action_id" => "FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES", "scope" => "DM" }, "channel_type" => "SLACK", "request_id" => "a24ec292-8808-4939-b3c4-bd08317d21f6", "version" => "channel", "id" => "slack" } }
  end

  def nested_field_params(field, picklist_value)
    {
      "scope": "DM",
      "email_id": User.current.email,
      "query_text": "query",
      "state": {
        "#{field.name}": {
          "{\"action_id\":\"FS_SERVICE_BOT_TICKET_NESTED_FIELD_CHANGED_IN_DM\",\"field_type\":\"section_select_field-action\"}": {
            "type": "static_select",
            "selectedOption": {
              "text": {
                "emoji": true,
                "text": "First Choice",
                "type": "plain_text"
              },
              "value": "{\"value\":\"#{picklist_value.value}\",\"id\":#{picklist_value.id}"
            }
          }
        }
      },
      ticket_fields: field
    }.with_indifferent_access
  end

  # rubocop:enable Style/StringLiterals, Layout/SpaceAroundOperators

  context 'different ticket fields giving different parameters' do
      it 'when default requester field is given as input render requester specific field' do
        @agent.make_current
        field = @account.ticket_fields.find_by(field_type: :default_requester)
        expect(ServiceBot::Slack::TicketType::IncidentTicketParams.new(params: params, field: field).call.keys).to match_array([:block_id, :action_id, :label, :required, :initial_value])
      end

      it 'when default requester field is given as input render default description field field' do
        @agent.make_current
        field = @account.ticket_fields.find_by(field_type: :default_description)
        expect(ServiceBot::Slack::TicketType::IncidentTicketParams.new(params: params, field: field).call.keys).to match_array([:block_id, :action_id, :label, :required, :initial_value, :is_conversation])
      end

      it 'when default requester field is given as input render default description field field' do
        @agent.make_current
        field = @account.ticket_fields.find_by(field_type: :default_description)
        expect(ServiceBot::Slack::TicketType::IncidentTicketParams.new(params: params, field: field).call.keys).to match_array([:block_id, :action_id, :label, :required, :initial_value, :is_conversation])
      end

      it 'when default requester field is given as input render default subject field field' do
        @agent.make_current
        field = @account.ticket_fields.find_by(field_type: :default_subject)
        expect(ServiceBot::Slack::TicketType::IncidentTicketParams.new(params: params, field: field).call.keys).to match_array([:block_id, :action_id, :label, :required, :initial_value])
      end

      it 'when default requester field is given as input render custom number field' do
        @agent.make_current
        field = create_custom_field_ticket('number_123', :number)
        field.required = true
        field.save!
        expect(ServiceBot::Slack::TicketType::IncidentTicketParams.new(params: params, field: field).call.keys).to match_array([:block_id, :action_id, :label, :required, :validations])
      end

      it 'when default requester field is given as input render default source field' do
        @agent.make_current
        field = @account.ticket_fields.find_by(field_type: :default_source)
        expect(ServiceBot::Slack::TicketType::IncidentTicketParams.new(params: params, field: field).call.keys).to match_array(['app_users', 'client', 'action_block', 'channel_type', 'request_id', 'version', 'id', 'format', 'controller', 'action', 'experience', :action_id, :block_id, :choice_data, :label, :required, :select_type, :dynamic_dispatch, :field_type, :section_fields])
      end

      it 'when default requester field is given as input render default status field' do
        @agent.make_current
        field = @account.ticket_fields.find_by(field_type: :default_status)
        expect(ServiceBot::Slack::TicketType::IncidentTicketParams.new(params: params, field: field).call.keys).to match_array(['app_users', 'client', 'action_block', 'channel_type', 'request_id', 'version', 'id', 'format', 'controller', 'action', 'experience', :action_id, :block_id, :choice_data, :label, :required, :select_type, :initial_option, :dynamic_dispatch, :field_type, :section_fields])
      end

      it 'when default requester field is given as input render department field' do
        @agent.make_current
        field = @account.ticket_fields.find_by(field_type: :default_department)
        expect(ServiceBot::Slack::TicketType::IncidentTicketParams.new(params: params, field: field).call.keys).to match_array([:action_id, :block_id, :label, :required])
      end

      it 'when default requester field is given as input render custom checkbox field' do
        @agent.make_current
        field = create_custom_field_ticket('checkbox_123', :checkbox)
        field.required = true
        field.save!
        expect(ServiceBot::Slack::TicketType::IncidentTicketParams.new(params: params, field: field).call.keys).to match_array([:action_id, :block_id, :label, :required])
      end

      it 'when default requester field is given as input render custom text field' do
        @agent.make_current
        field = @account.ticket_fields.where(field_type: 'custom_text').first || create_custom_field_ticket('custom_text', :text)
        field.required = true
        expect(ServiceBot::Slack::TicketType::IncidentTicketParams.new(params: params, field: field).call.keys).to match_array([:action_id, :block_id, :label, :required])
      end

      it 'when default requester field is given as input render custom date field' do
        @agent.make_current
        field = create_custom_field_ticket('date_123', :date)
        field.required = true
        field.save!
        expect(ServiceBot::Slack::TicketType::IncidentTicketParams.new(params: params, field: field).call.keys).to match_array([:action_id, :block_id, :label, :required, :time, :time_options])
      end

      it 'when default requester field is given as input render custom paragraph field' do
        @agent.make_current
        field = create_custom_field_ticket('paragraph_123', :paragraph)
        field.required = true
        field.save!
        expect(ServiceBot::Slack::TicketType::IncidentTicketParams.new(params: params, field: field).call.keys).to match_array([:action_id, :block_id, :label, :required])
      end

      it 'when default requester field is given as input render custom decimal field' do
        @agent.make_current
        field = create_custom_field_ticket('decimal_123', :decimal)
        field.required = true
        field.save!
        expect(ServiceBot::Slack::TicketType::IncidentTicketParams.new(params: params, field: field).call.keys).to match_array([:block_id, :action_id, :label, :required, :validations])
      end

      it 'when default workspace field is given as input render default workspace field' do
          @agent.make_current
          ticket_fields = @account.ticket_fields.create(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true)
          field = @account.ticket_fields.find_by(field_type: :default_workspace)
          expect(ServiceBot::Slack::TicketType::IncidentTicketParams.new(params: params, field: field).call.keys).to match_array(['app_users', 'client', 'action_block', 'channel_type', 'request_id', 'version', 'id', 'format', 'controller', 'action', 'experience', :action_id, :block_id, :choice_data, :label, :required, :select_type, :dispatch_action, :dynamic_dispatch, :field_type, :section_fields])
          ensure
            ticket_fields.destroy
        end
    end

  context 'when nested field is selected' do
    it 'returns nested level fields size as 2 for the selected nested field' do
      begin
        @agent.make_current
        field = create_ticket_nested_field({ labels: %w[level1 level2 level3] })
        field[0].required = true
        field[0].save
        expect(ServiceBot::Slack::TicketType::IncidentTicketParams.new(params: params, field: field[0]).call[:field][:nested_fields].size).to eq(1)
      ensure
        field[0].destroy
      end
    end
  end

  context 'when ticket is present and user trying to update the ticket' do
    it 'should render the existing field values (status, priority) of ticket as initial options in the drop down' do
      @agent.make_current
      field = @account.ticket_fields.find_by(field_type: :default_status)
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::CLOSED })
      values = {
        "display_id": ticket.display_id,
        "human_display_id": "INC-#{ticket.display_id}",
        "subject": "What’s wrong with my email?",
        "description": "Hi Team, I have been unable to send any emails since this morning. What’s going on? Regards, Andrea",
        "ticket_fields": field,
        "ticket": ticket
      }
      expect(ServiceBot::Slack::TicketType::IncidentTicketParams.new(params: values, field: field).call[:initial_option][:id]).to eq(ticket.status)
    end
  end

  context 'when ticket is present and user trying to update the ticket' do
    it 'should render the existing field values (status, priority) of ticket as initial options in the drop down for custom field value' do
      @agent.make_current
      field = @account.ticket_fields.find_by(field_type: :default_status)
      allow_any_instance_of(Helpdesk::TicketField).to receive(:is_default_field?).and_return(false)
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::CLOSED })
      values = {
        "display_id": ticket.display_id,
        "human_display_id": "INC-#{ticket.display_id}",
        "subject": "What’s wrong with my email?",
        "description": "Hi Team, I have been unable to send any emails since this morning. What’s going on? Regards, Andrea",
        "ticket_fields": field,
        "ticket": ticket
      }
      expect(ServiceBot::Slack::TicketType::IncidentTicketParams.new(params: values, field: field).call[:action_id]).to eq('static_select-action')
    end
  end

  context 'when custom drop down is selected' do
    context 'when dynamic section is not present' do
      it 'sets action_id to static_select-action' do
        begin
          @agent.make_current
          field = create_dropdown_field({ field_alias: "custom_dropdown", choices: ['First Choice'] })
          field.save
          expect(ServiceBot::Slack::TicketType::IncidentTicketParams.new(params: params, field: field).call[:action_id]).to eq('static_select-action')
        ensure
          field.destroy
        end
      end
    end

    context 'when dynamic section is present and user is agent' do
      it 'sets action_id equal to FS_SERVICE_BOT_TICKET_NESTED_FIELD_CHANGED_IN_DM and section_fields size is 1' do
        begin
          @agent.make_current
          ticket_section_field = create_custom_dropdown_field_and_add_section
          ticket_text_field = create_custom_field_ticket('cf_' + Faker::Lorem.characters(number: 10), :text, { required: true })
          link_custom_field_to_section_field(ticket_section_field, ticket_text_field)
          ticket_section_field.reload
          picklist_value = ticket_section_field.picklist_values.first
          response_values = ServiceBot::Slack::TicketType::IncidentTicketParams.new(params: nested_field_params(ticket_section_field, picklist_value), field: ticket_section_field).call
          expect(response_values[:action_id]).to eq('FS_SERVICE_BOT_TICKET_NESTED_FIELD_CHANGED_IN_DM')
          expect(response_values[:section_fields].size).to eq(1)
        ensure
          ticket_section_field.destroy
          ticket_text_field.destroy
        end
      end

      context 'when user selected option is not present in the state hash' do
        it 'returns section_fields as nil' do
          begin
            @agent.make_current
            custom_dropdown_field1 = create_section_field
            custom_dropdown_field2 = create_section_field
            picklist_value = Helpdesk::PicklistValue.where(pickable_id: custom_dropdown_field2.id, account_id: Account.current.id).first
            response_values = ServiceBot::Slack::TicketType::IncidentTicketParams.new(params: nested_field_params(custom_dropdown_field2, picklist_value), field: custom_dropdown_field1).call
            expect(response_values[:action_id]).to eq('FS_SERVICE_BOT_TICKET_NESTED_FIELD_CHANGED_IN_DM')
            expect(response_values[:section_fields]).to be nil
          ensure
            custom_dropdown_field1.destroy
            custom_dropdown_field2.destroy
          end
        end
      end
    end

    context 'when dynamic section is present and user is requester' do
      it 'action id is equal to FS_SERVICE_BOT_TICKET_NESTED_FIELD_CHANGED_IN_DM and section_fields size is 0 for non mandatory field' do
        begin
          add_new_user(@account).make_current
          field = create_section_field
          picklist_value = Helpdesk::PicklistValue.where(pickable_id: field.id, account_id: Account.current.id).first
          response_values = ServiceBot::Slack::TicketType::IncidentTicketParams.new(params: nested_field_params(field, picklist_value), field: field).call
          expect(response_values[:action_id]).to eq('FS_SERVICE_BOT_TICKET_NESTED_FIELD_CHANGED_IN_DM')
          expect(response_values[:section_fields].size).to eq(0)
        ensure
          field.destroy
        end
      end
    end

    context 'when multi select field is present' do
      it 'field type is set to multi_static_select-action' do
        begin
          @agent.make_current
          field = create_multiselect_dropdown_field({field_alias: "custom_multi_dropdown" })
          response_values = ServiceBot::Slack::TicketType::IncidentTicketParams.new(params: params, field: field).call
          expect(response_values[:field_type]).to eq('multi_static_select-action')
        ensure
          field.destroy
        end
      end
    end
  end

  describe '#default_workspace_dropdown_field_params' do
    let(:scope) { 'DM' }
    let(:workspace_choices) { ['Choice 1', 'Choice 2'] }
    let!(:ticket_fields) { @account.ticket_fields.create!(name: 'workspace_id', label: 'Workspace', label_in_portal: 'Issue related to', description: 'Default Workspace', position: 0, required: true, required_for_closure: true, field_type: 'default_workspace', editable_in_portal: true, visible_in_portal: true) }
    let(:field) { @account.ticket_fields.find_by(field_type: :default_workspace) }

    before do
      allow(subject).to receive(:workspace_choices).and_return(workspace_choices)
      allow(subject).to receive(:dropdown_field_params).and_return({ foo: 'bar' })
    end

    context 'when action_id is create_ticket_servicebot' do
      let(:params) { { action_id: 'create_ticket_servicebot', scope: scope } }

      subject { described_class.new(params: params, field: field) }

      it 'sets action_id to shortcut variant' do
        result = subject.send(:default_workspace_dropdown_field_params)
        expect(result[:action_id]).to eq("FS_SERVICE_BOT_SHORTCUT_TICKET_WORKSPACE_FIELD_CHANGED_IN_#{scope}")
      end
    end

    context 'when action_id is something else' do
      let(:params) { { action_id: 'update_ticket', scope: scope } }

      subject { described_class.new(params: params, field: field) }

      it 'sets action_id to normal variant' do
        result = subject.send(:default_workspace_dropdown_field_params)
        expect(result[:action_id]).to eq("FS_SERVICE_BOT_TICKET_WORKSPACE_FIELD_CHANGED_IN_#{scope}")
      end
    end
  end
end
