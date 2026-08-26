class Clockwork::JobsWatcher < BaseWorker

  sidekiq_options queue: :internal_jobs

  def perform(args)
    send(args[:job_name])
  end

  private

    def resque_failed_jobs
      failed_jobs_count = Resque::Failure.count
      # since most of the resque jobs belongs to resque, we need to notify them alerts related to resque
      if send_alert?("resque",failed_jobs_count,"failed")
        FreshdeskErrorsMailer.error_email(nil, nil, nil,{  
          :recipients => ( alert_recipients.split(',') << "reports-dev@freshworks.com" ).join(',') ,
          :subject => "Freshservice #{PodConfig['CURRENT_POD']} - Resque needs your attention! #{failed_jobs_count} jobs have failed",
          :additional_info => { :pod_info => PodConfig['CURRENT_POD'] }
        }).deliver_custom
      end
    end


    def resque_total_jobs
      total_jobs_count = Resque.info[:pending]
      if send_alert?("resque",total_jobs_count,"enqueued")
        # since most of the resque jobs belongs to resque, we need to notify them alerts related to resque
        FreshdeskErrorsMailer.error_email(nil, nil, nil,{  
          :recipients => ( alert_recipients.split(',') << "reports-dev@freshworks.com" ).join(',') ,
          :subject => "Freshservice #{PodConfig['CURRENT_POD']}- Resque needs your attention! #{total_jobs_count} jobs are not yet executed",
          :additional_info => { :pod_info => PodConfig['CURRENT_POD'] }
        }).deliver_custom
      end 
    end

    def monitor_resque
      i=0
      while job = Resque::Failure.all(i)
        resque_error = "#{job['error']} #{job['exception']}"
        if BG_JOBS_CONFIG["resque"]["retry_list"].select {|err_msg| resque_error.match /#{err_msg}/i }.present?
          Resque::Failure.requeue(i)
          Resque::Failure.remove(i)
        else
          i+=1
        end
      end
    end
     
    def clear_resque_jobs
      i=0
      while job = Resque::Failure.all(i)
        resque_error = "#{job['error']} #{job['exception']}"
        if BG_JOBS_CONFIG["resque"]["remove_list"].select {|err_msg| resque_error.match /#{err_msg}/i }.present?
          Resque::Failure.remove(i)
        else
          i+=1
        end
      end
    end

    def alert_recipients
      @@recipients ||= Rails.env.production? ? 
        [Helpdesk::EMAIL[:devops_email], Helpdesk::EMAIL[:alert_portal]].join(',') : Helpdesk::EMAIL[:devops_email]
    end


    def send_alert?(service_name,actual_count,metric)
        alert_key = "#{service_name}_#{metric}"
        if actual_count > BG_JOBS_CONFIG[service_name][metric] 
            existing_alert =  BaseRedis::SpamWatcher.get_key(alert_key)
            unless existing_alert
              BaseRedis::SpamWatcher.set_key(alert_key,actual_count)
              return true 
            else
                next_alert_threshold_key = "next_alert_#{metric}_threshold"
                if (actual_count >= (existing_alert.to_i + BG_JOBS_CONFIG[service_name][next_alert_threshold_key]))
                   BaseRedis::SpamWatcher.set_key(alert_key,actual_count)
                   return true
                end
            end
        else
            BaseRedis::SpamWatcher.remove_key(alert_key)
        end
        return false      
    end
end