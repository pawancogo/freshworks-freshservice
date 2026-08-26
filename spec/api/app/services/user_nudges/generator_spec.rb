# frozen_string_literal: true
require 'rails_helper'

RSpec.describe UserNudges::Generator do
  let(:article_nudge) { instance_double(ArticleNudge, nudge_sa_generator?: true, manually_generated_articles: double(count: 3)) }
  let(:ticket_nudge) { instance_double(TicketNudge, nudge_reply_suggester?: false, nudge_ticket_summary?: true, nudge_resolution_note?: false, nudge_mandate_resolution_note?: true) }

  before do
    allow(ArticleNudge).to receive(:new).and_return(article_nudge)
    allow(TicketNudge).to receive(:new).and_return(ticket_nudge)
  end

  it 'returns the expected nudge structure' do
    response = {
      sa_generator: {
        show_nudge: true,
        manual_articles: 3
      },
      reply_suggester: {
        show_nudge: false
      },
      ticket_summary: {
        show_nudge: true
      },
      resolution_note: {
        show_nudge: false
      },
      mandate_resolution_note: {
        show_nudge: true
      }
    }

    expect(described_class.new.call).to eq(response)
  end
end
