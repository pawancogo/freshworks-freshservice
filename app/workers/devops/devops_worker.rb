class Devops::DevopsWorker < BaseWorker
  
  sidekiq_options queue: :random_jobs

  def perform(args)
  	begin
  		#return unless Rails.env.production?	
  		args.symbolize_keys!
  		Object.const_get(args[:klass]).new(args).perform
  	rescue => e
  		NewRelic::Agent.notice_error(e)
  	end
  end
end
