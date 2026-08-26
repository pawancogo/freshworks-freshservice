
class OnboardingNotifier < ApplicationMailer
	
	layout "email_font"
	
	include EmailHelper
 	
 	def send_invite(params)
		Rails.logger.info "params from send_invite #{params.inspect}"
		params[:email_config].present? ? set_email_config(params[:email_config]) : set_email_config
		headers = {
			subject: params[:subject],
			to: params[:to_email],
			from: fetch_from_email(params),
			reply_to: params[:initiator_email],
			sent_on: Time.now,
			"Auto-Submitted": "auto-generated",
  		"X-Auto-Response-Suppress": "DR, RN, OOF, AutoReply"
		}
		headers.merge!(make_header('Employee Onboarding Notification', Account.current.id))
		mail(headers) do |part|
			part.html do
				@body = params[:body].html_safe
				render "email", formats: [:html]
			end
		end
	end

 	def send_delegatee_invite(params, delegatee_id, actors_info)
 		return if delegatee_id.blank?
 		set_email_config
		headers = {
			subject: params[:subject],
			to: scoper.find_by(id: delegatee_id).email,
			from: fetch_from_email(params),
			reply_to: params[:initiator_email],
			sent_on: Time.zone.now,
			"Auto-Submitted": "auto-generated",
  		"X-Auto-Response-Suppress": "DR, RN, OOF, AutoReply"
		}
		headers.merge!(make_header('Employee Onboarding Notification', Account.current.id))
		@params = params
		delegator_id = actors_info[params[:actor]].try('[]', "value").is_a?(Integer) ? actors_info[params[:actor]].try('[]', "value") : scoper.find_by(email: actors_info[params[:actor]].try('[]', "value"))&.id
		@delegatee, @delegator = delegation_user_records({ delegatee_id: delegatee_id, delegator_id: delegator_id})
		@email_name = Account.current.email_configs.find_by(reply_email: from_email(headers[:from]))&.name
		language = @delegatee&.language || Account.current.language || I18n.default_locale
		I18n.with_locale(language) do
			mail(headers) do |part|
			   part.html { render "eob_delegatee" }
			end
	  end
	end

	private

	def scoper
	 Account.current.users
	end

	def delegation_user_records(options = {})
      delegation_hash = scoper.where(id: [options[:delegatee_id], options[:delegator_id]]).index_by(&:id)
      [delegation_hash[options[:delegatee_id]], delegation_hash[options[:delegator_id]]]
    end

	def from_email(email)
      email.match(/<([^<>]+)>/).try(:[], 1) || email
    end

	def fetch_from_email(params)
		params[:from_email] || Account.current.default_friendly_email
	end
end
