# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::PostAsyncMessageWorker do
  describe '#perform' do
    context 'when action is ask_feedback' do
      it 'calls AskFeedback handler' do
        allow_any_instance_of(ServiceBot::Requests::ActionHandler::AskFeedback).to receive(:call).and_return('success')
        user = add_new_user(@account, {active: true})
        expect(ServiceBot::PostAsyncMessageWorker.new.perform(current_user_id: user.id, params: {}, action: :ask_feedback)).to eq('success')
      end
    end
  end
end
