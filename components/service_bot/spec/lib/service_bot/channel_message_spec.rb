# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::ChannelMessage do
  def params
    { account_domain: "https://localhost", 'title' => 'Please tell me why I could not help you.', 'sub_title' => 'Your feedback will help improve the quality of suggestions.', 'choices' => [{ 'display_text' => 'Responses shown were completely unrelated to the query.', 'value' => 'irrelevant_intent'}, { 'display_text' => 'Responses shown were related to the query, but not what I am looking for.', 'value' => 'shown_irrelevant_responses'}], 'error_message' => 'Please choose an option.', 'account_id' => 1, 'trace_id' => '9e0f6e21-2b73-47c0-88d6-1b2924223563', 'label' => 'choices'}
  end

  describe 'answerbot message' do
    it 'when account is not set' do
      Account.reset_current_account
      allow_any_instance_of(User).to receive(:current).and_return(nil)
      message = ServiceBot::ChannelMessage.new(params)
      response_data = ServiceBot::ResponseBuilder.build({type: :text, user_message: nil, data: {} })
      response = message.add_response_data(response_data)
      expect(response).should_not be_nil
    end

    it 'when current account is set' do
      @account.make_current
      @agent.make_current
      message = ServiceBot::ChannelMessage.new(params)
      response_data = ServiceBot::ResponseBuilder.build({type: :text, user_message: I18n.t('answer_bot.default_text'), data: {} })
      response = message.add_response_data(response_data)
      expect(response).should_not be_nil
    end
  end
end
