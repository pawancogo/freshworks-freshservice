unless Rails.env.production?
  class Redis::TestLanguageRedis

    TEST_LANGUAGE_KEY = "TEST_LANGUAGE_ENABLER_KEY:%{account_id}"

    class <<self
      def get_key account_id
        current_val = RequestStore.store[:translate_language_key]
        if current_val.nil? && account_id.present?
          key = TEST_LANGUAGE_KEY % { :account_id => account_id}
          current_val = newrelic_begin_rescue { $redis_others.get(key) }.present?
          RequestStore.store[:translate_language_key] = current_val
        end
        current_val
      end

      def set_key account_id 
        key = TEST_LANGUAGE_KEY % { :account_id => account_id}
        RequestStore.store[:translate_language_key] = true
        newrelic_begin_rescue { $redis_others.set(key, true) } 
      end

      def del_key account_id
        key = TEST_LANGUAGE_KEY % { :account_id => account_id}
        RequestStore.store[:translate_language_key] = nil
        newrelic_begin_rescue { $redis_others.del(key) }
      end
    end
  end
end