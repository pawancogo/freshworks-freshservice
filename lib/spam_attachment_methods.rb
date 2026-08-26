module SpamAttachmentMethods

	def backup_attachments post
		post.attachments.each_with_index.map do |att, i|
			resource = URI.open(att.attachment_url_for_api)
			original_filename = resource.base_uri.path.split('/').last.gsub("%20"," ")
			filename = "#{i}_#{original_filename}"
			CloudAdapter::Storage.store("#{cdn_folder_name}/#{filename}", resource, S3_CONFIG[:bucket])
			filename
		end
	end

	def processed_attachments
		return {} if (params[:post].blank? || params[:post][:attachments].blank?)
		{
			:folder => cdn_folder_name,
			:file_names => uploaded_attachments
		}
	end

	def uploaded_attachments
		params[:post][:attachments].each_with_index.map do |att, i|
			filename = "#{i}_#{att[:resource].original_filename}"
			CloudAdapter::Storage.store("#{cdn_folder_name}/#{filename}", att[:resource].tempfile, S3_CONFIG[:bucket])
			filename
		end
	end

	def move_attachments(attachments, published_post)
		folder = attachments['folder']
		(attachments['file_names'] || []).map do |file_name|
			attachment = URI.open(CloudAdapter::Storage.url_for("#{folder}/#{file_name}", S3_CONFIG[:bucket], { secure: true, expires_in: 1.hour.to_i }))
			if attachment
				def attachment.original_filename; base_uri.path.split('/').last.split('?').first.split('_')[1..-1].join.gsub("%20"," "); end
			end
			published_post.attachments.build(:content => attachment , :account_id => Account.current.id)
		end
	end

	def cdn_folder_name
	  @cdn_folder_name ||= "spam_attachments/month_#{Time.now.utc.strftime('%Y_%m')}/acc_#{Account.current.id}/#{Time.now.utc.to_f * (10**7)}"
	end
end