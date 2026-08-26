class FreddyNotifier < ApplicationMailer
	include EmailHelper
	layout "email_font"

	def tfs_eligibility_email(options={})
		set_email_config
		@options = options
		headers = {
			subject: TFS_ELIGIBILITY_SUBJECT,
			to: Account.current.account_managers.map(&:email),
			from: Account.current.default_friendly_email,
			sent_on: Time.now,
			"Reply-to" => "",
			"Auto-Submitted" => "auto-generated", 
			"X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
		}
		headers.merge!(make_header('TFS Notification', Account.current.id))
		domain = Account.current.full_domain
		token = HashUtil.jwt_encode({ account_id: Account.current.id })

		@options[:domain] = "https://#{domain}/api/v2/ticket_field_suggester/enable?token=#{token}"
		
		mail(headers) do |part|
			if Account.current.mee_tfs_v2_ui_erm?
				part.html { render "tfs_v2_email", formats: [:html] }
			else
				part.html { render "tfs_email", formats: [:html] }
			end
		end
	end

	def predictive_intelligence_onboard_email(options = {})
	  set_email_config
	  @options = options
	  headers = {
	  	subject: PREDICTIVE_INTELLIGENCE_SUBJECT,
	  	to: Account.current.account_managers.map(&:email),
	  	from: Account.current.default_friendly_email,
	  	sent_on: Time.now,
	  	"Reply-to" => "",
	  	"Auto-Submitted" => "auto-generated",
	  	"X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
	  }
	  headers.merge!(make_header('Predictive Intelligence Notification', Account.current.id))
	  account_domain = Account.current.full_domain
	  @options[:response_suggestion_admin_url] = "https://#{account_domain}/a/admin/response_suggestions"
	  mail(headers) do |part|
	  	part.html { render "response-suggestion-onboard", formats: [:html] }
	  end
	end
end