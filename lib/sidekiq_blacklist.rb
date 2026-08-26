# frozen_string_literal: true
module SidekiqBlacklist
  extend self

  SLOW_QUEUE = 'slow_queue'

  def enabled?(msg)
    if globally_blocklisted?(msg['ori_que'], msg['queue']) || account_sidekiq_blocklisted?(msg['ori_que'], msg['queue'])
      push_to_bg_blacklist_sqs(msg)
      true
    else
      false
    end
  end

  def slow_queue?(server_queue, actual_queue)
    return false if server_queue.eql?(SLOW_QUEUE)
    global_or_tenant_slow_queue?(actual_queue)
  end

  def global_or_tenant_slow_queue?(actual_queue)
    BaseRedis.sismember?(Redis::RedisKeys::BG_BLACKLIST_SLOW_QUEUES, actual_queue) || slow_queue_for_tenant?(actual_queue)
  end

  def account_sidekiq_blocklisted?(ori_que, queue)
    return false unless Account.current
    sidekiq_blacklist = Account.current.bg_blacklists(:sidekiq)
    sidekiq_blacklist && (sidekiq_blacklist.include?('*') || sidekiq_blacklist.include?(ori_que) || sidekiq_blacklist.include?(queue))
  end

  def slow_queue_for_tenant?(queue)
    return false unless Account.current
    slow_queue_setting = Account.current.bg_blacklists(:sidekiq_slow)
    return true if slow_queue_setting && (slow_queue_setting.include?('*') || slow_queue_setting.include?(queue))
    false
  end

  def globally_blocklisted?(ori_que, queue)
    blocklisted_queue = MemoizeUntil.min(:block_list_queue) { BaseRedis.smembers(Redis::RedisKeys::BG_BLOCKLIST_QUEUES) }
    (blocklisted_queue.include?(ori_que) || blocklisted_queue.include?(queue))
  end

  def add_to_slow_queue(msg, worker, queue)
    args = {}
    new_args = []
    new_args[0] = msg.delete('args')[0]
    new_args[0]['src_queue'] = queue
    new_args[0]['queue'] = SidekiqBlacklist::SLOW_QUEUE
    msg['queue'] = SidekiqBlacklist::SLOW_QUEUE
    msg.each do |k, v|
      args[k] = v
    end
    args['args'] = new_args
    ::Sidekiq::Client.push(args)
  end

  def get_primary_client
    (!use_backup_client?) ? primary_client : secondary_client
  end

  def get_secondary_client
    (!use_backup_client?) ? secondary_client : primary_client
  end

  def primary_client
    @@primary_client ||= CloudAdapter::Sqs.new(queue_name: SQS[:sidekiq_bg_blacklist_pr])
  end

  def secondary_client
    @@secondary_client ||= CloudAdapter::Sqs.new(queue_name: SQS[:sidekiq_bg_blacklist_sr])
  end

  def push_to_bg_blacklist_sqs(msg)
    sqs_pr_client = get_primary_client
    sqs_pr_client.send_message(message_body: msg)
  end

  def use_backup_client?
    MemoizeUntil.hour(:bg_blacklist_primary_queue) do
      BaseRedis.key_exists?(Redis::RedisKeys::BG_BLACKLIST_PRIMARY_QUEUE)
    end
  end

  def get_sqs_dead_set_client
    @@sqs_dead_set_client ||= CloudAdapter::Sqs.new(queue_name: SQS[:sidekiq_dead_set_backup])
  end

  def shoryuken_enabled?(ori_que, queue)
    global_shoryuken_enabled?(ori_que, queue) || account_shoryuken_enabled?(ori_que, queue)
  end

  def global_shoryuken_enabled?(ori_que, queue)
    result = $redis_others.pipelined do
      BaseRedis.sismember?(Redis::RedisKeys::BG_SHORYUKEN_QUEUES, ori_que)
      BaseRedis.sismember?(Redis::RedisKeys::BG_SHORYUKEN_QUEUES, queue)
    end
    result.include?(true)
  end

  def account_shoryuken_enabled?(ori_que, queue)
    return false unless Account.current
    shoryuken_settings = Account.current.bg_blacklists(:shoryuken_queues)
    shoryuken_settings && (shoryuken_settings.include?(queue) || shoryuken_settings.include?(ori_que))
  end
end
