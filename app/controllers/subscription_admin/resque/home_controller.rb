class SubscriptionAdmin::Resque::HomeController < ApplicationController
	include FreshopsAdminMethods
	include AdminControllerMethods
	layout "resque_admin"

	before_action :check_super_admin_privilege, only: [:scheduled_jobs]

	def index
		set_failed_hash_count
	end

	def scheduled_jobs
		@scheduled_jobs = {}
		Resque.redis.zrange('delayed_queue_schedule', 0, -1).each do |delayed_queue|
			Resque.redis.lrange("delayed:#{delayed_queue}", 0, -1).each do |delayed_job|
				queue = JSON.parse(delayed_job)["queue"]
				if(@scheduled_jobs.key?(queue))
					@scheduled_jobs[queue] += 1
				else
					@scheduled_jobs[queue] = 1
				end
			end
		end
		respond_to do |format|
	      format.json { render :json => @scheduled_jobs }
	    end
	end

	def show
		redirect_to :index
	end

	private

	def set_failed_hash_count
		@failed_job_count_hash = {}
		jobs = Resque::Failure.all(0,Resque::Failure.count)
		return if jobs.empty?
	    if jobs.is_a?(Hash)
	    	@failed_job_count_hash[jobs['queue']] = 1
	    else
	    	jobs.each do |job|
	    		@failed_job_count_hash[job['queue']] ?  (@failed_job_count_hash[job['queue']] += 1) :(@failed_job_count_hash[job['queue']] = 1)
	    	end
	    end
	end
	def check_admin_user_privilege
		check_user_previlege(:resque)
    end 

    def check_super_admin_privilege
    	if !(current_user and current_user.has_role?(:sj))
        flash[:notice] = "You dont have access to view this page"
        redirect_to(admin_subscription_login_path)
      end
    end

end	