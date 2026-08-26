module Resque::AroundPerform

  def before_enqueue_job_watcher(*args)
    args[0][:enqueued_at] = Time.now if args[0].is_a?(Hash)
  end

 def before_enqueue_add_account_and_user(*args)
  if args[0].is_a?(Hash)
    args[0][:account_id] = Account.current.id if Account.current  
    args[0][:current_user_id] = User.current.id if User.current
  end
end

  def before_perform_reset_account(*args)
    Account.reset_current_account
  end

 def around_perform_with_shard(*args)
  begin    
    params_hash = args[0].is_a?(Hash) ? args[0].symbolize_keys! : args[1].symbolize_keys!
    
    account_id = (params_hash[:account_id]) || (params_hash[:current_account_id])
    Sharding.select_shard_of(account_id) do
      OpenTelemetry.tracer_provider.tracer.in_span("Custom/Resque/around_perform_with_shard/find_by_id") do
        account = Account.fetch_by_id(account_id)
        if account
          account.make_current 
        end
        ::TimeZone.set_time_zone
      end
      yield
    end
  rescue Resque::DirtyExit => ex
    if params_hash[:iteration_count].to_i < 3
      params_hash[:iteration_count] = params_hash[:iteration_count].to_i + 1
      # Resque.enqueue(self, params_hash)
    end
  end
 end

 def after_perform_reset_email_config(*args)
   ActionMailer::Base.unset_email_config
 end
end
