class Workers::EtlPublisher

  @queue = "workers_etl_publisher_queue"

  MAX_RETRIES = 3

  class << self
  
  def perform(args)
    nil
  end

  def sqs_push(message)
    nil
  end
  end
end
