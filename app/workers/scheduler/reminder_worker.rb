module Scheduler
  class ReminderWorker < BaseWorker
    def perform(args)
      if args[:method] == "schedule_task"
        send_schedule(args)
      elsif args[:method] == "delete_task"
        delete_schedule(args)
      end
    end

    private

    def send_schedule(args)
      config_hash = get_config
      payload={'group'=>config_hash[:group], 'job_id'=> args[:job_id], 'data'=> args[:payload], 'scheduled_time'=> args[:schedule_time], 'webhook'=> {:url => args[:webhook_url]}}
      perform_schedule(config_hash, :post, args, payload)
    end

    def delete_schedule(args)
      config_hash = get_config
      config_hash[:url] = config_hash[:url] + "/#{config_hash[:group]}/#{args[:job_id]}"
      perform_schedule(config_hash, :delete, args)
    end

    def get_config
      config_hash = {}
      config_hash[:group] = TaskSchedulerConfig["group"]
      config_hash[:url] = TaskSchedulerConfig["con_url"]
      config_hash[:header] = {'Content-Type'=>'application/json','service'=>TaskSchedulerConfig["token"]}
      config_hash
    end

    def perform_schedule(config_hash, method, args, payload = nil)
      return if Rails.env.development? || Rails.env.test?
      to_log = args.except(:payload, :webhook_url).inspect
      begin
        request_args = {method: method, url: config_hash[:url], headers: config_hash[:header]}
        request_args.merge!(payload: payload.to_json) if payload
        Rails.logger.info(" kairos_reminder_worker_request_args: #{request_args} - Account id : #{Account.current.id}")
        response = RestClient::Request.execute(request_args)
        Rails.logger.info("Response From Reminder Service for account #{Account.current.id} is : #{response}")
        # Rails.logger.info("Response From Reminder Service is : "+response.to_s+" Params : "+to_log) unless ["Accepted", "Deleted"].include?(eval(response.to_s))
      rescue => e
        raise e, to_log
      end
    end
  end
end