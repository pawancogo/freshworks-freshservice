# frozen_string_literal: true

class SurveyPreview < ApplicationMailer
	
	layout "email_font"
	
	include EmailHelper
	helper Helpdesk::TicketNotifierHelper
 	
 	def send_preview(preview_info)
 		set_email_config
 		headers = {
			:subject                    => I18n.t('js_translations.survey.preview_of', survey_title:preview_info[:title]),
			:to                         => preview_info[:to_email],
			:from                       => Account.current.default_friendly_email,
			:sent_on                    => Time.now,
			:"Auto-Submitted"           => "auto-generated", 
  		:"X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
		}
		headers.merge!(make_header("Survey Preview Notification", Account.current.id))
		mail(headers) do |part|
			part.html do
				@title = preview_info[:title]
				@config = preview_info[:config]
				@token = preview_info[:token]
				@user_name = preview_info[:user_name]
				render "preview", formats: [:html]
			end
		end
	end
end
