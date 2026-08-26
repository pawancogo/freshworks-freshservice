# frozen_string_literal: true
require 'cloud_wrapper/sqs'

class CloudAdapter::Sqs

  def initialize(queue_name:nil, queue_url:nil)
    @queue_name = queue_name
    @queue_url = queue_url
  end

  def self.get_client(region=nil)
    CloudWrapper::Sqs.get_client(get_cloud_provider, region)
  end

  def self.create_queue(options)
    CloudWrapper::Sqs.create_queue(get_cloud_provider, options)
  end

  def self.get_queue(queue_url)
    CloudWrapper::Sqs.get_queue(get_cloud_provider, queue_url)
  end

  def self.receive_message(options)
    CloudWrapper::Sqs.receive_message(get_cloud_provider, options)
  end

  def send_message(message_body: '',delay_seconds: 0)
    message_body = message_body.is_a?(String) ? message_body : Blueprinter.configuration.jsonify(message_body)
    begin
      CloudWrapper::Sqs.send_message(get_cloud_provider, {
        message_body: message_body,
        delay_seconds: delay_seconds,
        queue_url: queue_url
      })
    rescue CloudWrapper::Sqs::InvalidParameterValue => e
      if e.message.include?('Message must be shorter than 262144 bytes')
        s3_path = "sqs_backup/#{SecureRandom.uuid}.json"
        new_msg = Blueprinter.configuration.jsonify({backup_s3_path: s3_path})
        CloudAdapter::Storage.store(s3_path, message_body, S3_CONFIG[:temp_bucket])
        CloudWrapper::Sqs.send_message(get_cloud_provider, {message_body: new_msg, delay_seconds: delay_seconds, queue_url: queue_url})
      end
    end
  end

  def queue_attributes(attribute_names: ["All"])
    CloudWrapper::Sqs.queue_attributes(get_cloud_provider, queue_url, attribute_names)
  end

  def before_poll(&block)
    poller.before_request do |stats|
      block.call(stats)
    end
  end

  def bulk_poll(idle_timeout: 60, max_number_of_messages: 10, message_attribute_names: [], &block)
    poller.poll(idle_timeout: idle_timeout, 
      max_number_of_messages: max_number_of_messages,
      message_attribute_names: message_attribute_names) do |msgs|
      msgs.each do |msg|
        message = JSON.parse(msg.body)
        message_attributes = msg.message_attributes
        # S3 message will deleted automatically through lifecycle (after 7 days)
        message = read_from_s3(message['backup_s3_path']) if message['backup_s3_path']
        message['message_id'] = msg.message_id if @queue_name == SQS[:freshrelease_notifications_queue]
        block.call(message, message_attributes)
      end
    end
  end

  def self.get_cloud_provider
    CloudAdapter.get_cloud_provider(name.demodulize.downcase)
  end

  private

  attr_reader :queue_name

  def queue_url
    options = {queue_name: queue_name}
    options[:queue_owner_aws_account_id] = SQS[:staging_account_id] if Rails.env.test?
    @queue_url ||= CloudWrapper::Sqs.get_queue_url(get_cloud_provider, options).queue_url
  end

  def get_cloud_provider
    self.class.get_cloud_provider
  end

  def sqs_client
    @sqs_client ||= CloudWrapper::Sqs.get_queue(get_cloud_provider, queue_url)
  end

  def poller
    @poller_client ||= CloudWrapper::Sqs.get_queue_poller(get_cloud_provider, queue_url)
  end

  def read_from_s3(s3_path)
    JSON.parse(CloudAdapter::Storage.read(s3_path, S3_CONFIG[:temp_bucket]))
  end
end
