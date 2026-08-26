# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Throttler do
  include Redis::RedisKeys
  include Redis::OthersRedis
  include Va::Webhook::ThrottlerUtil

  SAMPLE_COUNT = "SAMPLE_COUNT:1"
  THROTTLE_EVERY = 2.minutes.to_i
  THROTTLE_LIMIT = 2 # affects the results
  RETRY_DELAY = 4.minutes.to_i
  WORKER_NAME = Webhook.to_s
  WORKER_QUEUE = 'webhook_worker'
  NODE_ID = 1
  TEST_CASES = { # sequence is important, affects the results of the test cases
    first_retry: { test_case: { worker: WORKER_NAME, args: {}, key: SAMPLE_COUNT, expire_after: THROTTLE_EVERY, limit: THROTTLE_LIMIT, retry_after: RETRY_DELAY }, verification_method: :verify_throttler_rescheduling },
    first_webhook: { test_case: { worker: WORKER_NAME, args: {}, key: SAMPLE_COUNT, expire_after: THROTTLE_EVERY, limit: THROTTLE_LIMIT }, verification_method: :verify_worker_enqueueing },

    second_retry: { test_case: { worker: WORKER_NAME, args: {}, key: SAMPLE_COUNT, expire_after: THROTTLE_EVERY, limit: THROTTLE_LIMIT, retry_after: RETRY_DELAY }, verification_method: :verify_throttler_rescheduling },
    second_webhook: { test_case: { worker: WORKER_NAME, args: {}, key: SAMPLE_COUNT, expire_after: THROTTLE_EVERY, limit: THROTTLE_LIMIT }, verification_method: :verify_worker_enqueueing },

    third_retry: { test_case: { worker: WORKER_NAME, args: {}, key: SAMPLE_COUNT, expire_after: THROTTLE_EVERY, limit: THROTTLE_LIMIT, retry_after: RETRY_DELAY }, verification_method: :verify_throttler_rescheduling },
    third_webhook: { test_case: { worker: WORKER_NAME, args: {}, key: SAMPLE_COUNT, expire_after: THROTTLE_EVERY, limit: THROTTLE_LIMIT }, verification_method: :verify_throttler_rescheduling },

    fourth_webhook: { test_case: { worker: WORKER_NAME, args: {'node_id' => NODE_ID}, key: SAMPLE_COUNT, expire_after: THROTTLE_EVERY, limit: THROTTLE_LIMIT, retry_after: RETRY_DELAY }, verification_method: :verify_wehbook_drop }
  }

  before_all do
    Resque.inline = false
    remove_others_redis_key SAMPLE_COUNT
    remove_others_redis_key "resque:#{WORKER_QUEUE}"
    remove_others_redis_key "resque:delayed_queue_schedule"
    Throttler.jobs.clear
    Webhook.jobs.clear
  end

  TEST_CASES.each do |name, details|
  end

  def verify_worker_enqueueing
    before = Webhook.jobs.size
    yield
    after = Webhook.jobs.size
    (after - before).should be_eql(1)
  end

  def verify_throttler_rescheduling
    before = Throttler.jobs.size
    yield
    after = Throttler.jobs.size
    (after - before).should be_eql(1)
  end

  def verify_wehbook_drop
    key = failure_count_key(NODE_ID)
    set_others_redis_key(key, Va::Webhook::ThrottlerUtil::WEBHOOK_ERROR_LIMIT)
    before = Throttler.jobs.size
    yield
    after = Throttler.jobs.size
    after.should be_eql(before) # should not enqueue job as error limit exceeded
  ensure
    remove_others_redis_key(key)
  end

end
