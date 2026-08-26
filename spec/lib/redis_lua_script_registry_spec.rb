# frozen_string_literal: true

require 'spec_helper'

describe RedisLuaScriptRegistry, type: :unit do
  let(:redis) { double('redis') }
  let(:script_key) { :test_script }
  let(:script) { "return redis.call('GET', KEYS[1])" }
  let(:keys) { ['test_key'] }
  let(:argv) { ['test_value'] }
  let(:account) { double('account', id: 123) }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(Rails.logger).to receive(:error)
    described_class.instance_variable_set(:@script_sha_cache, {})
  end

  describe '.eval' do
    context 'when script executes successfully' do
      let(:script_sha) { 'abc123' }

      before do
        allow(redis).to receive(:script).with(:load, script).and_return(script_sha)
        allow(redis).to receive(:evalsha).with(script_sha, keys: keys, argv: argv).and_return('success')
      end

      it 'loads and executes the script' do
        result = described_class.eval(redis: redis, script_key: script_key, script: script, keys: keys, argv: argv)
        expect(result).to eq('success')
      end

      it 'caches the script SHA' do
        described_class.eval(redis: redis, script_key: script_key, script: script, keys: keys, argv: argv)
        expect(described_class.instance_variable_get(:@script_sha_cache)[script_key]).to eq(script_sha)
      end

      it 'reuses cached script SHA on subsequent calls' do
        described_class.eval(redis: redis, script_key: script_key, script: script, keys: keys, argv: argv)
        expect(redis).not_to receive(:script).with(:load, script)
        described_class.eval(redis: redis, script_key: script_key, script: script, keys: keys, argv: argv)
      end
    end

    context 'when script is not found in Redis' do
      let(:script_sha) { 'abc123' }
      let(:error) { Redis::CommandError.new('NOSCRIPT No matching script') }

      before do
        allow(redis).to receive(:script).with(:load, script).and_return(script_sha)
        allow(redis).to receive(:evalsha).with(script_sha, keys: keys, argv: argv)
          .and_raise(error)
      end

      it 'retries up to 3 times' do
        expect(redis).to receive(:script).with(:load, script).exactly(3).times
        expect(redis).to receive(:evalsha).with(script_sha, keys: keys, argv: argv).exactly(3).times
        described_class.eval(redis: redis, script_key: script_key, script: script, keys: keys, argv: argv)
      end

      it 'removes script SHA from cache on NOSCRIPT error' do
        described_class.eval(redis: redis, script_key: script_key, script: script, keys: keys, argv: argv)
        expect(described_class.instance_variable_get(:@script_sha_cache)[script_key]).to be_nil
      end
    end

    context 'when other Redis error occurs' do
      let(:script_sha) { 'abc123' }
      let(:error) { Redis::CommandError.new('Some other error') }

      before do
        allow(redis).to receive(:script).with(:load, script).and_return(script_sha)
        allow(redis).to receive(:evalsha).with(script_sha, keys: keys, argv: argv)
          .and_raise(error)
      end

      it 'does not retry' do
        expect(redis).to receive(:script).with(:load, script).once
        expect(redis).to receive(:evalsha).with(script_sha, keys: keys, argv: argv).once
        described_class.eval(redis: redis, script_key: script_key, script: script, keys: keys, argv: argv)
      end
    end
  end
end
