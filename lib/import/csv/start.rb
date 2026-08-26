class Import::Csv::Start

	include Helpdesk::ToggleEmailNotification
	include Import::Csv::FileUtil
	include Import::Csv::AgentGroup
	include Import::Csv::Solution
	
	attr_accessor :admin_user_id, :model_field, :custom_field, :type_of_import, :attachment_limit, :workspace_id, :username, :password

	def initialize(parameters={})
		self.admin_user_id = parameters[:admin_user_id]
		self.model_field = parameters[:model_field]
		self.custom_field = parameters[:custom_field]
		self.type_of_import = parameters[:type_of_import]
		self.attachment_limit = parameters[:attachment_limit]
		self.workspace_id = parameters[:workspace_id]
		self.username = parameters[:username]
		self.password = parameters[:password]
	end

	def perform
		@current_account = Account.current
		return if @current_account.blank?
		begin
			@file_location = save_csv @current_account
			@current_user = AdminUser.find(admin_user_id)
			disable_notification(@current_account)
			handle_migration
			enable_notification(@current_account)
			delete_csv_file (@file_location)
		rescue => e
			NewRelic::Agent.notice_error(e)
			puts "Error while importing data ::#{e.message}\n#{e.backtrace.join("\n")}"
			handle_error e.message
        end
	end

	#CSV Notes Import Parsing Logic Changed. Reason: Notes Expansion will not work if the notes created in our
	# DB are in descending order.{before_id will not be set correctly if notes imported are not in order of date created(ASC)}

	#Fix for above issue:
	# 1. Build all the notes belongs to a ticket in a single file. So For each ticket, a s3 file will be created
	# which will hold all the notes of that ticket.

	# At the time of building the notes for a ticket, sort all the notes . 

	def handle_migration

       set_agent_group_import
       set_solution_import
       
       unless type_of_import.eql? "note"
		  csv_data = CSV.foreach(@file_location, headers: true, quote_char: '~')
      BaseRedis::SpamWatcher.add_to_hash(Import::Constants.import_status_hash,"total_#{type_of_import}", csv_data.count)
      csv_data.each do |row|

			if @agent_group_import
				start_agent_group_import row.to_hash

			elsif @solution_import 
				start_solution_import row.to_hash				
			else
				 SidekiqWorker.enqueue( Import::Csv::Begin ,  { csv_row: row.to_hash,
		                                                        account_id: @current_account.id,
		                                                        model_field: model_field,
		                                                        custom_field: custom_field,
		                                                        type_of_import: type_of_import,
		                                                        attachment_limit: attachment_limit,
		         						workspace_id: workspace_id,
		                                                        username: username,
		                                                        password: password
		                                                        })
			end
		 end
	    
	    else
	   	  start_notes_import
	    end

        SidekiqWorker.enqueue_at(10.minutes.from_now, Import::Zen::ZendeskImportStatus, 
                                    { :account_id => @current_account.id,
                                     :current_user_id=> @current_user.id , :source => :csv})

	end

	private

	def set_agent_group_import
		 	@agent_group_import = (type_of_import == "agent_group")
		 	if @agent_group_import
		 	  @full_time_agents_count = @current_account.full_time_agents.count 
              @agent_limit = @current_account.subscription.agent_limit
		    end
		
	end

	def set_solution_import
		@solution_import = (type_of_import == "solution")
	end

	#CSV Notes Import Parsing Logic Changed. Reason: Notes Expansion will not work if the notes created in our
	# DB are in descending order.{before_id will not be set correctly if notes imported are not in order of date created(ASC)}

	#Fix for above issue:
	# 1. Build all the notes belongs to a ticket in a single file. So For each ticket, a s3 file will be created
	# which will hold all the notes of that ticket.

	# At the time of building the notes for a ticket, sort all the notes based on date created and then build. 

	def start_notes_import

        # create the temporary directory to hold all the ticket notes
		FileUtils.mkdir_p "/tmp/import/files/csv_notes_import_#{@current_account.id}"
        dir_path = "/tmp/import/files/csv_notes_import_#{@current_account.id}/"
        #store the file path of all the files created locally.
        @list_of_file_paths = []
        #ticket_note_hash will be hash with ticket_id as key and notes of an ticket as array of hashes.
        @ticket_note_hash = {}
        #previous ticket id is used to avoid too many file operations if file is sorted based on ticketid
        previous_ticket_id = nil
        model_field.symbolize_keys!
        
        begin
        csv_data = CSV.foreach(@file_location, headers: true, quote_char: '~')
        BaseRedis::SpamWatcher.add_to_hash(Import::Constants.import_status_hash,"total_notes", csv_data.count)
        csv_data.each do |row|
        	ticket_id = row[model_field[:ticket_id]].blank? ? 0 : row[model_field[:ticket_id]].strip.to_i

        	unless ticket_id.zero?             
               previous_ticket_id ||= ticket_id

               if previous_ticket_id == ticket_id
			     unless @ticket_note_hash[ticket_id]
			         @ticket_note_hash[ticket_id] = [row.to_hash]
			     else
			         @ticket_note_hash[ticket_id] << row.to_hash
		 	     end

               else
               	    # write the notes of an ticket to a local file.
               	    write_to_file previous_ticket_id,dir_path
					@ticket_note_hash = {}
					@ticket_note_hash[ticket_id] =  [row.to_hash]
					previous_ticket_id = ticket_id
			    end
			end
        end    

        write_to_file previous_ticket_id,dir_path if previous_ticket_id



       rescue => e
       	  NewRelic::Agent.notice_error(e)
	      puts "Error while reading csv data ::#{e.message}\n#{e.backtrace.join("\n")}"
	      handle_error e.message
       
       else 
       	s3_path = "csv_notes_import/#{@current_account.id}/"
		@list_of_file_paths.each do |file_path|
          file_name = file_path.split('/').last
          s3_url = s3_path + file_name
          CloudAdapter::Storage.store(s3_url, File.read(file_path), S3_CONFIG[:itil_bucket])
          SidekiqWorker.enqueue( Import::Csv::Begin , { csv_row: s3_url,
			                                                                   account_id: @current_account.id,
			                                                                   model_field: model_field,
			                                                                   custom_field: custom_field,
			                                                                   type_of_import: type_of_import,
			                                                                   attachment_limit: attachment_limit,
			                                                                   username: username,
			                                                                   password: password
			                                                           })
        end

       ensure 
       	 FileUtils.rm_r dir_path
       end
	end

	def write_to_file previous_ticket_id,dir_path

		file_name = "#{@current_account.id}_#{previous_ticket_id}.json"
		file_path = dir_path + file_name
		
		if File.file?(file_path)
	      note_hash = JSON.parse(File.read(file_path))
	      note_hash[previous_ticket_id.to_s] += @ticket_note_hash[previous_ticket_id]
	    else
	      note_hash = {}
	      @list_of_file_paths << file_path
	      note_hash[previous_ticket_id] = @ticket_note_hash[previous_ticket_id]
	    end

	    File.open(file_path,'w') {|f| f.write(note_hash.to_json)}

	end

end