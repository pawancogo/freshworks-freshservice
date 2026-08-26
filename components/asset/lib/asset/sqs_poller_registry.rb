# frozen_string_literal: true
module Asset::SqsPollerRegistry
  extend ActiveSupport::Concern
  include Itil::OthersRedis

  private

  def queue_attribs(queue_name, queue_attributes_list)
    begin
      queue = CloudAdapter::Sqs.new(queue_name: queue_name)
      queue.queue_attributes(attribute_names: queue_attributes_list)
    rescue => e
      Rails.logger.error("#{self.class} | Poller: Error: Failed while fetching queue attributes - #{e.message}")
      raise e # To kill the worker
    end
  end

  def poller_nos(poller_register)
    res = get_others_redis_scard(poller_register)
    Rails.logger.info("#{self.class} | Poller: register count : #{res}")
    res.to_i
  end

  def reg_poller(pid, poller_register)
    res = get_others_redis_sadd(poller_register, pid)
    Rails.logger.info("#{self.class} | Poller: register #{pid} : #{res}")
    res
  end

  def dereg_poller(pid, poller_register)
    res = remove_other_smember(poller_register, pid)
    Rails.logger.info("#{self.class} | Poller: deregister #{pid} : #{res}")
    res
  end
end
