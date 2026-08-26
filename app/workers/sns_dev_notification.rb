class SnsDevNotification < BaseWorker
  
  sidekiq_options queue: :dev_notification

  def perform args
    args.symbolize_keys!
    name = args[:name]
    subject = args[:subject] ? args[:subject].gsub(/(\n|\t|\r|\\)/, "") : "Exception occured"
    message = args[:message]
    unless Rails.env.test?
    	topic = CloudAdapter::Eventnotification.create_topic(name)
    	CloudAdapter::Eventnotification.publish(topic[:topic_arn], subject, message)
    end
  end

end
