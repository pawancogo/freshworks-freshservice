# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Freddy::Feedback::Acl, type: :unit do
  let(:dummy_class) do
    Class.new do
      include ServiceBot::Freddy::Feedback::Acl
      attr_accessor :trace_id, :conversation_id
    end
  end

  let(:instance) { dummy_class.new }
  let(:source_type) { :solution_articles }
  let(:result_items) { double('ResultItems', ids: [101, 102]) }
  let(:account) { double('Account', id: 123) }
  let(:portal) { double('Portal', id: 456) }

  before do
    instance.trace_id = 'trace_abc'
    instance.conversation_id = 'conv_123'

    allow(Account).to receive(:current).and_return(account)
    allow(::Portal).to receive(:current).and_return(portal)

    allow(SidekiqWorker).to receive(:enqueue)
  end

  describe '#send_advise_feedback_to_freddy' do
    it 'includes the Portal.current id as group_id in the feedback payload' do
      instance.send_advise_feedback_to_freddy(source_type, result_items)

      expect(SidekiqWorker).to have_received(:enqueue).with(
        ServiceBot::FreddyFeedbackWorker,
        hash_including(
          feedback_data: hash_including(group_id: portal.id.to_s)
        )
      )
    end

    it 'sets group_id to an empty string if Portal.current is nil' do
      allow(::Portal).to receive(:current).and_return(nil)

      instance.send_advise_feedback_to_freddy(source_type, result_items)

      expect(SidekiqWorker).to have_received(:enqueue).with(
        ServiceBot::FreddyFeedbackWorker,
        hash_including(
          feedback_data: hash_including(group_id: '')
        )
      )
    end
  end
end
