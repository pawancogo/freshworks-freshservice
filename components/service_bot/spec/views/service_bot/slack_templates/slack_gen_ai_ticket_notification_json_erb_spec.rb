# frozen_string_literal: true
require 'spec_helper'

def without_parent_thread
  { parent_thread: false, message: '*This ticket has been Resolved*', ticket_reference: 'consequatur non suscipit na...  <https://localhost.freshgenie.com/support/tickets/4|*#INC-4*>' }
end

def with_parent_thread
  { parent_thread: true, message: '*This ticket has been Resolved*', ticket_reference: 'consequatur non suscipit na...  <https://localhost.freshgenie.com/support/tickets/4|*#INC-4*>' }
end

def response_without_parent_thread
  { text: '*This ticket has been Resolved*', blocks: [{ type: 'section', text: { type: 'mrkdwn', text: 'consequatur non suscipit na...  <https://localhost.freshgenie.com/support/tickets/4|*#INC-4*>' } }, { type: 'divider' }, { type: 'section', text: { type: 'mrkdwn', text: '*This ticket has been Resolved*' } }] }
end

def response_with_parent_thread
  { text: '*This ticket has been Resolved*', blocks: [{ type: 'section', text: { type: 'mrkdwn', text: '*This ticket has been Resolved*' } }] }
end

describe 'slack_gen_ai_ticket_notification.json.erb' do

  context 'when parent thread is present' do
    it 'renders template' do
      expect(SlackBlockKitBuilder.render(params: without_parent_thread, template: :slack_gen_ai_ticket_notification).deep_symbolize_keys).to eq(response_without_parent_thread)
    end
  end

  context 'when parent thread is not present' do
    it 'renders template with ticket reference' do
      expect(SlackBlockKitBuilder.render(params: with_parent_thread, template: :slack_gen_ai_ticket_notification).deep_symbolize_keys).to eq(response_with_parent_thread)
    end
  end

end
