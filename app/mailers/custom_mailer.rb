class CustomMailer < ApplicationMailer
	
	layout "email_font"
	include EmailHelper

	DEVOPS_RECIPIENTS = {
		to: Helpdesk::EMAIL[:spam_watcher],
		from: Helpdesk::EMAIL[:requester_from_address],
		cc: Helpdesk::EMAIL[:devops_email]
	}

	# attachments to be passed as an array of strings - file's absolute path.
	# csvs to be passed as hash with key as csv file name and value as csv string
	def post(args)
		headers = {
			to:     args[:to] || DEVOPS_RECIPIENTS[:to],
			from:   args[:from] || DEVOPS_RECIPIENTS[:from],
			cc:      args[:cc] || DEVOPS_RECIPIENTS[:cc],
			subject: args[:subject],
			sent_on: Time.now
		}

		headers.merge!(make_header("Looping Alert", -1, INTERNAL))

		@content = args[:content]

		args[:attachments].each do |file|
			attachments[file.split("/")[-1]] = {
				:content => File.read(file, :mode => "rb")
			}
		end if args[:attachments].present?
		
		args[:csvs].each do |csv_file_name, csv_str|
			attachments[csv_file_name] = { mime_type: 'text/csv', content: csv_str }
		end if args[:csvs].present?

		mail(headers) do |part|
			part.html { render "custom_email" }
		end
	end

	# temporary method, will be removed once freshplug is deprecated
	def send_support_email_for_freshplug_alternatives(account, user)
		render_support_email('freshplug_alternatives_support_email', 'Help with Freshplug alternatives', 'freshplug_deprecation_support', account, user)
	end

	# temporary method, will be removed once custom ssl is deprecated
	def send_support_email_for_httpssl_alternatives(account, user)
		render_support_email('httpssl_migration_support_email', 'Help with HTTP SSL migration', 'httpssl_deprecation_support', account, user)
	end

	def render_support_email(config_type, subject, file_name, account, user)
		headers = { from: AppConfig[config_type]['from_email'], to: AppConfig[config_type]['to_email'],
								subject: "#{Freshservice::Support.support_name} Feedback: #{subject}",
								sent_on: Time.zone.now }
		headers.merge!(make_header(subject, account.id))
		@migration_details = { requester_name: user.name, requester_email: user.email, acc_id: account.id,
										acc_url: account.full_domain, acc_name: account.name }
		mail(headers) do |part|
			part.text { render "#{file_name}", formats: [:text] }
			part.html { render "#{file_name}", formats: [:html] }
		end
	end
end