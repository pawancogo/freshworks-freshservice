# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ticket::ConversationsController, type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }
  include ConversationsTestHelper
  include ControllerTestHelper
  include TicketHelper
  include Ticket::TicketsTestHelper
  include Ticket::TicketsHelper
  include AttachmentHelper
  include NoteTestHelper
  include WorkspaceHelper
  include EmailConfigsHelper
  include ClientHelper

  before { setup }

  before_all do
    @ticket_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
  end

  def wrap_cname(params)
    { conversation: params }
  end

  def reply_note_params_hash
    body = Faker::Lorem.paragraph
    email = [Faker::Internet.email, Faker::Internet.email]
    bcc_emails = [Faker::Internet.email, Faker::Internet.email]
    email_config = @account.email_configs.where(active: true).first || create_email_config
    params_hash = { body: body, cc_emails: email, bcc_emails: bcc_emails, from_email: email_config.reply_email }
    params_hash
  end

  context 'copilot analytics for reply' do
    before(:example) do
      login_as(@ticket_agent)
    end

    it 'sends suggested_response_accepted event when acknowledgement_generated param is present and roi flag is enabled' do
      stub_private_api
      set_authorization_nil
      Account.current.enable_mee_log_metrics_to_copilot_log!
      parent_ticket = create_ticket(ticket_params_hash)
      allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(true)

      note_params_hash = reply_note_params_hash.merge(id: parent_ticket.display_id, acknowledgement_generated: true)

      expect(Freddy::GenerativeAi::PushToCentral).to receive(:new).with(
        model_properties: hash_including(
          feature_type: 'Reply Suggester',
          action: 'suggested_response_accepted'
        )
      ).and_return(double(call: nil))

      copilot_metrics_instance = instance_double(Copilot::Metrics, call: nil)
      allow(Copilot::Metrics).to receive(:new).and_return(copilot_metrics_instance)

      post :reply, construct_params(note_params_hash)
      assert_response 201

      expect(Copilot::Metrics).to have_received(:new).with(hash_including(type: 'response_suggester', event_type: 'suggested_response_accepted'))
    ensure
      Account.current.clear_mee_log_metrics_to_copilot_log!
      stub_public_api
    end

    it 'sends suggested_response_accepted event when more_info_generated param is present and roi flag is enabled' do
      stub_private_api
      set_authorization_nil
      Account.current.enable_mee_log_metrics_to_copilot_log!
      parent_ticket = create_ticket(ticket_params_hash)
      allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(true)

      note_params_hash = reply_note_params_hash.merge(id: parent_ticket.display_id, more_info_generated: true)

      expect(Freddy::GenerativeAi::PushToCentral).to receive(:new).with(
        model_properties: hash_including(
          feature_type: 'Reply Suggester',
          action: 'suggested_response_accepted'
        )
      ).and_return(double(call: nil))

      copilot_metrics_instance = instance_double(Copilot::Metrics, call: nil)
      allow(Copilot::Metrics).to receive(:new).and_return(copilot_metrics_instance)

      post :reply, construct_params(note_params_hash)
      assert_response 201

      expect(Copilot::Metrics).to have_received(:new).with(hash_including(type: 'response_suggester', event_type: 'suggested_response_accepted'))
    ensure
      Account.current.clear_mee_log_metrics_to_copilot_log!
      stub_public_api
    end

    it 'sends manual_reply event and does not send central event when no AI params are present and roi flag is enabled' do
      stub_private_api
      set_authorization_nil
      Account.current.enable_mee_log_metrics_to_copilot_log!
      parent_ticket = create_ticket(ticket_params_hash)

      note_params_hash = reply_note_params_hash.merge(id: parent_ticket.display_id)

      expect(Freddy::GenerativeAi::PushToCentral).not_to receive(:new)

      copilot_metrics_instance = instance_double(Copilot::Metrics, call: nil)
      allow(Copilot::Metrics).to receive(:new).and_return(copilot_metrics_instance)

      post :reply, construct_params(note_params_hash)
      assert_response 201

      expect(Copilot::Metrics).to have_received(:new).with(hash_including(type: 'response_suggester', event_type: 'manual_reply'))
    ensure
      Account.current.clear_mee_log_metrics_to_copilot_log!
      stub_public_api
    end

    it 'does not send copilot analytics when user does not have copilot abilities' do
      stub_private_api
      set_authorization_nil
      Account.current.enable_mee_log_metrics_to_copilot_log!
      parent_ticket = create_ticket(ticket_params_hash)
      allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(false)

      note_params_hash = reply_note_params_hash.merge(id: parent_ticket.display_id, acknowledgement_generated: true)

      expect(Freddy::CopilotReportsGenerate).not_to receive(:new)

      copilot_metrics_instance = instance_double(Copilot::Metrics, call: nil)
      allow(Copilot::Metrics).to receive(:new).and_return(copilot_metrics_instance)

      post :reply, construct_params(note_params_hash)
      assert_response 201

      expect(Copilot::Metrics).to have_received(:new).with(hash_including(type: 'response_suggester', event_type: 'suggested_response_accepted'))
    ensure
      Account.current.clear_mee_log_metrics_to_copilot_log!
      stub_public_api
    end
  end
end
