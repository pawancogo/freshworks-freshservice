class Integrations::DocusignFileGenerator < BaseWorker

	sidekiq_options queue: :docusign_queue
	def perform(options = {})
		@current_account = Account.current
		@contract = @current_account.renewals.find_by(id: options[:contract_renewal_id]).contract
		attachments_updated = []
		if options[:byte_array].is_a?(Array)
			options[:byte_array].each do |byte_arr|
				attachments_updated << construct_and_save_files(options, byte_arr["PDFBytes"], byte_arr["Name"])
			end
		else
			attachments_updated << construct_and_save_files(options,options[:byte_array]["PDFBytes"],options[:byte_array]["Name"])
		end
		remote_data = @current_account.installed_app_data(:docusign).integrated_resources.find_by(remote_integratable_id: options[:envelope_id])
		remote_data.config_data[:attachments] = attachments_updated
		remote_data.save
		remove_old_attachments options[:doc_ids]
	end

	def construct_and_save_files options,byte_array, file_name
		data_f = StringIO.new(Base64.decode64(byte_array))
		paperclip_obj = Paperclip::StringioAdapter.new(data_f)
		paperclip_obj.original_filename = "#{file_name.split(/\.([^.]*)$/)[0]}.pdf" if file_name
		attachment = @contract.attachments.build({
    		:content => paperclip_obj,
    		:attachable_type => "Cmdb::Contract"
		})
		attachment.save! && attachment.id.to_s
	end

	def remove_old_attachments doc_ids
		attachments = @contract.attachments.find(doc_ids)
		begin
			attachments.each do |attachment|
				attachment.delete
			end
		rescue => e
			NewRelic::Agent.notice_error(e.backtrace)
		end
	end
end