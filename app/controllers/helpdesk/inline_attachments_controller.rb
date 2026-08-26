class Helpdesk::InlineAttachmentsController < ApplicationController
	
	include Itil::ServiceAuth
	include ReadsToSlave

	skip_before_action :remove_pjax_param, :check_privilege, :verify_authenticity_token,
	                   :check_account_state, :check_account_restriction, :set_time_zone, :check_day_pass_usage,
                     :set_locale, :ensure_proper_protocol, :check_session, :determine_pod

	before_action :check_session, :check_anonymous_user, if: :authentication_required?
	
	def get_url
		begin
			decoded_hash = Helpdesk::Attachment.decode_token(params[:token])
			attachment_association = (decoded_hash[:type] == AppConfig[:attachment][:category][:helpdesk_attachment]) ? :attachments : :itil_attachments
			attachment = current_account.send(attachment_association).find_by(id: decoded_hash[:id])
			head :not_found and return if attachment.nil?
			redirect_to attachment.authenticated_s3_iam_user_get_url()
		rescue => e
			NewRelic::Agent.notice_error(e)
			head :unprocessable_entity
		end
	end

	private

		def is_global_host?
			request.host == AppConfig[:attachment][Rails.env][:domain][PodConfig['CURRENT_POD']] || request.host == AppConfig[:attachment][Rails.env][:domain][:podeuwest1]
		end

		def request_host
			@request_host ||= (is_global_host? ? current_domain : request.host)
		end

		def current_domain
			payload&.fetch(:domain, nil) rescue nil
		end

		def payload
			begin
				@payload ||= JSON.parse(jwt_decode64(params[:token].split('.')[1]), {symbolize_names: true})
			rescue => e
				Rails.logger.error(e.message)
				return nil
			end
		end

		def authentication_required?
			return false unless private_inline?
			return true unless is_global_host?
			redirect_to "#{redirect_host}#{AppConfig[:attachment][Rails.env][:port]}/inline/attachment?token=#{params[:token]}"
		end

		def redirect_host
			if request.referer
				referer_uri = URI(request.referer)
				"#{referer_uri.scheme}://#{referer_uri.host}"
			else
				"#{AppConfig[:attachment][Rails.env][:protocol]}://#{request_host}"
			end
		end

		def private_inline?
			@private_inline ||= current_account.features_included?(:private_inline)
		end
end