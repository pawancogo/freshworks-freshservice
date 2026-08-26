# frozen_string_literal: true
require 'cloud_wrapper/event_notification'

module CloudAdapter::Eventnotification
  extend self

  def create_topic(topic_name = 'freshservice_monitor', options = {})
    CloudWrapper::Eventnotification.create_topic(get_cloud_provider, topic_name, options)
  end

  def create_subscription(topic_arn, endpoint, protocol = 'https', options = {})
    CloudWrapper::Eventnotification.create_subscription(get_cloud_provider, topic_arn, endpoint, protocol, options)
  end

  def unsubscribe(subscription_arn, options = {})
    CloudWrapper::Eventnotification.unsubscribe(get_cloud_provider, subscription_arn, options)
  end

  def confirm_subscription(topic_arn, token, options = {}) # todo - before the confirmation, topic arn needs to be verified
    CloudWrapper::Eventnotification.confirm_subscription(get_cloud_provider, topic_arn, token, options)
  end

  def subscriptions?(topic_arn, options = {})
    CloudWrapper::Eventnotification.has_subscriptions?(get_cloud_provider, topic_arn, options)
  end

  def delete_topic(topic_arn, options = {})
    CloudWrapper::Eventnotification.delete_topic(get_cloud_provider, topic_arn, options)
  end

  def publish(topic_arn, subject, message = '', options = {})
    CloudWrapper::Eventnotification.publish(get_cloud_provider, topic_arn, subject, message, options)
  end

  def subscriptions_list(topic_arn, options = {})
    CloudWrapper::Eventnotification.subscriptions_list(get_cloud_provider, topic_arn, options)
  end

  def subscribe(topic_arn, endpoint, protocol = 'https', options = {})
    CloudWrapper::Eventnotification.subscribe(get_cloud_provider, topic_arn, endpoint, protocol, options)
  end

  private

  def get_cloud_provider
    CloudAdapter.get_cloud_provider(name.demodulize.downcase)
  end
end
