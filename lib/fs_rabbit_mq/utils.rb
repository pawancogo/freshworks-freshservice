module FsRabbitMq::Utils
  include FsRabbitMq::Keys
  include FsRabbitMq::Constants
  include Itil::RedisKeys
  include Redis::ReportsRedis
  include Itil::CustomReports::Common::Helper
  include FsRabbitMq::ReportsUtil


  def self.get_module_name(base)
    (base.deconstantize  == "Catalog".freeze ? Itil::FactoryReports::Transform::Constants::KLASS_BY_MODULE[base].to_s : 
                                                    base.demodulize.tableize.downcase.singularize)
  end

  def publish_to_rabbitmq(model, publish_action,extra_change=nil)
    begin
      message = { 
        "object"                =>  model,
        "module"                =>  model,
        "account_id"            =>  account_id,
        "action"                =>  publish_action,
        "action_epoch"          =>  Time.zone.now.to_f,
        "#{model}_properties"   =>  {},
        "uuid" => self.event_uuid || Thread.current[:event_uuid]
      }
      message["comparison_properties"] = {"skip_comparison" => extra_change.delete(:skip_comparison)} if extra_change&.dig(:skip_comparison)
      preserve_additional_model_changes(extra_change)

      FsRabbitMq::Keys.const_get("#{model.upcase}_SUBSCRIBERS").each do |f|
        message["subscriber_properties"] =  { f => send("mq_#{f}_subscriber_properties", publish_action) }
        
        publish_flag = send("valid_#{f}_publish", model, message, publish_action)
        send_message(message,model,f) if publish_flag
      end
   rescue => e
    HelpdeskReports::Logger.log("ETL Publisher - Constructing Msg", e)
    SidekiqWorker.enqueue(Itil::CustomReports::DevNotification,{
      :sns => {:subject => e.inspect, :message => message},
      :sqs => {:subject => e.inspect, :message => message}
    })
    end
  end

  def preserve_additional_model_changes extra_change=nil
    if extra_change.present?
       @model_changes.nil? ? (@model_changes||=extra_change) : (@model_changes.merge!(extra_change))
    end
  end

  def construct_message_for_subscriber(s, model, action)
    if action.eql?(CRUD[2]) # delete action
      send("mq_#{s}_msg_for_delete",model)
    else 
      send("mq_#{s}_#{model}_properties", action)
    end
  end

  #Subscriber set to reports by default for reports manual publish
  def send_message(message,exchange=nil,subscriber="reports") 
    send("send_to_#{subscriber}",exchange,message.to_json)
  end

  def send_to_collaboration(exchange,message)
      return if PodConfig['CURRENT_POD'] == 'podapsouth1'.freeze || Account.current.deprecated_team_huddle?
      Rails.logger.info("Collaboration - Publishing message to Queue")
      SidekiqWorker.enqueue(CollabUpdatesWorker,{body: message,exchange_key: exchange})
    rescue => e
      direct_sqs_push(message,:collaboration)
      Rails.logger.error("Collaboration - Sidekiq Enqueue Failed - Directly pushed to SQS: #{e.message}")
  end

  def direct_sqs_push(message,subscriber)
    case subscriber
    when :collaboration
      $collab_agent_update_queue.send_message(message_body: message, delay_seconds: 10) unless Account.current.deprecated_team_huddle?
    end
  rescue => e
    if subscriber.eql?(:reports)
      write_to_db(message, e)
      HelpdeskReports::Logger.log("EtlPublisher Resque - Failed inside direct_sqs_push - Wrote to DB", e)
    else
      Rails.logger.info("#{subscriber} Sidekiq Failed inside direct_sqs_push with #{e.message}")
      NewRelic::Agent.notice_error(e, {
        custom_params: {
          description: "#{subscriber} SQS Direct Push Error",
          message: message
        }})
    end
  end

  private

  def valid_reports_publish mod, msg, action
    reports_flag = construct_model_props(mod, msg, action)
    if can_send_factory_reports?(mod,action)
      msg["factory_report_properties"] = construct_factory_reports_msg(mod,action)
      reports_flag = true
    end
    reports_flag
  end

  def valid_collaboration_publish mod, msg, action
    return construct_model_props(mod, msg, action, "collaboration")
  end

  def construct_model_props mod, msg, action, subscriber="reports" #common method for both custom_reports & collaboration
    if (CUSTOM_REPORT_MSG_TYPES.include?(mod.to_sym) && send("mq_#{subscriber}_valid", action)) #Valid check
      msg["#{mod}_properties"] = construct_message_for_subscriber(subscriber, mod, action)
      flag = true
    end
    flag
  end

end
