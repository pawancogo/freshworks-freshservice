class Import::Servicenow::AttachmentImport 

 	include Import::Servicenow::CommonFunctions
 	include Import::Constants

 	attr_reader :snow_obj_sysid,:fs_model_obj_id,:snow_object,:model_obj_type

 	def initialize(parameters={})
 		user_name = parameters[:user_name]
	  	password = parameters[:password]
	  	domain_url = parameters[:domain_url]
	  	@snow_obj_sysid = parameters[:sys_id]
		@fs_model_obj_id = parameters[:model_obj_id]
		@model_obj_type = parameters[:model_obj_type]
		@snow_object = Import::Servicenow::RestClientWrapper.new({:user_name=>user_name,:password =>password,:domain_url => domain_url})
 	end
  
	def perform
		begin
		  	@current_account = Account.current 
			disable_notification(@current_account)
			start_attachment_import
		rescue RestClient::Unauthorized => e
			FsLogger.import("Stopping Import for account_id::#{@current_account.id} due to Attachment Import Failed  #{model_obj_type} - #{fs_model_obj_id},reason: #{e.message} ")
			handle_unauthorized_error(@current_account.id)
		rescue => e
			 FsLogger.import("Attachment Import Failed for #{model_obj_type} - #{fs_model_obj_id} => due to #{e.message}")
			 raise "error"
		ensure
			enable_notification(@current_account.id)
		end
	end

	private
		def start_attachment_import
			if model_obj_type == "ticket"
				model_obj = @current_account.tickets.find_by(display_id: fs_model_obj_id)
			elsif model_obj_type == "change"
				model_obj = @current_account.itil_changes.find_by(display_id: fs_model_obj_id)
			elsif model_obj_type == "release"
				model_obj = @current_account.releases.find_by(display_id: fs_model_obj_id)
			elsif model_obj_type == "problem"
				model_obj = @current_account.problems.find_by(display_id: fs_model_obj_id)
			end
			FsLogger.import("Attachment Import for #{model_obj_type} - #{fs_model_obj_id}")
			return unless model_obj
			save_attachment model_obj,snow_obj_sysid
		end

end