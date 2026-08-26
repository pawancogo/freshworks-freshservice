# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Redis::IntegrationsRedis, type: :module do
  let(:test_class) do
    Class.new do
      include Redis::IntegrationsRedis
    end
  end

  let(:test_instance) { test_class.new }
  let(:redis_key) { "test:key:#{SecureRandom.hex(8)}" }
  let(:redis_value) { "test_value_#{SecureRandom.hex(4)}" }
  let(:redis_set_key) { "test:set:#{SecureRandom.hex(8)}" }
  let(:redis_channel) { "test:channel:#{SecureRandom.hex(8)}" }
  let(:redis_message) { { event: 'test', data: 'message' }.to_json }

  before do
    allow($redis_integrations).to receive(:set)
    allow($redis_integrations).to receive(:get)
    allow($redis_integrations).to receive(:expire)
    allow($redis_integrations).to receive(:del)
    allow($redis_integrations).to receive(:sadd)
    allow($redis_integrations).to receive(:srem)
    allow($redis_integrations).to receive(:smembers)
    allow($redis_integrations).to receive(:sismember)
    allow($redis_integrations).to receive(:scard)
    allow($redis_integrations).to receive(:publish)
    allow($redis_integrations).to receive(:incrby)
    allow($redis_integrations).to receive(:decrby)

    allow(test_instance).to receive(:newrelic_begin_rescue).and_call_original
  end

  describe '#set_key' do
    context 'when setting a key with default expiry' do
      it 'stores the value and sets expiration' do
        expect($redis_integrations).to receive(:set).with(redis_key, redis_value)
        expect($redis_integrations).to receive(:expire).with(redis_key, 86400)

        test_instance.set_key(redis_key, redis_value)
      end
    end

    context 'when setting a key with custom expiry' do
      let(:custom_expiry) { 3600 }

      it 'stores the value with custom expiration time' do
        expect($redis_integrations).to receive(:set).with(redis_key, redis_value)
        expect($redis_integrations).to receive(:expire).with(redis_key, custom_expiry)

        test_instance.set_key(redis_key, redis_value, custom_expiry)
      end
    end

    context 'when setting a key without expiry' do
      it 'stores the value without setting expiration' do
        expect($redis_integrations).to receive(:set).with(redis_key, redis_value)
        expect($redis_integrations).not_to receive(:expire)

        test_instance.set_key(redis_key, redis_value, nil)
      end
    end

    context 'when Redis operation fails' do
      before do
        allow($redis_integrations).to receive(:set).and_raise(Redis::ConnectionError)
        allow(test_instance).to receive(:newrelic_begin_rescue).and_return(nil)
      end

      it 'handles Redis connection errors gracefully' do
        result = test_instance.set_key(redis_key, redis_value)
        expect(result).to be_nil
      end
    end
  end

  describe '#get_key' do
    context 'when retrieving an existing key' do
      before do
        allow($redis_integrations).to receive(:get).with(redis_key).and_return(redis_value)
      end

      it 'returns the stored value' do
        result = test_instance.get_key(redis_key)
        expect(result).to eq(redis_value)
      end
    end

    context 'when retrieving a non-existent key' do
      before do
        allow($redis_integrations).to receive(:get).with(redis_key).and_return(nil)
      end

      it 'returns nil for missing keys' do
        result = test_instance.get_key(redis_key)
        expect(result).to be_nil
      end
    end

    context 'when Redis operation fails' do
      before do
        allow($redis_integrations).to receive(:get).and_raise(Redis::TimeoutError)
        allow(test_instance).to receive(:newrelic_begin_rescue).and_return(nil)
      end

      it 'handles Redis timeout errors gracefully' do
        result = test_instance.get_key(redis_key)
        expect(result).to be_nil
      end
    end
  end

  describe '#add_to_set' do
    let(:single_value) { "member_#{SecureRandom.hex(4)}" }
    let(:multiple_values) { ["member1_#{SecureRandom.hex(4)}", "member2_#{SecureRandom.hex(4)}"] }

    context 'when adding a single value to set' do
      before do
        allow($redis_integrations).to receive(:sadd).with(redis_set_key, single_value).and_return(true)
      end

      it 'adds the value to the set and returns success' do
        result = test_instance.add_to_set(redis_set_key, single_value)
        expect(result).to be_truthy
        expect($redis_integrations).to have_received(:sadd).with(redis_set_key, single_value)
      end
    end

    context 'when adding multiple values to set' do
      before do
        allow($redis_integrations).to receive(:sadd).and_return(true)
      end

      it 'adds all values to the set and returns success' do
        result = test_instance.add_to_set(redis_set_key, multiple_values)

        expect(result).to be_truthy
        multiple_values.each do |value|
          expect($redis_integrations).to have_received(:sadd).with(redis_set_key, value)
        end
      end
    end

    context 'when one value fails to add in multiple values' do
      before do
        allow($redis_integrations).to receive(:sadd).with(redis_set_key, multiple_values.first).and_return(true)
        allow($redis_integrations).to receive(:sadd).with(redis_set_key, multiple_values.last).and_return(false)
      end

      it 'returns false when any addition fails' do
        result = test_instance.add_to_set(redis_set_key, multiple_values)
        expect(result).to be_falsey
      end
    end

    context 'when Redis operation fails' do
      before do
        allow($redis_integrations).to receive(:sadd).and_raise(Redis::CommandError)
        allow(test_instance).to receive(:newrelic_begin_rescue).and_return(nil)
      end

      it 'handles Redis command errors gracefully' do
        result = test_instance.add_to_set(redis_set_key, single_value)
        expect(result).to be_falsey
      end
    end
  end

  describe '#remove_from_set' do
    let(:single_value) { "member_#{SecureRandom.hex(4)}" }
    let(:multiple_values) { ["member1_#{SecureRandom.hex(4)}", "member2_#{SecureRandom.hex(4)}"] }

    context 'when removing a single value from set' do
      it 'removes the value from the set' do
        expect($redis_integrations).to receive(:srem).with(redis_set_key, single_value)

        test_instance.remove_from_set(redis_set_key, single_value)
      end
    end

    context 'when removing multiple values from set' do
      it 'removes all values from the set' do
        multiple_values.each do |value|
          expect($redis_integrations).to receive(:srem).with(redis_set_key, value)
        end

        test_instance.remove_from_set(redis_set_key, multiple_values)
      end
    end

    context 'when Redis operation fails' do
      before do
        allow($redis_integrations).to receive(:srem).and_raise(Redis::ConnectionError)
        allow(test_instance).to receive(:newrelic_begin_rescue).and_return(nil)
      end

      it 'handles Redis connection errors gracefully' do
        result = test_instance.remove_from_set(redis_set_key, single_value)
        expect(result).to be_nil
      end
    end
  end

  describe '#integ_set_members' do
    let(:set_members) { ["member1_#{SecureRandom.hex(4)}", "member2_#{SecureRandom.hex(4)}"] }

    context 'when retrieving members from an existing set' do
      before do
        allow($redis_integrations).to receive(:smembers).with(redis_set_key).and_return(set_members)
      end

      it 'returns all members of the set' do
        result = test_instance.integ_set_members(redis_set_key)
        expect(result).to eq(set_members)
      end
    end

    context 'when retrieving members from an empty set' do
      before do
        allow($redis_integrations).to receive(:smembers).with(redis_set_key).and_return([])
      end

      it 'returns an empty array for empty sets' do
        result = test_instance.integ_set_members(redis_set_key)
        expect(result).to eq([])
      end
    end

    context 'when Redis operation fails' do
      before do
        allow($redis_integrations).to receive(:smembers).and_raise(Redis::TimeoutError)
        allow(test_instance).to receive(:newrelic_begin_rescue).and_return(nil)
      end

      it 'handles Redis timeout errors gracefully' do
        result = test_instance.integ_set_members(redis_set_key)
        expect(result).to be_nil
      end
    end
  end

  describe '#remove_value_from_set' do
    let(:set_value) { "member_#{SecureRandom.hex(4)}" }

    context 'when removing an existing value from set' do
      it 'removes the specific value from the set' do
        expect($redis_integrations).to receive(:srem).with(redis_set_key, set_value)

        test_instance.remove_value_from_set(redis_set_key, set_value)
      end
    end

    context 'when Redis operation fails' do
      before do
        allow($redis_integrations).to receive(:srem).and_raise(Redis::CommandError)
        allow(test_instance).to receive(:newrelic_begin_rescue).and_return(nil)
      end

      it 'handles Redis command errors gracefully' do
        result = test_instance.remove_value_from_set(redis_set_key, set_value)
        expect(result).to be_nil
      end
    end
  end

  describe '#publish_to_channel' do
    context 'when publishing a message to a channel' do
      let(:subscriber_count) { 3 }

      before do
        allow($redis_integrations).to receive(:publish).with(redis_channel, redis_message).and_return(subscriber_count)
      end

      it 'publishes the message and returns subscriber count' do
        result = test_instance.publish_to_channel(redis_channel, redis_message)

        expect(result).to eq(subscriber_count)
        expect($redis_integrations).to have_received(:publish).with(redis_channel, redis_message)
      end
    end

    context 'when publishing to a channel with no subscribers' do
      before do
        allow($redis_integrations).to receive(:publish).with(redis_channel, redis_message).and_return(0)
      end

      it 'returns zero when no subscribers are listening' do
        result = test_instance.publish_to_channel(redis_channel, redis_message)
        expect(result).to eq(0)
      end
    end

    context 'when Redis operation fails' do
      before do
        allow($redis_integrations).to receive(:publish).and_raise(Redis::ConnectionError)
        allow(test_instance).to receive(:newrelic_begin_rescue).and_return(nil)
      end

      it 'handles Redis connection errors gracefully' do
        result = test_instance.publish_to_channel(redis_channel, redis_message)
        expect(result).to be_nil
      end
    end
  end

  describe '#get_count_from_integ_redis_set' do
    context 'when counting members in an existing set' do
      let(:member_count) { 5 }

      before do
        allow($redis_integrations).to receive(:scard).with(redis_set_key).and_return(member_count)
      end

      it 'returns the number of members in the set' do
        result = test_instance.get_count_from_integ_redis_set(redis_set_key)
        expect(result).to eq(member_count)
      end
    end

    context 'when counting members in an empty set' do
      before do
        allow($redis_integrations).to receive(:scard).with(redis_set_key).and_return(0)
      end

      it 'returns zero for empty sets' do
        result = test_instance.get_count_from_integ_redis_set(redis_set_key)
        expect(result).to eq(0)
      end
    end

    context 'when Redis operation fails' do
      before do
        allow($redis_integrations).to receive(:scard).and_raise(Redis::TimeoutError)
        allow(test_instance).to receive(:newrelic_begin_rescue).and_return(nil)
      end

      it 'handles Redis timeout errors gracefully' do
        result = test_instance.get_count_from_integ_redis_set(redis_set_key)
        expect(result).to be_nil
      end
    end
  end

  describe '#increment_integ_redis' do
    context 'when incrementing a counter with default step' do
      let(:new_value) { 1 }

      before do
        allow($redis_integrations).to receive(:incrby).with(redis_key, 1).and_return(new_value)
      end

      it 'increments the counter by one and returns new value' do
        result = test_instance.increment_integ_redis(redis_key)

        expect(result).to eq(new_value)
        expect($redis_integrations).to have_received(:incrby).with(redis_key, 1)
      end
    end

    context 'when incrementing a counter with custom step' do
      let(:custom_step) { 5 }
      let(:new_value) { 15 }

      before do
        allow($redis_integrations).to receive(:incrby).with(redis_key, custom_step).and_return(new_value)
      end

      it 'increments the counter by custom step and returns new value' do
        result = test_instance.increment_integ_redis(redis_key, custom_step)

        expect(result).to eq(new_value)
        expect($redis_integrations).to have_received(:incrby).with(redis_key, custom_step)
      end
    end

    context 'when Redis operation fails' do
      before do
        allow($redis_integrations).to receive(:incrby).and_raise(Redis::CommandError)
        allow(test_instance).to receive(:newrelic_begin_rescue).and_return(nil)
      end

      it 'handles Redis command errors gracefully' do
        result = test_instance.increment_integ_redis(redis_key)
        expect(result).to be_nil
      end
    end
  end

  describe '#decrement_integ_redis' do
    context 'when decrementing a counter with default step' do
      let(:new_value) { 9 }

      before do
        allow($redis_integrations).to receive(:decrby).with(redis_key, 1).and_return(new_value)
      end

      it 'decrements the counter by one and returns new value' do
        result = test_instance.decrement_integ_redis(redis_key)

        expect(result).to eq(new_value)
        expect($redis_integrations).to have_received(:decrby).with(redis_key, 1)
      end
    end

    context 'when decrementing a counter with custom step' do
      let(:custom_step) { 3 }
      let(:new_value) { 2 }

      before do
        allow($redis_integrations).to receive(:decrby).with(redis_key, custom_step).and_return(new_value)
      end

      it 'decrements the counter by custom step and returns new value' do
        result = test_instance.decrement_integ_redis(redis_key, custom_step)

        expect(result).to eq(new_value)
        expect($redis_integrations).to have_received(:decrby).with(redis_key, custom_step)
      end
    end

    context 'when Redis operation fails' do
      before do
        allow($redis_integrations).to receive(:decrby).and_raise(Redis::ConnectionError)
        allow(test_instance).to receive(:newrelic_begin_rescue).and_return(nil)
      end

      it 'handles Redis connection errors gracefully' do
        result = test_instance.decrement_integ_redis(redis_key)
        expect(result).to be_nil
      end
    end
  end
end
