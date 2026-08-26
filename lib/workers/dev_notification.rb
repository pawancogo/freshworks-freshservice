class Workers::DevNotification
  #extend Resque::AroundPerform

  @queue = 'dev_notification_worker'

  def self.perform args
    name = args["name"]
    subject = args["subject"] ? args["subject"].gsub(/(\n|\t|\r|\\)/, "") : "Exception occured"
    message = args["message"]

    unless Rails.env.test?
    	topic = CloudAdapter::Eventnotification.create_topic(name)
    	CloudAdapter::Eventnotification.publish(topic[:topic_arn], subject, message)
    end
  end

end
