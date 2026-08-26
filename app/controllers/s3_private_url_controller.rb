class S3PrivateUrlController < ApplicationController
  skip_before_action :check_session, :remove_pjax_param, :check_privilege, :verify_authenticity_token,
                     :check_account_state, :set_time_zone, :check_day_pass_usage,
                     :set_locale, :ensure_proper_protocol

	def get_url
		urls = {}
		if(current_account && current_user)
			unless params[:id].blank?
				attachment_id = params[:id]
				attachment = (params[:bucket] == S3_CONFIG[:bucket]) ? current_account.attachments.find(attachment_id) : current_account.itil_attachments.find(attachment_id)
				urls[:redirect_url] = CloudAdapter::Storage.url_for(
					attachment.content.path(:original),
					attachment.content.bucket_name,
	                :expires_in => 1.hours.to_i, 
	                :secure => true, 
	                :response_content_type => attachment.content_content_type )
			end
			respond_to do |format|
				format.json do
					render :json => urls
				end
			end
		else
			head :ok
		end
	end
end