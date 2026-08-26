# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::Collaboration::ConversationSummaryNoteView do
  before do
    @account.make_current
    @agent.make_current
    @params = { body: String.new('<div>this is a summary body</div>'), thread_url: 'http://dummyurl.com', channel_name: 'Dummy channel' }
  end

  context 'when ConversationSummaryNoteView is called' do
    it 'should return the summary html view' do
      allow(AssetHelper).to receive(:cdn_url).and_return('http://dummy_cdn.com/asset1.png')
      response = ServiceBot::Collaboration::ConversationSummaryNoteView.new(@params).call
      expect(response).to include('<div>this is a summary body</div>')
      expect(response).to include('non-editable-collab-note-content')
    end
  end
end
