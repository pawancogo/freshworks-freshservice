# frozen_string_literal: true
require 'spec_helper'
RSpec.describe UserNudges do
  describe '#fetch' do
    let(:instance) { described_class.new }
    let(:nudge_response) { { 'sa_generator' => { 'manual_articles' => 2, 'show_nudge' => true } } }

    before do
      @account = @account.make_current
      @user = User.first.make_current
      @cache_key = Redis::RedisKeys::NUDGES % { account_id: @account.id, user_id: @user.id }
    end

    context 'when cached nudges are present' do
      it 'returns nudges stored in cache' do
        allow(BaseRedis).to receive(:get_key).with(@cache_key).and_return(nudge_response.to_json)
        result = instance.fetch
        expect(result).to eq(nudge_response.with_indifferent_access)
      end
    end

    context 'when cached nudges are not present' do
      it 'returns the newly generated nudges' do
        allow(BaseRedis).to receive(:get_key).with(@cache_key).and_return(nil)
        allow(UserNudges::Generator).to receive_message_chain(:new, :call).and_return(nudge_response.with_indifferent_access)
        result = instance.fetch
        expect(result).to eq(nudge_response.with_indifferent_access)
      end
    end
  end
end
