# frozen_string_literal: true

require "#{ROOT}/components/skill_core/lib/skill_core/skillsets/operation_tracker"

RSpec.describe SkillCore::Skillsets::OperationTracker, type: :unit do
  let(:workspace) { Struct.new(:account_id, :display_id).new(1, 42) }
  let(:publish_key) { described_class.publish_key(workspace) }
  let(:discard_key) { described_class.discard_key(workspace) }

  before do
    stub_const('Redis::RedisKeys::SKILLSET_PUBLISH_MIGRATION_LOCK', 'SKILLSET_PUBLISH_MIGRATION:%{account_id}:%{workspace_id}')
    stub_const('Redis::RedisKeys::SKILLSET_DISCARD_MIGRATION_LOCK', 'SKILLSET_DISCARD_MIGRATION:%{account_id}:%{workspace_id}')
    stub_const('BaseRedis', Class.new)
    allow(BaseRedis).to receive(:key_exists?)
  end

  describe '.mutation_in_progress?' do
    it 'returns false when neither publish nor discard lock exists' do
      allow(BaseRedis).to receive(:key_exists?).with(publish_key).and_return(false)
      allow(BaseRedis).to receive(:key_exists?).with(discard_key).and_return(false)

      expect(described_class.mutation_in_progress?(workspace)).to be false
    end

    it 'returns true when publish lock exists' do
      allow(BaseRedis).to receive(:key_exists?).with(publish_key).and_return(true)
      allow(BaseRedis).to receive(:key_exists?).with(discard_key).and_return(false)

      expect(described_class.mutation_in_progress?(workspace)).to be true
    end

    it 'returns true when discard lock exists and publish does not' do
      allow(BaseRedis).to receive(:key_exists?).with(publish_key).and_return(false)
      allow(BaseRedis).to receive(:key_exists?).with(discard_key).and_return(true)

      expect(described_class.mutation_in_progress?(workspace)).to be true
    end
  end
end
