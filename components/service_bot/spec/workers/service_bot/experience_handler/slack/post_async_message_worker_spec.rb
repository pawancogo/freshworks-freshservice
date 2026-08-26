# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::ExperienceHandler::PostAsyncMessageWorker, type: :worker do

  let(:args) { { is_markdown: false, visible_to:  'sample@freshservice.com', body:  { SLACK: { blocks: [{ type: 'actions', elements: [{ type: 'button', 'text' => { 'type' => 'plain_text', 'emoji' => true, 'text' => 'Go to app' }, 'url' => 'slack://app?&id=A01C7D95XFY&tab=messages' }] }] } }, realm: 'slack', realm_thread_id: '1680430763.578099', group_id: 7839866231326671887 } }
  describe '#perform' do
    context 'when Go to app event occur' do
      it 'posts message to channel' do
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once.and_return('success')
        expect(ServiceBot::ExperienceHandler::PostAsyncMessageWorker.new.perform(args)).to eq('success')
      end
    end

    context 'when Sidekiq passes JSON-deserialized (string-keyed) args' do
      let(:payload) { { realm: 'gchat', body: { GCHAT: { cards: [] } } } }

      it 'normalizes string keys and forwards the inner :params payload to PostMessage' do
        stringified_args = { 'params' => payload }
        expect(ServiceBot::Actions::PostMessage).to receive(:new)
          .with(payload: payload)
          .and_return(instance_double(ServiceBot::Actions::PostMessage, call: 'success'))
        ServiceBot::ExperienceHandler::PostAsyncMessageWorker.new.perform(stringified_args)
      end
    end
  end
end
