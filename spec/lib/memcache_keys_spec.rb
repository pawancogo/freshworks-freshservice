# frozen_string_literal: true

RSpec.describe MemcacheKeys, type: :unit do
  describe '.get_multi_from_cache' do
    context 'when keys array is blank' do
      it 'returns empty hash for nil input' do
        expect(described_class.get_multi_from_cache(nil)).to eq({})
      end

      it 'returns empty hash for empty array input' do
        expect(described_class.get_multi_from_cache([])).to eq({})
      end
    end

    context 'when keys exist in cache' do
      let(:test_keys) do
        [
          "TEST_KEY_1:#{Faker::Number.unique.number(digits: 8)}",
          "TEST_KEY_2:#{Faker::Number.unique.number(digits: 8)}",
          "TEST_KEY_3:#{Faker::Number.unique.number(digits: 8)}"
        ]
      end
      let(:test_values) do
        {
          manage_tickets: [Faker::Number.number(digits: 2), Faker::Number.number(digits: 2)],
          view_problems: [Faker::Number.number(digits: 2)],
          helpdesk_actions: [Faker::Number.number(digits: 2), Faker::Number.number(digits: 2), Faker::Number.number(digits: 2)]
        }
      end

      before do
        mocked_response = test_keys.index_with { test_values }
        allow($memcache).to receive(:get_multi).and_return(mocked_response)
      end

      it 'returns hash with all cached values' do
        result = described_class.get_multi_from_cache(test_keys)
        expect(result.keys).to match_array(test_keys)
        test_keys.each do |key|
          expect(result[key]).to eq(test_values)
        end
      end

      it 'returns only existing keys when some are missing' do
        missing_key = "MISSING_KEY:#{Faker::Number.unique.number(digits: 8)}"
        mocked_response = test_keys.index_with { test_values }
        allow($memcache).to receive(:get_multi).and_return(mocked_response)

        keys_with_missing = test_keys + [missing_key]
        result = described_class.get_multi_from_cache(keys_with_missing)
        expect(result.keys).to match_array(test_keys)
        expect(result[missing_key]).to be_nil
      end

      it 'calls $memcache.get_multi with splat operator' do
        expect($memcache).to receive(:get_multi).with(*test_keys).and_return({})
        described_class.get_multi_from_cache(test_keys)
      end
    end

    context 'when no keys exist in cache' do
      let(:non_existent_keys) do
        [
          "NON_EXISTENT_1:#{Faker::Number.unique.number(digits: 8)}",
          "NON_EXISTENT_2:#{Faker::Number.unique.number(digits: 8)}"
        ]
      end

      before do
        allow($memcache).to receive(:get_multi).and_return({})
      end

      it 'returns empty hash' do
        result = described_class.get_multi_from_cache(non_existent_keys)
        expect(result).to eq({})
      end
    end

    context 'when memcache raises an error' do
      let(:error_keys) { %w[ERROR_KEY_1 ERROR_KEY_2] }

      before do
        allow($memcache).to receive(:get_multi).and_raise(StandardError.new("Memcache connection error"))
      end

      it 'rescues the error and returns empty hash' do
        result = described_class.get_multi_from_cache(error_keys)
        expect(result).to eq({})
      end
    end

    context 'with different value types' do
      let(:string_key) { "STRING_TEST:#{Faker::Number.unique.number(digits: 8)}" }
      let(:hash_key) { "HASH_TEST:#{Faker::Number.unique.number(digits: 8)}" }
      let(:array_key) { "ARRAY_TEST:#{Faker::Number.unique.number(digits: 8)}" }

      let(:string_value) { Faker::Lorem.sentence }
      let(:hash_value) { { key1: Faker::Lorem.word, key2: [1, 2] } }
      let(:array_value) { [Faker::Number.number(digits: 2), Faker::Number.number(digits: 2)] }

      before do
        mocked_response = {
          string_key => string_value,
          hash_key => hash_value,
          array_key => array_value
        }
        allow($memcache).to receive(:get_multi) do |*keys|
          keys.each_with_object({}) do |k, result|
            result[k] = mocked_response[k] if mocked_response.key?(k)
          end
        end
      end

      it 'correctly retrieves different value types' do
        all_keys = [string_key, hash_key, array_key]
        result = described_class.get_multi_from_cache(all_keys)
        expect(result[string_key]).to eq(string_value)
        expect(result[hash_key]).to eq(hash_value)
        expect(result[array_key]).to eq(array_value)
      end
    end

    context 'with NullObject values' do
      let(:null_key) { "NULL_TEST:#{Faker::Number.unique.number(digits: 8)}" }

      before do
        allow($memcache).to receive(:get_multi).and_return({ null_key => NullObject.instance })
      end

      it 'retrieves NullObject instances correctly' do
        result = described_class.get_multi_from_cache([null_key])
        expect(result[null_key]).to be_a(NullObject)
      end

      it 'can be unset using unset_null helper' do
        result = described_class.get_multi_from_cache([null_key])
        unset_value = described_class.unset_null(result[null_key])
        expect(unset_value).to be_nil
      end
    end

    context 'with large number of keys' do
      let(:large_key_count) { 100 }
      let(:large_keys) do
        Array.new(large_key_count) { |i| "LARGE_TEST_#{i}:#{Faker::Number.unique.number(digits: 8)}" }
      end
      let(:large_value) { { privileges: { manage_tickets: [1, 2] } } }

      it 'retrieves all keys in a single batch call' do
        mocked_response = large_keys.index_with { large_value }
        expect($memcache).to receive(:get_multi).once.and_return(mocked_response)
        result = described_class.get_multi_from_cache(large_keys)
        expect(result.keys.size).to eq(large_key_count)
      end
    end
  end

  describe '.fetch' do
    let(:key) { Faker::Alphanumeric.alphanumeric(number: 10) }
    let(:null_object) { NullObject.instance }
    let(:default_expiry) { 2.months.to_i }
    let(:null_object_expiry) { 1.hour.to_i }

    before do
      allow(described_class).to receive(:get_from_cache).with(key).and_return(nil)
    end

    context 'when cache is empty' do
      context 'when block returns nil (null object)' do
        before do
          allow(described_class).to receive(:set_null).with(nil, anything).and_return([null_object, null_object_expiry])
          allow($memcache).to receive(:set)
        end

        it 'caches NullObject with 1 hour expiry' do
          expect($memcache).to receive(:set).with(key, null_object, null_object_expiry, false)

          result = described_class.fetch(key) { nil }
          expect(result).to be_nil
        end

        it 'uses 1 hour expiry even when custom expiry is provided' do
          expect($memcache).to receive(:set).with(key, null_object, null_object_expiry, false)

          described_class.fetch(key, 1.day.to_i) { nil }
        end
      end

      context 'when block returns a value' do
        let(:value) { Faker::Lorem.word }

        before do
          allow(described_class).to receive(:set_null).and_call_original
          allow($memcache).to receive(:set)
        end

        context 'in production environment' do
          before do
            allow(EnvHelper).to receive(:staging?).and_return(false)
          end

          it 'caches the value with default 2 months expiry' do
            expect($memcache).to receive(:set).with(key, value, default_expiry, false)

            result = described_class.fetch(key) { value }
            expect(result).to eq(value)
          end

          it 'caches the value with custom expiry when provided' do
            custom_expiry = 1.day.to_i
            expect($memcache).to receive(:set).with(key, value, custom_expiry, false)

            described_class.fetch(key, custom_expiry) { value }
          end

          it 'caches the value with long expiry when provided' do
            long_expiry = 10.days.to_i
            expect($memcache).to receive(:set).with(key, value, long_expiry, false)

            described_class.fetch(key, long_expiry) { value }
          end
        end

        context 'in staging environment' do
          before do
            allow(EnvHelper).to receive(:staging?).and_return(true)
            allow(EnvHelper).to receive(:load_test?).and_return(false)
          end

          it 'caches the value with default 2 months expiry capped to STAGING_EXPIRY' do
            expect($memcache).to receive(:set).with(key, value, described_class::STAGING_EXPIRY, false)

            result = described_class.fetch(key) { value }
            expect(result).to eq(value)
          end

          it 'caches the value with custom expiry when expiry is less than STAGING_EXPIRY' do
            custom_expiry = 1.day.to_i
            expect($memcache).to receive(:set).with(key, value, custom_expiry, false)

            described_class.fetch(key, custom_expiry) { value }
          end

          it 'caps expiry to STAGING_EXPIRY when custom expiry exceeds it' do
            long_expiry = 10.days.to_i
            expect($memcache).to receive(:set).with(key, value, described_class::STAGING_EXPIRY, false)

            described_class.fetch(key, long_expiry) { value }
          end
        end

        context 'in staging load test environment' do
          before do
            allow(EnvHelper).to receive(:staging?).and_return(true)
            allow(EnvHelper).to receive(:load_test?).and_return(true)
          end

          it 'does not cap expiry to STAGING_EXPIRY in load test' do
            long_expiry = 10.days.to_i
            expect($memcache).to receive(:set).with(key, value, long_expiry, false)

            described_class.fetch(key, long_expiry) { value }
          end
        end
      end
    end

    context 'when cache contains data' do
      context 'when cache contains NullObject' do
        before do
          allow(described_class).to receive(:get_from_cache).with(key).and_return(null_object)
          allow(described_class).to receive(:unset_null).with(null_object).and_return(nil)
        end

        it 'returns nil without calling the block' do
          block_called = false
          result = described_class.fetch(key) do
            block_called = true
            'should not be called'
          end

          expect(result).to be_nil
          expect(block_called).to be_falsey
        end

        it 'does not update the cache' do
          expect(described_class).not_to receive(:cache)
          described_class.fetch(key) { 'value' }
        end
      end

      context 'when cache contains a value' do
        let(:cached_value) { Faker::Lorem.word }

        before do
          allow(described_class).to receive(:get_from_cache).with(key).and_return(cached_value)
          allow(described_class).to receive(:unset_null).with(cached_value).and_return(cached_value)
        end

        it 'returns cached value without calling the block' do
          block_called = false
          result = described_class.fetch(key) do
            block_called = true
            'should not be called'
          end

          expect(result).to eq(cached_value)
          expect(block_called).to be_falsey
        end

        it 'does not update the cache' do
          expect(described_class).not_to receive(:cache)
          described_class.fetch(key) { 'new_value' }
        end
      end
    end

    context 'when key is an array' do
      let(:array_key) { [Faker::Lorem.word, Faker::Lorem.word] }
      let(:expanded_key) { Faker::Alphanumeric.alphanumeric(number: 10) }

      before do
        allow(ActiveSupport::Cache).to receive(:expand_cache_key).with(array_key).and_return(expanded_key)
        allow(described_class).to receive(:get_from_cache).with(expanded_key).and_return(nil)
        allow(described_class).to receive(:set_null).and_call_original
        allow(described_class).to receive(:cache)
      end

      it 'expands the array key before caching' do
        expect(ActiveSupport::Cache).to receive(:expand_cache_key).with(array_key)
        value = Faker::Lorem.word
        allow(described_class).to receive(:set_null).and_call_original

        described_class.fetch(array_key) { value }
      end
    end

    context 'spam attack mitigation' do
      before do
        allow(described_class).to receive(:get_from_cache).with(key).and_return(nil)
        allow($memcache).to receive(:set)
      end

      it 'uses 1 hour expiry for null objects to prevent memcache bloat' do
        allow(described_class).to receive(:set_null).with(nil, anything).and_return([null_object, null_object_expiry])
        expect($memcache).to receive(:set).with(key, null_object, null_object_expiry, false)

        described_class.fetch(key) { nil }
      end

      context 'in production environment' do
        before do
          allow(EnvHelper).to receive(:staging?).and_return(false)
        end

        it 'uses default expiry for valid values' do
          value = Faker::Lorem.word
          allow(described_class).to receive(:set_null).and_call_original
          expect($memcache).to receive(:set).with(key, value, default_expiry, false)

          described_class.fetch(key) { value }
        end
      end

      context 'in staging environment' do
        before do
          allow(EnvHelper).to receive(:staging?).and_return(true)
          allow(EnvHelper).to receive(:load_test?).and_return(false)
        end

        it 'uses STAGING_EXPIRY for valid values when default exceeds it' do
          value = Faker::Lorem.word
          allow(described_class).to receive(:set_null).and_call_original
          expect($memcache).to receive(:set).with(key, value, described_class::STAGING_EXPIRY, false)

          described_class.fetch(key) { value }
        end
      end
    end
  end
end
