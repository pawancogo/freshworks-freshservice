class ScheduledTaskController < ApplicationController

	skip_around_action :select_shard
	skip_before_action :determine_pod, :set_current_account, :check_account_state, :check_account_restriction,
                     :check_session, :check_privilege, :verify_authenticity_token, :remove_pjax_param,
                     :set_time_zone, :check_day_pass_usage , :set_locale, :ensure_proper_protocol
	around_action :current_shard_mapping

	def loaner_reminder
		SidekiqWorker.enqueue(Scheduler::LoanedSrReminderNotification, {service_request_id: params[:scheduled_task][:ticket_id], reminder: params[:scheduled_task][:reminder]}) if validate_request? && @current_account.features_included?(:service_catalog)
		head :ok
	end

	def approval_reminder
		mod_type = Itil::EmailNotificationConstants::REMINDER_MODULES_BY_ID[params[:scheduled_task][:module_type].to_i]
		approval_reminder_params = { mod_id: params[:scheduled_task][:module_id], mod_type: mod_type }
		approval_reminder_params[:actor_id] = params[:scheduled_task][:actor_id].to_i if params[:scheduled_task][:actor_id].present?
		SidekiqWorker.enqueue(Scheduler::ApprovalReminderNotification, approval_reminder_params) if validate_request? && approval_reminder_request?(mod_type)
		head :ok
	end

	private

  def approval_reminder_request?(mod_type)
		mod_type.eql?(:ticket) || check_feature(mod_type)
	end

	def current_shard_mapping(&block)
		@current_shard = ShardMapping.lookup_with_account_id(params[:account_id])
		head :ok and return unless @current_shard
		if @current_shard.pod_info != PodConfig['CURRENT_POD'] && !@current_shard.pod_info.blank?
			redirect_to_pod(@current_shard)
		end
		Sharding.run_on_shard(@current_shard.shard_name) do 
			@current_account = Account.fetch_by_id(params[:account_id])
			break unless @current_account && @current_account.active?
			@current_account.make_current
			yield
		end
	end

	def validate_request?
		begin
			JWT.decode params[:auth_key], TaskSchedulerConfig["callback_secret"]
		rescue => e
			NewRelic::Agent.notice_error(e, {account_id: current_account.id, message: "error while authenticating - #{e.message}"})
			false
		end
	end

	def check_feature(mod_type)
		feature_map = {
			change: :itil_modules,
			contractrenewal: :contract,
			onboardingrequest: :employee_onboarding,
			offboardingrequest: :offboarding,
			postincidentreport: :major_incident,
			journeyrequestactivity: :journeys
		}
		@current_account.features_included?(feature_map[mod_type])
	end
end
