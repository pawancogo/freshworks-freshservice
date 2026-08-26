# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Communication::CommunicationChannelBlueprint do
  include CommunicationHelper
  include CommunicationChannelHelper
  let(:communication) { create_communication(account) }
  let(:channel) { create_communication_channel(account, communication) }

  describe ':skeleton view' do
    it 'returns expected fields' do
      blueprint = described_class.render_as_hash(channel, view: :skeleton)
      expect(blueprint.keys).to contain_exactly(:id, :communication_id, :workspace_id, :channel_type, :notifiers, :created_at, :updated_at, :meta_info)
      expect(blueprint[:notifiers]).to eq(channel.notifiers)
    end
  end

  describe ':association_view view' do
    it 'returns expected fields' do
      blueprint = described_class.render_as_hash(channel, view: :association_view)
      expect(blueprint.keys).to contain_exactly(:channel_type, :notifiers)
      expect(blueprint[:notifiers]).to eq(channel.notifiers)
    end
  end

  describe ':central_skeleton_lite view' do
    it 'renders the expected fields' do
      blueprint = described_class.render_as_hash(channel, view: :central_skeleton_lite)
      expected_keys = %i(channel_type notifiers meta_info remote_integratable_id)
      expect(blueprint.keys).to contain_exactly(*expected_keys)
      expect(blueprint[:channel_type]).to eq({
                                               id: Communication::CommunicationChannel.channel_types[channel.channel_type.to_sym],
                                               name: channel.channel_type
                                             })
      expect(blueprint[:notifiers]).to eq(channel.notifiers)
    end
  end
end
