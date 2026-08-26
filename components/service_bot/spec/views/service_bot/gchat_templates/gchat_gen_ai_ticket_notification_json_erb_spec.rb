# frozen_string_literal: true

require 'spec_helper'

describe 'gchat_gen_ai_ticket_notification.json.erb', type: :view do
  let(:ticket_reference) { 'Ref line' }
  let(:message) { 'Status message' }

  context 'when parent_thread is true' do
    it 'renders message in the card only (top-level text empty to avoid duplicate GChat bubbles)' do
      params = { parent_thread: true, message: message, ticket_reference: ticket_reference }
      out = SlackBlockKitBuilder.render(params: params, template: :gchat_gen_ai_ticket_notification).deep_symbolize_keys
      expect(out[:text]).to eq('')
      expect(out[:cards].first[:cardId]).to eq('gchatGenAiTicketNotification')
      expect(out[:cards].first.dig(:card, :sections, 0, :widgets, 0, :textParagraph, :text)).to eq(message)
    end
  end

  context 'when parent_thread is false' do
    it 'renders ticket reference and message in the card only' do
      params = { parent_thread: false, message: message, ticket_reference: ticket_reference }
      out = SlackBlockKitBuilder.render(params: params, template: :gchat_gen_ai_ticket_notification).deep_symbolize_keys
      expected_text = "#{ticket_reference}\n#{message}"
      expect(out[:text]).to eq('')
      expect(out[:cards].first.dig(:card, :sections, 0, :widgets, 0, :textParagraph, :text)).to eq(expected_text)
    end
  end
end
