class Itil::CustomReports::DevNotification < BaseWorker
  # sends sns and sqs notifications

  sidekiq_options queue: :dev_notification

  def perform args
    newrelic_begin_rescue(args) do
      topic = CloudAdapter::Eventnotification.create_topic(SNS['reports_notification_topic'])
      CloudAdapter::Eventnotification.publish(topic[:topic_arn],
        args['sns']['subject'].to_s[0..90],
        args['sns']['message'].to_json
      )
      EnterpriseReports::Exceptions::Notifier.sqs({
        :exception => args["sqs"]["subject"].to_s[0..90],
        :rmq_msg => args["sqs"]["message"]})
    end
  end
end
