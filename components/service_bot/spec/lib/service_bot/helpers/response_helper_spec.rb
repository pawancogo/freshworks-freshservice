# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Helpers::ResponseHelper do
  include ServiceBot::Helpers::ResponseHelper

  def params
    { account_domain: "https://localhost", 'title' => 'Please tell me why I could not help you.', 'sub_title' => 'Your feedback will help improve the quality of suggestions.', 'choices' => [{ 'display_text' => 'Responses shown were completely unrelated to the query.', 'value' => 'irrelevant_intent'}, { 'display_text' => 'Responses shown were related to the query, but not what I am looking for.', 'value' => 'shown_irrelevant_responses'}], 'error_message' => 'Please choose an option.', 'account_id' => 1, 'trace_id' => '9e0f6e21-2b73-47c0-88d6-1b2924223563', 'label' => 'choices'}
  end

  describe 'answerbot helpers response_helper' do
    it 'handling when account is not set' do
      Account.reset_current_account
      allow_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).and_return('success')
      message = error_message_to_channels(error: I18n.t('answer_bot.try_again'), log_error: true)
      expect(message).should_not be_nil
    end

    it 'when current account is set' do
      @account.make_current
      allow_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).and_return('success')
      message = error_message_to_channels(error: I18n.t('answer_bot.try_again'), log_error: true)
      expect(message).should_not be_nil
    end

    it 'when log error is false' do
      @account.make_current
      allow_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).and_return('success')
      message = error_message_to_channels(error: I18n.t('answer_bot.try_again'), log_error: false)
      expect(message).should_not be_nil
    end

    it 'when forbidden_msg is true' do
      @account.make_current
      allow_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).and_return('success')
      allow_any_instance_of(ServiceBot::Helpers::ResponseHelper).to receive(:head).and_return(true)
      expect(forbidden_msg).to be(true)
    end

    it 'when error_message_to_freddy found' do
      @account.make_current
      allow_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).and_return('success')
      allow_any_instance_of(ServiceBot::Helpers::ResponseHelper).to receive(:render).and_return(false)
      expect(error_message_to_freddy(I18n.t('answer_bot.try_again'), 404)).to be(false)
    end
  end

  describe '#error_message_to_freddy' do
    let(:error) { { message: 'An error occurred' } }

    it 'renders the error with the specified status code' do
      expect(self).to receive(:render).with(json: error, status: 422)
      error_message_to_freddy(error, 422)
    end

    it 'renders the error with the default status code 400 when no code is provided' do
      expect(self).to receive(:render).with(json: error, status: 400)
      error_message_to_freddy(error, nil)
    end
  end

  describe '#forbidden_msg' do
    it 'sends an error message to channels and returns a 202 status code' do
      expect(self).to receive(:error_message_to_channels).with(error: I18n.t('answer_bot.invalid_user'))
      expect(self).to receive(:head).with(202)
      forbidden_msg
    end
  end
end
