# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb')
RSpec.describe ServiceBot::Msteams::Notifications::Group::TicketReply do
  include TicketHelper
  include NoteHelper
  include ServicebotMappingsHelper

  let(:obj) { described_class }

  before_all do
    @requester = add_new_user(@account, { active: true })
    @agent = add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id })
    @account.main_portal_from_cache.make_current
  end

  describe '#ticket_reply_notification' do
    context 'when reply is added to a ticket' do
      it 'sends ticket reply notification to the channel associated to group' do
        @agent.make_current
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        group_channel_mapping = create_servicebot_mapping(@account, { channel: :msteams })
        ticket = create_ticket({ status: 1, requester_id: @requester.id } , group_channel_mapping.group )
        ticket_note = create_note({ source: ticket.source, ticket_id: ticket.id, user_id: @requester.id })
        ticket_reply_notification = obj.new(params: { object_id: ticket_note.id })
        message_payload = ticket_reply_notification.send(:payload)
        expect(message_payload).to eq(ticket_reply_response({ ticket: ticket, group_id: group_channel_mapping[:external_group_id],
                                                                       note_type: 'Reply' }))
        ticket_reply_notification.call
      end
    end

    context 'when public note is added to a ticket' do
      it 'sends public note notification to the channel associated to group' do
        @agent.make_current
        allow_any_instance_of(Helpdesk::Note).to receive(:incoming).and_return(false)
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        group_channel_mapping = create_servicebot_mapping(@account, { channel: :msteams })
        ticket = create_ticket({ status: 1, requester_id: @requester.id } , group_channel_mapping.group )
        ticket_note = create_note({ source: 2, ticket_id: ticket.id, user_id: @requester.id })
        ticket_reply_notification = obj.new(params: { object_id: ticket_note.id })
        message_payload = ticket_reply_notification.send(:payload)
        expect(message_payload).to eq(ticket_public_note_response({ ticket: ticket, group_id: group_channel_mapping[:external_group_id],
                                                              note_type: 'Public Note' }))
        ticket_reply_notification.call
      end

      it 'sends public note notification to the channel associated to group for contextual_collaboration_note source' do
        @agent.make_current
        allow_any_instance_of(Helpdesk::Note).to receive(:incoming).and_return(false)
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        group_channel_mapping = create_servicebot_mapping(@account, { channel: :msteams })
        ticket = create_ticket({ status: 1, requester_id: @requester.id } , group_channel_mapping.group )
        ticket_note = create_note({ source: 8, ticket_id: ticket.id, user_id: @requester.id })
        ticket_reply_notification = obj.new(params: { object_id: ticket_note.id })
        message_payload = ticket_reply_notification.send(:payload)
        expect(message_payload).to eq(ticket_public_note_response({ ticket: ticket, group_id: group_channel_mapping[:external_group_id],
                                                                    note_type: 'Public Note' }))
        ticket_reply_notification.call
      end
    end

    context 'when private note is added to a ticket' do
      it 'sends private note notification to the channel associated to group' do
        @agent.make_current
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        group_channel_mapping = create_servicebot_mapping(@account, { channel: :msteams })
        ticket = create_ticket({ status: 1, requester_id: @requester.id } , group_channel_mapping.group )
        ticket_note = create_note({ source: 2, ticket_id: ticket.id, user_id: @requester.id, private: true })
        ticket_reply_notification = obj.new(params: { object_id: ticket_note.id })
        message_payload = ticket_reply_notification.send(:payload)
        expect(message_payload).to eq(ticket_private_note_response({ ticket: ticket, group_id: group_channel_mapping[:external_group_id],
                                                              note_type: 'Private Note' }))
        ticket_reply_notification.call
      end

      it 'sends private note notification to the channel associated to group for contextual_collaboration_note source' do
        @agent.make_current
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        group_channel_mapping = create_servicebot_mapping(@account, { channel: :msteams })
        ticket = create_ticket({ status: 1, requester_id: @requester.id } , group_channel_mapping.group )
        ticket_note = create_note({ source: 8, ticket_id: ticket.id, user_id: @requester.id, private: true })
        ticket_reply_notification = obj.new(params: { object_id: ticket_note.id })
        message_payload = ticket_reply_notification.send(:payload)
        expect(message_payload).to eq(ticket_private_note_response({ ticket: ticket, group_id: group_channel_mapping[:external_group_id],
                                                                     note_type: 'Private Note' }))
        ticket_reply_notification.call
      end
    end

    context 'when reply is added to a ticket' do
      it 'sends reply notification to the channel associated to group when source is email' do
        @agent.make_current
        allow_any_instance_of(Helpdesk::Note).to receive(:email?).and_return(true)
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        group_channel_mapping = create_servicebot_mapping(@account, { channel: :msteams })
        ticket = create_ticket({ status: 1, requester_id: @requester.id } , group_channel_mapping.group )
        ticket_note = create_note({ source: 0, ticket_id: ticket.id, user_id: @requester.id, private: true })
        ticket_reply_notification = obj.new(params: { object_id: ticket_note.id })
        message_payload = ticket_reply_notification.send(:payload)
        expect(message_payload).to eq(ticket_reply_response({ ticket: ticket, group_id: group_channel_mapping[:external_group_id],
                                                                     note_type: 'Reply' }))
        ticket_reply_notification.call
      end
    end

    context 'when there is note type is different' do
      it 'it will return null type' do
        group_channel_mapping = create_servicebot_mapping(@account, { channel: :msteams })
        ticket = create_ticket({ status: 1, requester_id: @requester.id } , group_channel_mapping.group )
        ticket_note = create_note({ source: 4, ticket_id: ticket.id, user_id: @requester.id, private: true })
        ticket_reply_notification = obj.new(params: { object_id: ticket_note.id })
        expect(ticket_reply_notification.send(:note_type)).to eq(nil)
      end
    end
  end

  def ticket_status_key_by_name(ticket_status)
    Helpdesk::TicketStatus.status_keys_by_name(Account.current)[ticket_status]
  end

  def ticket_priority_key_by_name(name)
    TicketConstants::PRIORITY_KEYS_BY_TOKEN[name]
  end

  def ticket_reply_response(params)
    ticket = params[:ticket]
    note_type = params[:note_type]
    group_id = params[:group_id]
    {is_markdown: true, body: {"MS_TEAMS" => {"type" => "ADAPTIVE_CARD", "card_info" => {"type" => "AdaptiveCard", "version" => "1.2", "msteams" => {"width" => "Full"}, "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "fallbackText" => "Adaptive card version not supported", "body" => [{"type" => "Container", "separator" => true, "items" => [{"type" => "TextBlock", "text" => "**#{@requester.first_name(strip: true)}** replied to a ticket", "wrap" => true, "horizontalAlignment" => "Left", "separator" => true, "spacing" => "None"}], "style" => "emphasis", "bleed" => true}, {"type" => "Container", "items" => [{"separator" => true, "type" => "Container", "spacing" => "Padding", "horizontalAlignment" => "Left", "items" => [{"type" => "ColumnSet", "columns" => [{"type" => "Column", "items" => [{"type" => "TextBlock", "text" => "[[#INC-#{ticket.display_id}]](https://localhost.freshgenie.com/support/tickets/#{ticket.display_id})", "weight" => "Bolder", "wrap" => true, "size" => "Large", "color" => "Warning"}, {"type" => "TextBlock", "text" => "#{ticket.subject}", "size" => "Medium", "wrap" => true, "weight" => "Bolder", "maxLines" => 2}, {"type" => "TextBlock", "text" => "#{note_type}:", "horizontalAlignment" => "Left", "wrap" => true, "weight" => "Bolder"}, {"type" => "TextBlock", "text" => "Not given.", "horizontalAlignment" => "Left", "wrap" => true}], "width" => 75, "horizontalAlignment" => "Left", "verticalContentAlignment" => "Center"}]}]}]}, {"type" => "Container",  "spacing" => "ExtraLarge", "items" => [{"type" => "ActionSet", "actions" => [{"type" => "Action.Submit", "title" => "Reply to ticket", "data" => {"msteams" => {"type" => "task/fetch"}, "action_id" => "FS_SERVICE_BOT_MSTEAMS_OPEN_CONVERSATION_FORM_IN_GROUP", "ticket_id" => ticket.display_id}}]}]}]}}}, realm: "ms_teams", realm_thread_id: nil, group_id: group_id, act_as: "bot"}
  end

  def ticket_private_note_response(params)
    ticket = params[:ticket]
    note_type = params[:note_type]
    group_id = params[:group_id]
    {is_markdown: true, body: {"MS_TEAMS" => {"type" => "ADAPTIVE_CARD", "card_info" => {"type" => "AdaptiveCard", "version" => "1.2", "msteams" => {"width" => "Full"}, "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "fallbackText" => "Adaptive card version not supported", "body" => [{"type" => "Container", "separator" => true, "items" => [{"type" => "TextBlock", "text" => "**#{@requester.first_name(strip: true)}** added a **private note** ", "wrap" => true, "horizontalAlignment" => "Left", "separator" => true, "spacing" => "None" }], "style" => "emphasis", "bleed" => true}, {"type" => "Container", "items" => [{"separator" => true, "type" => "Container", "spacing" => "Padding", "horizontalAlignment" => "Left", "items" => [{"type" => "ColumnSet", "columns" => [{"type" => "Column", "items" => [{"type" => "TextBlock", "text" => "[[#INC-#{ticket.display_id}]](https://localhost.freshgenie.com/support/tickets/#{ticket.display_id})", "weight" => "Bolder", "wrap" => true, "size" => "Large", "color" => "Warning"}, {"type" => "TextBlock", "text" => "#{ticket.subject}", "size" => "Medium", "wrap" => true, "weight" => "Bolder", "maxLines" => 2}, {"type" => "TextBlock", "text" => "#{note_type}:", "horizontalAlignment" => "Left", "wrap" => true, "weight" => "Bolder"}, {"type" => "TextBlock", "text" => "Not given.", "horizontalAlignment" => "Left", "wrap" => true}], "width" => 75, "horizontalAlignment" => "Left", "verticalContentAlignment" => "Center"}]}]}]}, {"type" => "Container",  "spacing" => "ExtraLarge", "items" => [{"type" => "ActionSet", "actions" => [{"type" => "Action.Submit", "title" => "Reply to ticket", "data" => {"msteams" => {"type" => "task/fetch"}, "action_id" => "FS_SERVICE_BOT_MSTEAMS_OPEN_CONVERSATION_FORM_IN_GROUP", "ticket_id" => ticket.display_id}}]}]}]}}}, realm: "ms_teams", realm_thread_id: nil, group_id: group_id, act_as: "bot"}
  end

  def ticket_public_note_response(params)
    ticket = params[:ticket]
    note_type = params[:note_type]
    group_id = params[:group_id]
    {is_markdown: true, body: {"MS_TEAMS" => {"type" => "ADAPTIVE_CARD", "card_info" => {"type" => "AdaptiveCard", "version" => "1.2", "msteams" => {"width" => "Full"}, "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "fallbackText" => "Adaptive card version not supported", "body" => [{"type" => "Container", "separator" => true, "items" => [{"type" => "TextBlock", "text" => "**#{@requester.first_name(strip: true)}** added a **public note** ", "wrap" => true, "horizontalAlignment" => "Left", "separator" => true, "spacing" => "None" }], "style" => "emphasis", "bleed" => true}, {"type" => "Container", "items" => [{"separator" => true, "type" => "Container", "spacing" => "Padding", "horizontalAlignment" => "Left", "items" => [{"type" => "ColumnSet", "columns" => [{"type" => "Column", "items" => [{"type" => "TextBlock", "text" => "[[#INC-#{ticket.display_id}]](https://localhost.freshgenie.com/support/tickets/#{ticket.display_id})", "weight" => "Bolder", "wrap" => true, "size" => "Large", "color" => "Warning"}, {"type" => "TextBlock", "text" => "#{ticket.subject}", "size" => "Medium", "wrap" => true, "weight" => "Bolder", "maxLines" => 2}, {"type" => "TextBlock", "text" => "#{note_type}:", "horizontalAlignment" => "Left", "wrap" => true, "weight" => "Bolder"}, {"type" => "TextBlock", "text" => "Not given.", "horizontalAlignment" => "Left", "wrap" => true}], "width" => 75, "horizontalAlignment" => "Left", "verticalContentAlignment" => "Center"}]}]}]}, {"type" => "Container",  "spacing" => "ExtraLarge", "items" => [{"type" => "ActionSet", "actions" => [{"type" => "Action.Submit", "title" => "Reply to ticket", "data" => {"msteams" => {"type" => "task/fetch"}, "action_id" => "FS_SERVICE_BOT_MSTEAMS_OPEN_CONVERSATION_FORM_IN_GROUP", "ticket_id" => ticket.display_id}}]}]}]}}}, realm: "ms_teams", realm_thread_id: nil, group_id: group_id, act_as: "bot"}
  end
end
