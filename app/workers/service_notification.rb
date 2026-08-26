class ServiceNotification < BaseWorker

  sidekiq_options queue: :service_notification, retry: 3

	def perform(args)
		Sharding.run_on_replica do
			@account = Account.current
			e_notification = @account.email_notifications.find_by(notification_type: args[:notification_type])
			return if e_notification.nil? || !(e_notification.agent_notification?) || !@account.features_included?(:project)

			if args[:notification_type] == Itil::EmailNotificationConstants::PROJECT_TASK_REMINDER_MAIL
				task = @account.itil_tasks.find_by(id: args[:object]["task_id"])
				# return if task unavailable/deleted/itil_task
				Rails.logger.info "Skipping reminder for Task: #{task.inspect} Arguments: #{args}" and return if task.blank? || task.deleted || task.taskable_type != "Project"
				args[:object].update(JSON.parse(task.to_json)["it_task"])
				project = get_project_from_es(@account.id, task.taskable_id)
				return if project.blank?
				args[:object]["project"] = project
			end
			process_notification(args, e_notification)
		end
	end

	private

	def process_notification(args, e_notification)
		mod = args[:mod]
		obj_hash = args[:object]
		recipients = args[:recipients]
		acc_users = @account.users.technicians.where("id in (?)",recipients).group_by(&:language)
		return unless acc_users.any?
		drop = ServiceDrop.new mod,obj_hash
		current_user = @account.users.find(obj_hash["performer_id"]) if obj_hash["performer_id"]
		lang_flag = e_notification.multi_lang_disabled?
		placeholder = { "#{mod}" => drop, "service_desk_name" => @account.portal_name, "current_user_name" => current_user.try(:name) }
		placeholder["taskable"] = drop.taskable if mod.eql?("task")
		acc_users.each do |language, users|
			params = get_email_template(e_notification, language , placeholder ,(language.blank? || lang_flag))
			users.each do |user|
				params[:recipients] = [user.email]
				Project::Notifier.send_mail(params).deliver_custom
			end
		end
	end

	def get_email_template(e_notification, language, placeholder,flag)
		template = e_notification.get_language_template(language,flag)
		{ 	
			email_body: Liquid::TemplateWrapper.parse(template.last).render(placeholder),
			subject: Liquid::TemplateWrapper.parse(template.first).render(placeholder)
		}
	end

	def get_project_from_service project_id
		shard = ActiveRecord::Base.current_shard_selection.shard
		current_user = @account.system_user_from_cache
		return {} unless current_user
		user_hash = {'id' => current_user.id, 'language' => @account.language, 'time_zone' => @account.time_zone }
		ServiceHelpers::ServiceHandler.make_adhoc_call("/projects/#{project_id}/get_project", 
			"GET", {:account => @account, :user => user_hash, :shard => shard})
	end

	def get_project_from_es account_id, project_id
		project = {}
		begin
			project = get_project_from_service(project_id)
		rescue Exception => e
      		NewRelic::Agent.notice_error(e, { error_description: "ES hit failure for Project Task reminder notification", :account_id => account_id, :project_id => project_id})
			Rails.logger.info "ES hit failure for Project Task reminder notification:\n Account id: #{account_id}\t Project id: #{project_id}"
		end		
		project
	end
end
