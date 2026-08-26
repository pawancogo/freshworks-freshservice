# frozen_string_literal: true

RSpec.describe ::Middleware::Karafka::ApprovalEpochValidator do
  let(:message) do
    double('message',
           payload: {
             'data' => {
               'account_id' => '123',
               'payload_type' => 'approval_set',
               'payload' => {
                 'action_epoch' => '1626342525.456',
                 'associations' => {
                   'approval_chain' => {
                     'approvable_type' => 'Itil::Change',
                     'approvable_id' => '456'
                   }
                 }
               }
             }
           },
           metadata: double('metadata', topic: 'test_topic')
    )
  end
  let(:validator) { described_class.new(message) }

  describe '#initialize' do
    it 'initializes with message and sets account_id' do
      expect(validator.instance_variable_get(:@account_id)).to eq('123')
    end
  end

  describe '#call' do
    context 'when epoch validation is not required' do
      before do
        allow(validator).to receive(:epoch_validation_required?).and_return(false)
      end

      it 'does not call redis key generation or validation' do
        expect(validator).not_to receive(:generate_redis_key)
        expect(validator).not_to receive(:old_message?)
        validator.call
      end
    end

    context 'when epoch validation is required' do
      before do
        allow(validator).to receive(:epoch_validation_required?).and_return(true)
        allow(validator).to receive(:generate_redis_key).and_return('redis_key')
        allow(validator).to receive(:old_message?).and_return(false)
      end

      it 'validates and processes the redis key and stores the new epoch' do
        expect(BaseRedis).to receive(:set_key_and_expiry).with('redis_key', '1626342525.456', 300)
        validator.call
      end

      it 'yields if a block is given' do
        expect { |b| validator.call(&b) }.to yield_control
      end
    end

    context 'when redis_key is nil or invalid' do
      before do
        allow(validator).to receive(:generate_redis_key).and_return(nil)
      end

      it 'does not set the redis key' do
        expect(BaseRedis).not_to receive(:set_key_and_expiry)
        validator.call
      end
    end
  end

  describe '#epoch_validation_required?' do
    it 'returns true for payload types that require validation' do
      expect(validator.epoch_validation_required?('approval_set_update')).to be true
    end

    it 'returns false for payload types that do not require validation' do
      expect(validator.epoch_validation_required?('other_type')).to be false
    end
  end

  describe '#validate_and_process' do
    context 'when redis key does not exist' do
      it 'returns true' do
        allow(validator).to receive(:generate_redis_key).and_return('redis_key')
        allow(validator).to receive(:epoch_validation_required?).and_return(true)
        allow(BaseRedis).to receive(:key_exists?).with('redis_key').and_return(false)
        expect(BaseRedis).to receive(:set_key_and_expiry)
        validator.call
      end
    end

    context 'when redis key exists' do
      it 'compares new and old epochs' do
        allow(validator).to receive(:generate_redis_key).and_return('redis_key')
        allow(BaseRedis).to receive(:key_exists?).with('redis_key').and_return(true)
        allow(validator).to receive(:epoch_validation_required?).and_return(true)
        allow(BaseRedis).to receive(:get_key).with('redis_key').and_return('1626342524.123')
        expect(validator.old_message?(BaseRedis.get_key('redis_key'), '1626342525.456')).to be true
      end

      it 'returns false if new epoch is less than or equal to old epoch' do
        allow(validator).to receive(:generate_redis_key).and_return('redis_key')
        allow(BaseRedis).to receive(:key_exists?).with('redis_key').and_return(true)
        allow(validator).to receive(:epoch_validation_required?).and_return(true)
        allow(BaseRedis).to receive(:get_key).with('redis_key').and_return('1626342526.123')
        expect(validator.old_message?(BaseRedis.get_key('redis_key'), '1626342525.456')).to be false
      end
    end
  end

  describe '#failure in case validation fails' do
    it 'failure case' do
      allow_any_instance_of(described_class).to receive(:old_message?).and_return(true)
      expect_any_instance_of(BaseRedis).not_to receive(:set_key_and_expiry)
      validator.call
    end
  end

  context 'when redis_key is present and validation passes' do
    before do
      allow(validator).to receive(:epoch_validation_required?).and_return(true)
    end

    it 'true true' do
      allow(validator).to receive(:generate_redis_key).and_return('valid_redis_key')
      allow(BaseRedis).to receive(:key_exists?).with('valid_redis_key').and_return(true)
      allow(validator).to receive(:old_message?).and_return(false)
      expect(BaseRedis).to receive(:set_key_and_expiry)
      validator.call
    end

    it 'true false' do
      allow(validator).to receive(:generate_redis_key).and_return('valid_redis_key')
      allow(BaseRedis).to receive(:key_exists?).with('valid_redis_key').and_return(true)
      allow(validator).to receive(:old_message?).and_return(true)
      expect(BaseRedis).not_to receive(:set_key_and_expiry)
      validator.call
    end
  end
end
