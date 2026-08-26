# frozen_string_literal: true

RSpec.describe ::Middleware::Karafka::Multitenancy do

  describe '#initialize' do
    it 'initializes with message and sets account_id' do
      allow_any_instance_of(described_class).to receive(:sent_from_fs?).and_return(true)
      allow_any_instance_of(described_class).to receive(:allowed_payload_type?).and_return(true)
      allow_any_instance_of(described_class).to receive(:relevant_payload?).and_return(true)
      allow_any_instance_of(described_class).to receive(:valid_stack?).and_return(true)
      expect_any_instance_of(Account).to receive(:make_current)
      instance = described_class.new(double('message', payload: { 'data' => { 'account_id' => 1 } }))
      instance.call
    end

    it 'when account is not found' do
      allow(Account).to receive(:find_by).and_return(nil)
      allow_any_instance_of(described_class).to receive(:valid_stack?).and_return(true)
      allow_any_instance_of(described_class).to receive(:sent_from_fs?).and_return(true)
      allow_any_instance_of(described_class).to receive(:allowed_payload_type?).and_return(true)
      allow_any_instance_of(described_class).to receive(:relevant_payload?).and_return(true)
      expect_any_instance_of(Account).not_to receive(:make_current)
      instance = described_class.new(double('message', payload: { 'data' => { 'account_id' => 1 } }))
      instance.call
    end

    it 'when not staging environment #valid_stack' do
      allow(KARAFKA_CONSUMER_CONFIG).to receive(:[]).with(:stack_regex).and_return('staging_stack')
      allow_any_instance_of(described_class).to receive(:sent_from_fs?).and_return(true)
      allow_any_instance_of(described_class).to receive(:allowed_payload_type?).and_return(true)
      expect_any_instance_of(Sharding).not_to receive(:select_shard_of)
      instance = described_class.new(double('message', payload: { 'data' => { 'account_id' => 1, 'payload' => {'account_full_domain' => 'staging_stack'} } }))
      instance.call
    end

    it 'when staging environment #staging_stack' do
      allow(KARAFKA_CONSUMER_CONFIG).to receive(:[]).with(:stack_regex).and_return('staging_stack')
      allow(Rails.env).to receive(:staging?).and_return(true)
      allow_any_instance_of(described_class).to receive(:sent_from_fs?).and_return(true)
      allow_any_instance_of(described_class).to receive(:allowed_payload_type?).and_return(true)
      allow_any_instance_of(described_class).to receive(:relevant_payload?).and_return(true)
      expect_any_instance_of(Account).to receive(:make_current)
      instance = described_class.new(double('message', payload: { 'data' => { 'account_id' => 1, 'payload' => {'account_full_domain' => 'staging_stack'} } }))
      instance.call
    end

    it 'when staging environment #regex blank' do
      allow(KARAFKA_CONSUMER_CONFIG).to receive(:[]).with(:stack_regex).and_return('')
      allow(Rails.env).to receive(:staging?).and_return(true)
      allow_any_instance_of(described_class).to receive(:sent_from_fs?).and_return(true)
      allow_any_instance_of(described_class).to receive(:allowed_payload_type?).and_return(true)
      allow_any_instance_of(described_class).to receive(:relevant_payload?).and_return(true)
      allow(Account).to receive(:find_by).and_return(nil)
      expect_any_instance_of(Account).not_to receive(:make_current)
      instance = described_class.new(double('message', payload: { 'data' => { 'account_id' => "1", 'payload' => {'account_full_domain' => 'test_stack', 'actor' => {'id' => 1, 'name' => 'Support', 'type' => 0}} } }))
      instance.call
    end

    it 'when staging environment #regex does not match' do
      allow(KARAFKA_CONSUMER_CONFIG).to receive(:[]).with(:stack_regex).and_return('do_not_match')
      allow(Rails.env).to receive(:staging?).and_return(true)
      allow_any_instance_of(described_class).to receive(:sent_from_fs?).and_return(true)
      allow_any_instance_of(described_class).to receive(:allowed_payload_type?).and_return(true)
      allow_any_instance_of(described_class).to receive(:relevant_payload?).and_return(true)
      allow(Account).to receive(:find_by).and_return(nil)
      expect_any_instance_of(Account).not_to receive(:make_current)
      instance = described_class.new(double('message', payload: { 'data' => { 'account_id' => 1, 'payload' => {'account_full_domain' => 'staging_stack', 'actor' => {'id' => 1, 'name' => 'Support', 'type' => 0}} } }))
      instance.call
    end
  end

  describe '#call with ai_agent_payload' do
    it 'yields directly without setting up account when payload is from ai-apps' do
      message = double('message', payload: {
        'data' => {
          'account_id' => 'e535f8e1-824e-414a-8fcd-d31bfecff8cc',
          'service' => 'ai-apps',
          'payload' => {
            'anchor_product' => 'freshservice'
          }
        }
      })
      instance = described_class.new(message)
      expect_any_instance_of(Account).not_to receive(:make_current)
      block_called = false
      instance.call { block_called = true }
      expect(block_called).to be true
    end
  end

  describe '#call - ai_agent_payload? pass-through' do
    let(:ai_agent_message) do
      double('message', payload: {
        'data' => {
          'account_id' => 1,
          'service' => 'ai-apps',
          'payload' => { 'anchor_product' => 'freshservice' }
        }
      })
    end

    let(:non_ai_agent_message) do
      double('message', payload: {
        'data' => {
          'account_id' => 1,
          'service' => 'freshservice',
          'payload' => { 'anchor_product' => 'freshservice' }
        }
      })
    end

    context 'when payload is an AI Agent event' do
      it 'yields immediately without applying multitenancy' do
        instance = described_class.new(ai_agent_message)
        yielded = false
        instance.call { yielded = true }
        expect(yielded).to be true
      end

      it 'does not call Sharding.select_shard_of' do
        instance = described_class.new(ai_agent_message)
        expect(Sharding).not_to receive(:select_shard_of)
        instance.call { nil }
      end

      it 'does not set account as current' do
        instance = described_class.new(ai_agent_message)
        expect_any_instance_of(Account).not_to receive(:make_current)
        instance.call { nil }
      end
    end

    context 'when service is ai-apps but anchor_product is not freshservice' do
      let(:message) do
        double('message', payload: {
          'data' => {
            'account_id' => 1,
            'service' => 'ai-apps',
            'payload' => { 'anchor_product' => 'freshdesk' }
          }
        })
      end

      it 'does not treat it as an AI Agent payload pass-through' do
        instance = described_class.new(message)
        allow(instance).to receive(:valid_stack?).and_return(false)
        yielded = false
        instance.call { yielded = true }
        expect(yielded).to be false
      end
    end

    context 'when anchor_product is freshservice but service is not ai-apps' do
      it 'does not treat it as an AI Agent payload pass-through' do
        instance = described_class.new(non_ai_agent_message)
        allow(instance).to receive(:valid_stack?).and_return(false)
        yielded = false
        instance.call { yielded = true }
        expect(yielded).to be false
      end
    end

    context 'when no block is given' do
      it 'does not raise even for an AI Agent payload' do
        instance = described_class.new(ai_agent_message)
        expect { instance.call }.not_to raise_error
      end
    end
  end

  describe '#validate_using_account_id_regex' do
    let(:dummy_message) { double('dummy_message', payload: { 'data' => { 'account_id' => '101234567' } }) }
    let(:instance) { described_class.new(dummy_message) }

    context 'with valid inputs' do
      before do
        allow(BaseRedis).to receive(:get_key)
          .with('karafka_account_id_regex')
          .and_return('^(?:10[0-9]{7}|110000000|20[0-9]{8}|2100000000)$')
      end

      context 'when account_id matches regex pattern' do
        it 'When account full domain is not present in the message validate using account_id_regex' do
          allow(Rails.env).to receive(:staging?).and_return(true)
          result = instance.send(:valid_stack?)
          expect(result).to be true
        end

        it 'returns true for account_id starting with 10 (9 digits)' do
          allow(Rails.env).to receive(:staging?).and_return(true)
          message = double('message', payload: {
            'data' => {
              'account_id' => '101234567'
            }
          })
          result = instance.send(:validate_using_account_id_regex, message)
          expect(result).to be true
        end

        it 'returns true for account_id starting with 20 (10 digits)' do
          allow(Rails.env).to receive(:staging?).and_return(true)
          message = double('message', payload: {
            'data' => {
              'account_id' => '2012345678'
            }
          })
          result = instance.send(:validate_using_account_id_regex, message)
          expect(result).to be true
        end

        it 'works with integer account_id' do
          allow(Rails.env).to receive(:staging?).and_return(true)
          message = double('message', payload: {
            'data' => {
              'account_id' => 101234567
            }
          })
          result = instance.send(:validate_using_account_id_regex, message)
          expect(result).to be true
        end
      end

      context 'when account_id does not match regex pattern' do
        it 'returns false for account_id starting with 11 (not 110000000)' do
          allow(Rails.env).to receive(:staging?).and_return(true)
          message = double('message', payload: {
            'data' => {
              'account_id' => '111234567'
            }
          })
          result = instance.send(:validate_using_account_id_regex, message)
          expect(result).to be false
        end
      end
    end

    context 'with missing or blank inputs' do
      before do
        allow(BaseRedis).to receive(:get_key)
          .with('karafka_account_id_regex')
          .and_return('^(?:10[0-9]{7}|110000000|20[0-9]{8}|2100000000)$')
      end

      it 'returns false when account_id is nil' do
        allow(Rails.env).to receive(:staging?).and_return(true)
        message = double('message', payload: {
          'data' => {
            'account_id' => nil
          }
        })
        result = instance.send(:validate_using_account_id_regex, message)
        expect(result).to be false
      end

      it 'returns false when account_id_regex is nil from Redis' do
        allow(Rails.env).to receive(:staging?).and_return(true)
        allow(BaseRedis).to receive(:get_key)
          .with('karafka_account_id_regex')
          .and_return(nil)
        message = double('message', payload: {
          'data' => {
            'account_id' => '101234567'
          }
        })
        result = instance.send(:validate_using_account_id_regex, message)
        expect(result).to be false
      end

      it 'returns false when data section is missing' do
        allow(Rails.env).to receive(:staging?).and_return(true)
        message = double('message', payload: {})
        result = instance.send(:validate_using_account_id_regex, message)
        expect(result).to be false
      end

      it 'returns false when account_id key is missing from data' do
        allow(Rails.env).to receive(:staging?).and_return(true)
        message = double('message', payload: {
          'data' => {}
        })
        result = instance.send(:validate_using_account_id_regex, message)
        expect(result).to be false
      end
    end

    context 'with different regex patterns' do
      it 'works with simple numeric regex' do
        allow(Rails.env).to receive(:staging?).and_return(true)
        allow(BaseRedis).to receive(:get_key)
          .with('karafka_account_id_regex')
          .and_return('^[0-9]+$')

        message = double('message', payload: {
          'data' => {
            'account_id' => '123456789'
          }
        })
        result = instance.send(:validate_using_account_id_regex, message)
        expect(result).to be true
      end

      it 'works with custom regex pattern' do
        allow(Rails.env).to receive(:staging?).and_return(true)
        allow(BaseRedis).to receive(:get_key)
          .with('karafka_account_id_regex')
          .and_return('^TEST[0-9]{3}$')
        message = double('message', payload: {
          'data' => {
            'account_id' => 'TEST123'
          }
        })
        result = instance.send(:validate_using_account_id_regex, message)
        expect(result).to be true
      end
    end
  end
end
