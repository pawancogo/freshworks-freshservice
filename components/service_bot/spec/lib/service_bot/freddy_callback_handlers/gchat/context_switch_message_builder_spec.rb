# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::ContextSwitchMessageBuilder, type: :unit do
  def params(scope:, group_id: '33000005005')
    {
      query_text: 'a' * 80,
      conversation_id: 'a14cda08-37e5-488b-8617-ff890519a727',
      message_id: 'msg-1',
      channel_context: {
        scope: scope,
        group_id: group_id,
        channel_type: 'GCHAT',
        channel_unique_id: 'gchat-ws'
      }
    }.with_indifferent_access
  end

  it 'returns nil when not group scope' do
    expect(described_class.new(params: params(scope: 'DM')).call).to be_nil
  end

  it 'returns localized message with channel name when group scope and space is found' do
    groups_double = instance_double(ServiceBot::Actions::GchatGroups, call: [{ 'id' => '33000005005', 'realm_channel_name' => 'Support space' }])
    allow(ServiceBot::Actions::GchatGroups).to receive(:new).and_return(groups_double)

    result = described_class.new(params: params(scope: 'GROUP')).call
    expect(result).to be_present
    expect(result).to include('Support space')
  end

  it 'falls back to generic channel label when space is not in GchatGroups' do
    groups_double = instance_double(ServiceBot::Actions::GchatGroups, call: [])
    allow(ServiceBot::Actions::GchatGroups).to receive(:new).and_return(groups_double)

    result = described_class.new(params: params(scope: 'GROUP')).call
    expect(result).to be_present
    expect(result).to include('channel')
  end

  context 'when group_scope? is true but conversational_support_in_channel? is false' do
    it 'returns nil without building a localized message' do
      builder = described_class.new(params: params(scope: 'GROUP'))
      allow(builder).to receive(:group_scope?).and_return(true)
      allow(builder).to receive(:conversational_support_in_channel?).and_return(false)
      expect(I18n).not_to receive(:t)
      expect(builder.call).to be_nil
    end
  end

  it 'falls back to generic channel label when gchat_groups returns nil' do
    groups_double = instance_double(ServiceBot::Actions::GchatGroups, call: nil)
    allow(ServiceBot::Actions::GchatGroups).to receive(:new).and_return(groups_double)

    result = described_class.new(params: params(scope: 'GROUP')).call
    expect(result).to be_present
    expect(result).to include('channel')
  end

  describe '#query_text (private)' do
    it 'truncates query_text to 50 characters' do
      truncated = described_class.new(params: params(scope: 'DM')).send(:query_text)
      expect(truncated.length).to eq(50)
    end
  end
end
