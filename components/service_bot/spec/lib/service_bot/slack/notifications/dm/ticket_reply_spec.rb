# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::Slack::Notifications::Dm::TicketReply do
  include TicketHelper
  include NoteHelper

  before do
    @requester = add_new_user(@account, { active: true })
    @requester.make_current
    allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return({})
  end

  def build_template(params)
    { "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => I18n.t("answer_bot.templates.ticket_#{params[:note_type]}_requester", doer: @agent.name) } }, { "type" => "section", "text" => { "type" => "mrkdwn", "text" => "<#{params[:notable][:ticket_link]}|*[#{params[:notable][:human_display_id]}]*>" } }, { "type" => "section", "text" => { "type" => "mrkdwn", "text" => "*#{params[:notable][:subject]}*" } }, { "type" => "section", "text" => { "type" => "mrkdwn", "text" => "#{":speech_balloon: " if params[:note_type] == 'reply'}*#{params[:note_type_text]}:*\n #{params[:body]}" } }, { "type" => "actions", "elements" => [{ "type" => "button", "text" => { "type" => "plain_text", "text" => I18n.t("answer_bot.templates.conversation_reply"), "emoji" => true }, "action_id" => "FS_SERVICE_BOT_OPEN_REPLY_MODAL_IN_DM", "value" => "{\"ticket_id\":#{ticket[:display_id]}}" }] }] }
  end

  def build_template_with_approval_status(params)
    { "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => I18n.t("answer_bot.templates.ticket_#{params[:note_type]}_requester", doer: @agent.name) } }, { "type" => "section", "text" => { "type" => "mrkdwn", "text" => "<#{params[:notable][:ticket_link]}|*[#{params[:notable][:human_display_id]}]*>" } }, { "type" => "section", "text" => { "type" => "mrkdwn", "text" => "*#{params[:notable][:subject]}*" } }, { "type" => "section", "text" => { "type" => "mrkdwn", "text" => "#{":speech_balloon: " if params[:note_type] == 'reply'}*#{params[:note_type_text]}:*\n #{params[:body]}" } }, { "type" => "actions", "elements" => [{ "type" => "button", "text" => { "type" => "plain_text", "text" => I18n.t("answer_bot.templates.conversation_reply"), "emoji" => true }, "action_id" => "FS_SERVICE_BOT_OPEN_REPLY_MODAL_IN_DM", "value" => "{\"ticket_id\":#{ticket[:display_id]}}" }, {"type" => "button", "text" => {"type" => "plain_text", "text" => "Approval status", "emoji" => true}, "action_id" => "FS_SERVICE_BOT_SLACK_OPEN_APPROVAL_STATUS_MODAL_IN_DM", "value" => "{\"ticket_id\":#{ticket[:display_id]}}"}] }] }
  end

  def build_template_with_update(params)
    { "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => I18n.t("answer_bot.templates.ticket_#{params[:note_type]}_requester", doer: @agent.name) } }, { "type" => "section", "text" => { "type" => "mrkdwn", "text" => "<#{params[:notable][:ticket_link]}|*[#{params[:notable][:human_display_id]}]*>" } }, { "type" => "section", "text" => { "type" => "mrkdwn", "text" => "*#{params[:notable][:subject]}*" } }, { "type" => "section", "text" => { "type" => "mrkdwn", "text" => "#{":speech_balloon: " if params[:note_type] == 'reply'}*#{params[:note_type_text]}:*\n #{params[:body]}" } }, { "type" => "actions", "elements" => [{ "type" => "button", "text" => { "type" => "plain_text", "text" => I18n.t("answer_bot.templates.conversation_reply"), "emoji" => true }, "action_id" => "FS_SERVICE_BOT_OPEN_REPLY_MODAL_IN_DM", "value" => "{\"ticket_id\":#{ticket[:display_id]}}" }, { "type" => "button", "text" => { "type" => "plain_text", "text" => I18n.t("answer_bot.templates.update_properties") , "emoji" => true }, "action_id" => "FS_SERVICE_BOT_SLACK_OPEN_UPDATE_TICKET_MODAL_IN_DM", "value" => "{\"ticket_id\":#{ticket[:display_id]}}" }] }] }
  end

  def ticket
    @_ticket ||= create_ticket({ requester_id: @requester.id, responder_id: @agent.id })
  end

  context 'when note type is ticket note' do
    it 'should generate ticket note template' do
      note = create_note({ source: 2, ticket_id: ticket.id, user_id: @agent.id, body: 'happy' })
      ticket_type_note = ServiceBot::Slack::Notifications::Dm::TicketReply.new(params: { object_id: note.id, options: { doer_id: @agent.id } })
      ticket_note_template = ticket_type_note.send(:reply_payload).dig(:body, "SLACK")
      expect(ticket_note_template).to eq(build_template(  note.as_blueprint(view: :service_bot_ticket_note).deep_symbolize_keys! ))
      ticket_type_note.call
    end
  end

  context 'when note type is ticket document note' do
    it 'should generate ticket note template' do
      note = create_note({ source: 7, ticket_id: ticket.id, user_id: @agent.id, body: 'happy' })
      ticket_type_note = ServiceBot::Slack::Notifications::Dm::TicketReply.new(params: { object_id: note.id, options: { doer_id: @agent.id } })
      ticket_note_template = ticket_type_note.send(:reply_payload).dig(:body, "SLACK")
      expect(ticket_note_template.keys.length).to eq(1)
    end
  end

  context 'when note type is ticket document note - with attachment' do
    it 'should generate ticket note template' do
      slack_app = double('Integrations::InstalledApplication', configs: {'inputs' => {'version' => 3}})
      allow_any_instance_of(Account).to receive_message_chain(:current, :slack_app).and_return(slack_app)
      allow_any_instance_of(Helpdesk::Attachment).to receive(:attachment_has_virus?).and_return(false)
      file1 = fixture_file_upload('image33kb.jpg', 'image/jpg')
      note = create_note(user_id: @agent.id, ticket_id: ticket.id, source: 7, attachments: [{resource: file1, description: Faker::Lorem.characters(number: 10)}])
      Catalog::RequestedDocument.upsert({ template_id: 1, user_id: @agent.id, note_id: note.id, active: true, requested_item_id: ticket.id })
      ticket_type_note = ServiceBot::Slack::Notifications::Dm::TicketReply.new(params: { object_id: note.id, options: { doer_id: @agent.id } })
      ticket_note_template = ticket_type_note.send(:reply_payload).dig(:body, "SLACK")
      expect(ticket_note_template.keys.length).to eq(1)
      ticket_type_note.call
    end
  end

  context 'when note type is ticket document note - with attachment and multi_slack_workspace enabled' do
    it 'should generate ticket note template for that workspace' do
      slack_app = double('Integrations::InstalledApplication')
      allow(Account.current).to receive(:slack_app).and_return(slack_app)
      workspace_resource = double('Integrations::IntegratedResource', config_data: {version: '3'}, remote_integratable_id: 'ABCD1234')
      allow(slack_app).to receive_message_chain(:integrated_resources, :find_by).with(remote_integratable_id: 'ABCD1234').and_return(workspace_resource)
      allow_any_instance_of(ServiceBot::Slack::WorkspaceResource).to receive(:new).with(workspace_id: 'ABCD1234').and_return(workspace_resource)
      allow_any_instance_of(Helpdesk::Attachment).to receive(:attachment_has_virus?).and_return(false)
      file1 = fixture_file_upload('image33kb.jpg', 'image/jpg')
      note = create_note(user_id: @agent.id, ticket_id: ticket.id, source: 7, attachments: [{resource: file1, description: Faker::Lorem.characters(number: 10)}])
      Catalog::RequestedDocument.upsert({ template_id: 1, user_id: @agent.id, note_id: note.id, active: true, requested_item_id: ticket.id })
      ticket_type_note = ServiceBot::Slack::Notifications::Dm::TicketReply.new(params: { object_id: note.id, options: { doer_id: @agent.id , workspace_id: 'ABCD1234'} })
      ticket_note_template = ticket_type_note.send(:reply_payload).dig(:body, "SLACK")
      expect(ticket_note_template.keys.length).to eq(1)
      ticket_type_note.call
    end
  end

  context 'when note type is ticket reply' do
    it 'should generate ticket reply template' do
      note = create_note({ source: 0, ticket_id: ticket.id, user_id: @agent.id, body: 'happy' })
      ticket_type_reply = ServiceBot::Slack::Notifications::Dm::TicketReply.new(params: { object_id: note.id, options: { doer_id: @agent.id } })
      ticket_reply_template = ticket_type_reply.send(:reply_payload).dig(:body, "SLACK")
      expect(ticket_reply_template).to eq(build_template(  note.as_blueprint(view: :service_bot_ticket_note).deep_symbolize_keys! ))
    end
  end

  context 'when ticket contains approval' do
    it 'should generate template with approval status button' do
      note = create_note({ source: 0, ticket_id: ticket.id, user_id: @agent.id, body: 'happy' })
      ticket_type_reply =ServiceBot::Slack::Notifications::Dm::TicketReply.new(params: { object_id: note.id, options: { doer_id: @agent.id } })
      allow_any_instance_of(ServiceBot::Actions::ButtonsHelper).to receive(:show_ticket_approval_status?).and_return(true)
      ticket_reply_template = ticket_type_reply.send(:reply_payload).dig(:body, "SLACK")
      expect(ticket_reply_template).to eq(build_template_with_approval_status(note.as_blueprint(view: :service_bot_ticket_note).deep_symbolize_keys!))
    end
  end

  context 'when user have ticket update permission' do
    it 'should generate template with update  button' do
      note = create_note({ source: 0, ticket_id: ticket.id, user_id: @agent.id, body: 'happy' })
      ticket_type_reply = ServiceBot::Slack::Notifications::Dm::TicketReply.new(params: { object_id: note.id, options: { doer_id: @agent.id } })
      allow_any_instance_of(ServiceBot::Actions::ButtonsHelper).to receive(:update_properties_access?).and_return(true)
      ticket_reply_template = ticket_type_reply.send(:reply_payload).dig(:body, "SLACK")
      expect(ticket_reply_template).to eq(build_template_with_update(note.as_blueprint(view: :service_bot_ticket_note).deep_symbolize_keys!))
    end
  end

  context 'when ticket is invalid' do
    it 'should be nil' do
      ticket_reply = ServiceBot::Slack::Notifications::Dm::TicketReply.new(params: { object_id: nil, options: { doer_id: @agent.id } })
      ticket_reply.call.should be_nil
    end
  end

  describe 'auto ticket creation tag check' do
    context 'when ticket is an auto-created ticket with matching tag' do
      it 'should skip sending notification' do
        auto_ticket_tag = 'auto_ticket_slack'
        handover_config = { SLACK: { ticket_tag: auto_ticket_tag } }
        allow(Config).to receive(:agent_handover_links).and_return(double(config: handover_config))
        allow_any_instance_of(Account).to receive(:mee_slack_auto_ticket_creation?).and_return(true)

        fresh_ticket = create_ticket({ requester_id: @requester.id, responder_id: @agent.id })
        fresh_ticket.tags.create!(name: auto_ticket_tag)
        note = create_note({ source: 0, ticket_id: fresh_ticket.id, user_id: @agent.id, body: 'happy' })

        ticket_reply = ServiceBot::Slack::Notifications::Dm::TicketReply.new(params: { object_id: note.id, options: { doer_id: @agent.id } })

        expect(ServiceBot::Actions::PostMessage).not_to receive(:new)
        expect(ticket_reply.call).to be_nil
      end
    end

    context 'when mee_slack_auto_ticket_creation is enabled but ticket does not have matching tag' do
      it 'should send notification when ticket has no tags' do
        handover_config = { SLACK: { ticket_tag: 'auto_ticket_slack' } }
        allow(Config).to receive(:agent_handover_links).and_return(double(config: handover_config))
        allow_any_instance_of(Account).to receive(:mee_slack_auto_ticket_creation?).and_return(true)

        fresh_ticket = create_ticket({ requester_id: @requester.id, responder_id: @agent.id })
        note = create_note({ source: 0, ticket_id: fresh_ticket.id, user_id: @agent.id, body: 'happy' })

        ticket_reply = ServiceBot::Slack::Notifications::Dm::TicketReply.new(params: { object_id: note.id, options: { doer_id: @agent.id } })
        expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: true))
        ticket_reply.call
      end

      it 'should send notification when ticket has different tag' do
        handover_config = { SLACK: { ticket_tag: 'auto_ticket_slack' } }
        allow(Config).to receive(:agent_handover_links).and_return(double(config: handover_config))
        allow_any_instance_of(Account).to receive(:mee_slack_auto_ticket_creation?).and_return(true)

        fresh_ticket = create_ticket({ requester_id: @requester.id, responder_id: @agent.id })
        fresh_ticket.tags.create!(name: 'some_other_tag')
        note = create_note({ source: 0, ticket_id: fresh_ticket.id, user_id: @agent.id, body: 'happy' })

        ticket_reply = ServiceBot::Slack::Notifications::Dm::TicketReply.new(params: { object_id: note.id, options: { doer_id: @agent.id } })
        expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: true))
        ticket_reply.call
      end
    end

    context 'when mee_slack_auto_ticket_creation is disabled' do
      it 'should send notification without checking tags' do
        allow_any_instance_of(Account).to receive(:mee_slack_auto_ticket_creation?).and_return(false)

        fresh_ticket = create_ticket({ requester_id: @requester.id, responder_id: @agent.id })
        note = create_note({ source: 0, ticket_id: fresh_ticket.id, user_id: @agent.id, body: 'happy' })

        ticket_reply = ServiceBot::Slack::Notifications::Dm::TicketReply.new(params: { object_id: note.id, options: { doer_id: @agent.id } })
        expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: true))
        ticket_reply.call
      end
    end

    context 'when agent_handover_links config is nil' do
      it 'should send notification and handle nil config gracefully' do
        allow(Config).to receive(:agent_handover_links).and_return(nil)
        allow_any_instance_of(Account).to receive(:mee_slack_auto_ticket_creation?).and_return(true)

        fresh_ticket = create_ticket({ requester_id: @requester.id, responder_id: @agent.id })
        note = create_note({ source: 0, ticket_id: fresh_ticket.id, user_id: @agent.id, body: 'happy' })

        ticket_reply = ServiceBot::Slack::Notifications::Dm::TicketReply.new(params: { object_id: note.id, options: { doer_id: @agent.id } })
        expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: true))
        ticket_reply.call
      end
    end

    context 'when agent_handover_links.config is nil' do
      it 'should send notification and handle nil config gracefully' do
        allow(Config).to receive(:agent_handover_links).and_return(double(config: nil))
        allow_any_instance_of(Account).to receive(:mee_slack_auto_ticket_creation?).and_return(true)

        fresh_ticket = create_ticket({ requester_id: @requester.id, responder_id: @agent.id })
        note = create_note({ source: 0, ticket_id: fresh_ticket.id, user_id: @agent.id, body: 'happy' })

        ticket_reply = ServiceBot::Slack::Notifications::Dm::TicketReply.new(params: { object_id: note.id, options: { doer_id: @agent.id } })
        expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: true))
        ticket_reply.call
      end
    end
  end

  describe '#ticket_tag' do
    it 'handles nil channel_type gracefully' do
      fresh_ticket = create_ticket({ requester_id: @requester.id, responder_id: @agent.id })
      note = create_note({ source: 0, ticket_id: fresh_ticket.id, user_id: @agent.id, body: 'happy' })

      handover_config = { SLACK: { ticket_tag: 'auto_ticket_slack' } }
      allow(Config).to receive(:agent_handover_links).and_return(double(config: handover_config))

      ticket_reply = ServiceBot::Slack::Notifications::Dm::TicketReply.new(params: { object_id: note.id, options: { doer_id: @agent.id } })
      allow(ticket_reply).to receive(:channel_context).and_return({ channel_type: nil })

      expect(ticket_reply.send(:ticket_tag)).to be_nil
    end
  end

  describe '#send_reply_note_notification' do
    context 'when slack_dm_thread_support? is true' do
      context 'when thread_id is present' do
        it 'post to slack_thread_workspace_id' do
          allow_any_instance_of(Account).to receive_messages(va_summarize_enabled?: true, slack_dm_thread_support?: true)
          ticket = create_ticket({ status: 2, requester_id: @agent.id })
          note = create_note({ source: 0, ticket_id: ticket.id, user_id: @agent.id, body: 'happy' })
          ServicebotThread.create(user_id: @agent.id, threadable: ticket, channel: 'slack', thread_id: '1', scope: 'dm_scope', meta: {realm_workspace_id: 'ABCD1234'})
          ticket_reply = ServiceBot::Slack::Notifications::Dm::TicketReply.new(params: { object_id: note.id, options: { doer_id: @agent.id , workspace_id: 'FALLBACK_ID_1234'} })
          expect(ticket_reply.send(:reply_payload)[:realm_thread_id]).to eq('1')
          expect(ticket_reply.send(:reply_payload)[:realm_workspace_id]).to eq('ABCD1234')
        end

        it 'post gen_ai_notification in thread' do
          allow_any_instance_of(Account).to receive_messages(va_summarize_enabled?: true, slack_dm_thread_support?: true)
          ticket = create_ticket({ status: 2, requester_id: @agent.id })
          note = create_note({ source: 0, ticket_id: ticket.id, user_id: @agent.id, body: 'happy' })
          ServicebotThread.create(user_id: @agent.id, threadable: ticket, channel: 'slack', thread_id: '1', scope: 'dm_scope')
          ticket_reply = ServiceBot::Slack::Notifications::Dm::TicketReply.new(params: { object_id: note.id, options: { doer_id: @agent.id } })
          expect(ticket_reply.send(:reply_payload)[:realm_thread_id]).to eq('1')
        end
      end

      context 'when thread_id is not present' do
        it 'post gen_ai_notification in dm' do
          allow_any_instance_of(Account).to receive_messages(va_summarize_enabled?: true, slack_dm_thread_support?: false)
          ticket = create_ticket({ status: 2, requester_id: @agent.id })
          note = create_note({ source: 0, ticket_id: ticket.id, user_id: @agent.id, body: 'happy' })
          ServicebotThread.create(user_id: @agent.id, threadable: ticket, channel: 'slack', thread_id: '1')
          ticket_reply = ServiceBot::Slack::Notifications::Dm::TicketReply.new(params: { object_id: note.id, options: { doer_id: @agent.id } })
          expect(ticket_reply.send(:reply_payload)[:realm_thread_id]).to be_nil
        end

        it 'post to fallback_workspace_id' do
          allow_any_instance_of(Account).to receive_messages(va_summarize_enabled?: true, slack_dm_thread_support?: true)
          ticket = create_ticket({ status: 2, requester_id: @agent.id })
          note = create_note({ source: 0, ticket_id: ticket.id, user_id: @agent.id, body: 'happy' })
          ServicebotThread.create(user_id: @agent.id, threadable: ticket, channel: 'slack', thread_id: '1', scope: 'dm_scope')
          ticket_reply = ServiceBot::Slack::Notifications::Dm::TicketReply.new(params: { object_id: note.id, options: { doer_id: @agent.id , workspace_id: 'FALLBACK_ID_1234'} })
          expect(ticket_reply.send(:reply_payload)[:realm_thread_id]).to eq('1')
          expect(ticket_reply.send(:reply_payload)[:realm_workspace_id]).to eq('FALLBACK_ID_1234')
        end
      end

      describe '#user_handle' do
        context 'when the user is a system user' do
          it 'returns the system user handle' do
            ticket = create_ticket({ status: 2, requester_id: -1 })
            note = create_note({ source: 0, ticket_id: ticket.id, user_id: -1, body: 'happy' })
            ticket_reply = ServiceBot::Slack::Notifications::Dm::TicketReply.new(params: { object_id: note.id, options: { doer_id: -1 } })
            allow(Account).to receive(:current).and_return(double(system_user_from_cache: Account.current.system_user_from_cache))
            expect(ticket_reply.send(:user_handle, Account.current.system_user_from_cache)).to eq('System')
          end
        end
      end
    end
  end
end
