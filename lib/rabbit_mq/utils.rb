require 'uuidtools'
module RabbitMq::Utils

  RABBIT_MQ_ENABLED = true
  include RabbitMq::Constants
  include Itil::RedisKeys
  include Redis::ReportsRedis
  include Itil::CustomReports::Common::Helper
  include RabbitMq::ReportsUtil
=begin
  {
    "object" => "ticket/note",
    "verb" => "new/update",
    "properties" => {
      All the req ticket properties
    },
    "subscriber_properties" => {
      "auto_refresh" => {
        "fayeChannel" => .. #all other custom properties which each subscriber needs
      },
      "mobile_app" => {
         #custom data needed by mobile_app
      }
    }
  }
=end

  private

  def subscriber_basic_message(model, action, uuid)
    { 
      "object"                =>  model,
      "action"                =>  action,
      "action_epoch"          =>  fetch_action_epoch,
      "uuid"                  =>  uuid,
      "actor"                 =>  User.current.try(:id).to_i,
      "account_id"            =>  Account.current.id,
      "shard"                 =>  shard_info,
      "#{model}_properties"   =>  {},
      "subscriber_properties" =>  {}
    }
  end

  #to avoid race condition in epoch time.
  def fetch_action_epoch
    time_arr = [Time.zone.now.to_f]
    time_arr.push(self.updated_at.to_f) if respond_to?(:updated_at)
    time_arr.push((created_at.to_f + 0.001)) if respond_to?(:created_at)
    time_arr.max
  end

  def publish_to_rabbitmq(exchange, model, action)
    if RABBIT_MQ_ENABLED
      uuid = self.event_uuid || Thread.current[:event_uuid]
      message = subscriber_basic_message(model, action, uuid)
      key = ""
      options = {}
      RabbitMq::Keys.const_get("#{exchange.upcase}_SUBSCRIBERS").each { |f|
        valid = construct_message_for_subscriber(f, message, model, action)
        options[f.to_sym] = valid
        key = generate_routing_key(key, valid)
      }

      if can_send_factory_reports?(model,action)
        message["factory_report_properties"] = construct_factory_reports_msg(model.to_sym,action)
        options[:reports] = true
      end
      send_message(uuid, exchange, message.to_json, key, options) if options.any?
    end
  end

  def generate_routing_key(old_key, val)
    key = val ? "1" : "0"
    old_key.present? ? "#{old_key}.#{key}" : key
  end

  def construct_message_for_subscriber(s, message, model, action)
    valid = send("mq_#{s}_valid", action, model)
    if valid
      message["#{model}_properties"].deep_merge!(send("mq_#{s}_#{model}_properties", action))
      message["subscriber_properties"].merge!({ s => send("mq_#{s}_subscriber_properties", action) })
    end
    valid
  end

  def subscriber_manual_publish(model, action, options, uuid)
    message = subscriber_basic_message(model, action, uuid)
    # Introducing new flag to skip comparing these payload with Central V2
    message["comparison_properties"] = {"skip_comparison" => options.delete(:skip_comparison)} if options&.dig(:skip_comparison)
    MANUAL_PUBLISH_SUBCRIBERS.each { |f|
      # @FS - changed
      next if (f == "auto_refresh" && ["ticket", "note"].exclude?(model)) # consider only note & ticket subscribers for AR
      next if f == "activities" && !Account.current.features_included?(:activity_revamp)
      if Account.current.features_included?(:countv2_writes)
        next if f == "count" && model != "ticket"
      else
        next if f == "count"
      end
      message["#{model}_properties"].deep_merge!(send("mq_#{f}_#{model}_properties", action))
      message["subscriber_properties"].merge!({ f => send("mq_#{f}_subscriber_properties", action)})

      if f == "auto_refresh"
        [:task_update, :assoc_update, :approval_update, :child_ticket_update].each do |elem|
          message["#{model}_properties"].merge!({elem.to_s => true}) if options[elem]
        end
      end
    }
    # Currently need options only for reports, so adding all options directly to reports
    # TODO Need to change options as hash with subscriber name as key and modify the code as generic
    message["subscriber_properties"]["reports"].merge!(options) if message["subscriber_properties"]["reports"].present?
    message["factory_report_properties"] = construct_factory_reports_msg(model.to_sym,action) if can_send_factory_reports?(model,action)
    message.to_json
  end

  #made this as a function, incase later we want to compress the data before sending
  def send_message(uuid, exchange, message, key)
    return unless key.include?("1")
    HelpkitFeedsLogger.log(Account.current.id, uuid, exchange, message, key)
    job_id = RabbitmqWorker.perform_async(Account.current.rabbit_mq_exchange_key(exchange), message, key)
  rescue => e
    NewRelic::Agent.notice_error(e,{:custom_params => {:description => "RabbitMq Publish Error",
                                                        :message => message.to_json }})
    handle_sidekiq_fail(uuid, exchange, message, key, e)
    sns_notification("RabbitMq Publish Error", message)
  end
  
  # @FS - changed - begins
  def send_message(uuid, exchange, message, key,options = {})
    return if (!key.include?("1") && (@model_changes.nil? || !@model_changes.any?))

    send_to_reports(uuid, exchange, message, key) if options.blank? # reports manual publish

    RabbitMq::Keys.const_get("#{exchange.upcase}_SUBSCRIBERS").each do |s|
        send("send_to_#{s}", uuid, exchange, message, key) if options[s.to_sym]
    end
  end

  def send_to_collaboration(uuid, exchange, message, key)
      return if PodConfig['CURRENT_POD'] == 'podapsouth1'.freeze || Account.current.deprecated_team_huddle?
      #Handled for account destroy - GlobalSidekiqWorker as account.current not in scope 
      GlobalSidekiqWorker.enqueue(CollabUpdatesWorker,{body: message,exchange_key: exchange,route_key: key})
    rescue => e
      direct_sqs_push(uuid, exchange, message, key,:collaboration)
      Rails.logger.error("Collaboration - Sidekiq Enqueue Failed - Directly pushed to SQS: #{e.message}")
  end

  def direct_sqs_push(uuid, exchange, message, key,subscriber=nil)
    case subscriber
    when :collaboration
      $collab_agent_update_queue.send_message(message_body: message, delay_seconds: 10) unless Account.current.deprecated_team_huddle?
    end
  rescue => e
    if subscriber.eql?(:reports)
      write_to_db(uuid, exchange, message, key, e)
      HelpdeskReports::Logger.log("EtlPublisher Resque - Failed inside direct_sqs_push - Wrote to DB", e)
    else
      Rails.logger.debug("#{subscriber} Sidekiq Failed with #{e.message}")
      NewRelic::Agent.notice_error(e, {
        custom_params: {
          description: "#{subscriber} SQS Direct Push Error",
          message: message
        }})
    end
  end

  def send_to_auto_refresh(uuid, exchange, message, key=nil)
    return if !Account.current.features_included?(:auto_refresh) or Account.current.chatbot_setting.present?
    # SidekiqWorker.enqueue(AutoRefreshWorker, {body: message, exchange_key: exchange})
  rescue => e
    Rails.logger.error("AutoRefresh Sidekiq push error: #{message}")
  end

  # @FS - ends

  alias_method :manual_publish_to_xchg, :send_message
  alias_method :manual_auto_refresh_publish_to_xchg, :send_to_auto_refresh
  
  def publish_message_to_xchg(exchange, message, key)
    # Having all the messages as persistant is an overkill. Need to refactor
    # so that the options for publish can be passed as a parameter. Messages
    # should also have message_id for unique identification
    exchange.publish(
      message, 
      :routing_key => key,
      :persistant => true
    )
  end
  
  def sns_notification(subj, message, topic = nil)
    notification_topic = topic || SNS["reports_notification_topic"]
    DevNotification.publish(notification_topic, subj, message.to_json)
  end

  def shard_info
    ActiveRecord::Base.current_shard_selection.shard
  end

  def handle_sidekiq_fail(uuid, exchange, message, key, exception)
    failed_feed = FailedHelpkitFeed.new(
      uuid: uuid,
      exchange: exchange,
      payload: message,
      routing_key: key,
      exception: exception
    )
    failed_feed.account_id = Account.current.id
    failed_feed.save
  end

  def generate_uuid
    UUIDTools::UUID.timestamp_create.hexdigest
  end

  # Need this to invoke without AR objects
  module_function :generate_uuid, :manual_publish_to_xchg, :handle_sidekiq_fail, :subscriber_basic_message
end
