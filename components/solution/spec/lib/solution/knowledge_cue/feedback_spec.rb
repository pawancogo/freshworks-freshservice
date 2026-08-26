# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Solution::KnowledgeCue::Feedback do
  describe '#call' do
    it 'calls VersionHandler with the correct feedback_params' do
      params = {
        id: 456,
        user_id: 123,
        is_helpful: true,
        message: 'Great solution!'
      }
      allow(Solution::KnowledgeCue::VersionHandler).to receive(:new).with(params: {
          method: :POST,
          path: :feedback,
          cue_id: 456,
          body: {
            account_id: 1,
            user_id: 123,
            is_helpful: true,
            message: "Great solution!"
          }
        }
      ).and_return(double('VersionHandler', call: 'success'))
      feedback = Solution::KnowledgeCue::Feedback.new(params: params).call
      expect(feedback).to eq('success')
    end
  end
end
