module Import::Csv::FileUtil
	include Import::CommonFunctions
	def save_csv(account, attachment = nil)
		begin
	      attachment ||= account.csv_import.attachments.first
	      file = Paperclip.io_adapters.for(attachment.content)
	      upload_file_name = file.original_filename
	      @file_location = "/tmp/import/files/#{upload_file_name}"
	      FileUtils.mkdir_p "/tmp/import/files/"
	      File.open(@file_location , "wb") do |f|
	        f.write(file.read)
	      end  
	    rescue => e
	      Rails.logger.info "Error saving csv file: #{e.message}"
	      NewRelic::Agent.notice_error(e)
	      raise e
	    ensure
	      file.close
	      file.unlink
	    end  
	    @file_location
	end

	def delete_csv_file (file_location)
		Dir.chdir Rails.root
		FileUtils.rm_rf (file_location)
	end

	def handle_error error_message
		BaseRedis::SpamWatcher.hdel(Import::Constants::IMPORT_SET,@current_account.id)
		@current_account.csv_import.destroy
		Admin::DataImportMailer.freshservice_import_summary({ :user => @current_user,
          :domain => @current_account.full_domain,                                              
          :source => :CSV,
          :status => :Failed,
          :message => error_message,
          :item => type_of_import
      }).deliver_custom
		delete_fiter_params @current_account.id
	end
end
