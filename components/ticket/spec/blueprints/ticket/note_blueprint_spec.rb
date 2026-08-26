# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ticket::NoteBlueprint, 'view :reply_template', type: :blueprint do
  include TicketHelper

  let(:ticket) { create_ticket(status: 2, requester_id: @agent.id) }
  # Same shape as Ticket::ConversationsController#reply_forward_template → render_view(blueprint, @ticket, 200, options)
  let(:render_opts) do
    {
      view: :reply_template,
      root: :reply_template,
      quoted_text: '',
      meta: { signature: nil, follow_up: false, first_response: false },
      template: '<p>body</p>'
    }
  end

  subject(:response) { described_class.render_as_hash(ticket, render_opts).with_indifferent_access }

  # With root: :reply_template, Blueprinter nests fields under that key (same as the API response shape).
  let(:reply_template) { response[:reply_template].with_indifferent_access }

  before do
    @account.reload
    allow(User).to receive(:current).and_return(@agent)
    allow(Integrations::SurveyMonkey).to receive(:show_surveymonkey_checkbox?).and_return(false)
    allow(Account.current).to receive(:csat_survey_serv?).and_return(false)
    allow(Survey).to receive(:matching_survey).and_return(nil)
  end

  describe 'resolved_portal_url' do
    context 'when resolved_portal is present in options' do
      let(:portal) { instance_double(Portal, full_url: 'https://resolved-portal.example.test') }
      let(:render_opts) { super().merge(resolved_portal: portal) }

      it 'returns resolved_portal.full_url' do
        expect(reply_template[:resolved_portal_url]).to eq('https://resolved-portal.example.test')
      end
    end

    context 'when resolved_portal is blank' do
      let(:render_opts) { super().merge(resolved_portal: nil) }

      it 'omits resolved_portal_url' do
        expect(reply_template[:resolved_portal_url]).to be_nil
      end
    end
  end
end
