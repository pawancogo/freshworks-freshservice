#things to be set in the respective imports
# source mapping,requester_id,responder_id,subject,description,priority_mapping,group_id,
class Import::Services::Change
	include Import::Constants
	include Import::Servicenow::CommonFunctions
	attr_accessor :change_params
	attr_reader :custom_fields_params


	def initialize(params)
		@change_params = params[:change_params]
		@custom_fields_params = params[:custom_fields_params]
		@current_account = Account.current
	end

	def create_change
		return false if check_change_exists @change_params[:import_id]
		@change_params[:created_at] = set_time @change_params[:created_at]
		change_state = @change_params[:change_state_attr]
		@change_params.delete(:change_state_attr)
		@change = @current_account.itil_changes.new(@change_params)
		if set_display_id_and_save_change
			save_custom_field
			save_change_state change_state
			return @change
		else
			return nil
		end
	end

	private

		def set_display_id_and_save_change		
			begin
				display_id_exist = @current_account.itil_changes.find_by(display_id: @change_params[:import_id])
				unless display_id_exist
					@change.display_id =  @change_params[:import_id]
				else
					@change.display_id = nil
				end  
				@change.save_itil_module!
			rescue => e
				FsLogger.import("Change creation failed for account_id::#{@current_account.id}, display_id::#{@change.display_id} and reason is #{e.message},params is #{@change_params} ")
				return false
			end	
			true
		end

		def save_custom_field
			begin
				unless @custom_fields_params.blank?
					@change.update_attribute(:custom_field_attributes,@custom_fields_params)
				end
			rescue => e
				if e.message.include?("Mysql2::Error: Data too long")
					char_field_names = @current_account.change_fields.custom_text_fields.map(&:name)
					@custom_fields_params.each do |field_name,field_value|
						@custom_fields_params[field_name] = field_value.truncate(255) if char_field_names.include?(field_name.to_s) && field_value.length > 255
					end
					@change.update_attribute(:custom_field_attributes,@custom_fields_params)
					FsLogger.import("Limit(255 chars) for custom text fields in change #{@change.display_id} was exceeded.So they are trimed to 255 chars")
				else
					FsLogger.import("Change Failed due to #{e.message} for change #{@change.display_id} when saving custom fields")
				end
			end	
		end

		def check_change_exists(import_id)
			@current_account.itil_changes.find_by(import_id: import_id)
		end

		def save_change_state change_state
			#need to add for more status if needed 
			@change.change_state.closed_at = set_time(change_state[:closed_at]) if @change_params[:status] == 6
			@change.change_state.assigned_at =  set_time_or_nil(change_state[:assigned_at]) if @change_params[:responder_id]
			@change.change_state.created_at = @change_params[:created_at]
			@change.change_state.save
		end
end