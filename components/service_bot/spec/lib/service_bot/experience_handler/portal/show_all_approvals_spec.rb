# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::ExperienceHandler::Portal::ShowAllApprovals, type: :unit do

  let(:payload) do
    {
      'channel_type': 'portal',
      'context': {},
      'data': { 'all_approvals': {} },
      'action_id': 'FS_SERVICE_BOT_SUPPORT_PORTAL_ALL_APPROVALS',
      'metadata': {
        'conversation_id': '3bba5d96-fa28-4158-a63f-9157b7b246d1',
        'trace_id': 'aghsfgdhgg3bba5d96-fa28-4158-a63f-9157b7b'
      },
      'user_context': { 'scope': 'DM' }
    }.with_indifferent_access
  end

  let(:success_response_double) do
    {response_code: 200, response_data: {success: true, actionId: "FS_SERVICE_BOT_SUPPORT_PORTAL_ALL_APPROVALS", context: {}, data: {redirect_url: "/support/approvals/pending"}, metadata: {conversation_id: "3bba5d96-fa28-4158-a63f-9157b7b246d1", trace_id: "aghsfgdhgg3bba5d96-fa28-4158-a63f-9157b7b", version: "v1"}}}
  end

  subject { described_class.new(params: payload) }

  describe '#call' do
    it 'returns the all approvals page' do
      expect(subject.call).to eq(success_response_double)
    end
  end
end
