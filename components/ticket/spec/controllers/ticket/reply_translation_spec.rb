# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Ticket::ConversationsController, type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }
  include ConversationsTestHelper
  include Ticket::TicketsTestHelper

  before { setup }

  before_all do
    @ticket_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
  end

  def reply_note_params_hash
    body = Faker::Lorem.paragraph
    email = [Faker::Internet.email, Faker::Internet.email]
    bcc_emails = [Faker::Internet.email, Faker::Internet.email]
    email_config = @account.email_configs.where(active: true).first || create_email_config
    params_hash = { body: body, cc_emails: email, bcc_emails: bcc_emails, from_email: email_config.reply_email }
    params_hash
  end

  context '#Ticket reply translation' do
    before do
      stub_private_api
      @agent.make_current
      @ticket_language = 'ar'
      @parent_ticket = create_ticket(ticket_params_hash)
      @parent_ticket.update_ticket_lang(@ticket_language)
    end

    it 'enqueues ReplyTranslationWorker after commit when translation is required' do
      allow(SidekiqWorker).to receive(:enqueue).and_call_original
      allow(SidekiqWorker).to receive(:enqueue).with(Ticket::ReplyTranslationWorker, anything)
      note_params_hash = reply_note_params_hash.merge(id: @parent_ticket.display_id, detected_lang: 'fr', translate_reply: true, translated_body: '<p>Translated content</p>')
      post :reply, construct_params(note_params_hash)
      assert_response 201
      expect(SidekiqWorker).to have_received(:enqueue).with(Ticket::ReplyTranslationWorker, hash_including(:reply_id))
    end

    it 'does not enqueue ReplyTranslationWorker when translation is not required' do
      allow(SidekiqWorker).to receive(:enqueue).and_call_original
      note_params_hash = reply_note_params_hash.merge(id: @parent_ticket.display_id, translate_reply: false)
      post :reply, construct_params(note_params_hash)
      assert_response 201
      expect(SidekiqWorker).not_to have_received(:enqueue).with(Ticket::ReplyTranslationWorker, anything)
    end
  end
end
