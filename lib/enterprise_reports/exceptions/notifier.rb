module EnterpriseReports
  module Exceptions
    module Notifier
      def self.sns(subject, message)
        puts "*****subject"
        puts subject.inspect
        puts message.inspect
        
        err_subject = subject.to_s[0..90]
        notification_topic = SNS["reports_notification_topic"]
        DevNotification.publish(notification_topic, err_subject, message.to_json) unless Rails.env.development? 
      end
      
      def self.sqs(message)
        # TODO change to sdk v2 later
        $reports_failed_msgs_queue.send_message(message.to_json)
      rescue => e
        sns(e, message)
      end
    end
  end
end