class Import::Services::ItilNote
		
		attr_accessor :note_hash,:itil_obj

		def initialize(params)
		@note_hash = params[:note_params]
		@itil_obj = params[:itil_obj]
		@current_account = Account.current 
		end

		def create_note
			begin
				@note = @itil_obj.notes.build(@note_hash)
				@note.save
				return true
			rescue => e 
				FsLogger.import("Note Creation Failed for account_id::#{@current_account.id}, #{@itil_obj.class.name} #{@itil_obj.display_id},reason: #{e.message},note_params => #{@note_hash}")
				return false 
			end
		end
		
end