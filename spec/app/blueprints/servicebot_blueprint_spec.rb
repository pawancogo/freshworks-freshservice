# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServicebotBlueprint, type: :blueprint do
  describe 'view :gchat_spaces' do
    let(:base_group) do
      {
        'realm_channel_id' => 'spaces/AAAAxxxxxxxx',
        'realm_channel_name' => 'IT Support'
      }
    end

    def render_gchat_spaces(group)
      described_class.render_as_hash(group, view: :gchat_spaces).with_indifferent_access
    end

    it 'uses id when present' do
      group = base_group.merge('id' => '7839866231326663257')
      result = render_gchat_spaces(group)

      expect(result[:id]).to eq('7839866231326663257')
    end

    it 'falls back to realm_channel_id when id is absent' do
      result = render_gchat_spaces(base_group)

      expect(result[:id]).to eq('spaces/AAAAxxxxxxxx')
    end

    it 'falls back to realm_channel_id when id is blank' do
      group = base_group.merge('id' => '')
      result = render_gchat_spaces(group)

      expect(result[:id]).to eq('spaces/AAAAxxxxxxxx')
    end

    it 'maps name from realm_channel_name' do
      result = render_gchat_spaces(base_group)

      expect(result[:name]).to eq('IT Support')
    end

    it 'passes through realm_channel_id' do
      result = render_gchat_spaces(base_group)

      expect(result[:realm_channel_id]).to eq('spaces/AAAAxxxxxxxx')
    end
  end
end
