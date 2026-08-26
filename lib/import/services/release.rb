#things to be set in the respective imports
# source mapping,requester_id,responder_id,subject,description,priority_mapping,group_id,
class Import::Services::Release
	include Import::Constants
	include Import::Servicenow::CommonFunctions
	attr_accessor :release_params
	attr_reader :custom_fields_params


	def initialize(params)
		@release_params = params[:release_params]
		@custom_fields_params = params[:custom_fields_params]
		@current_account = Account.current
	end

	def create_release
		return false if check_release_exists @release_params[:import_id]
		@release_params[:created_at] = set_time @release_params[:created_at]
		@release = @current_account.releases.new(@release_params.except(:release_state_attr,:test_plan_attributes,:build_plan_attributes))
		if set_display_id_and_save_release
			save_custom_field
            save_release_state
            build_and_plan_test_attributes
			return @release
		else
			return nil
		end
	end

	private

		def set_display_id_and_save_release		
			begin
				display_id_exist = @current_account.releases.find_by(display_id: @release_params[:import_id])
				unless display_id_exist
					@release.display_id =  @release_params[:import_id]
				else
					@release.display_id = nil
				end  
				@release.save_itil_module!
			rescue => e
				FsLogger.import("Release creation failed for account_id::#{@current_account.id}, display_id::#{@release.display_id} and reason is #{e.message},params is #{@release_params} ")
				return false
			end	
			true
		end

		def save_custom_field
			begin
				unless @custom_fields_params.blank?
					@release.update_attribute(:custom_field_attributes,@custom_fields_params)
				end
			rescue => e
				if e.message.include?("Mysql2::Error: Data too long")
					char_field_names = @current_account.release_fields.custom_text_fields.map(&:name)
					@custom_fields_params.each do |field_name,field_value|
						@custom_fields_params[field_name] = field_value.truncate(255) if char_field_names.include?(field_name.to_s) && field_value.length > 255
					end
					@release.update_attribute(:custom_field_attributes,@custom_fields_params)
					FsLogger.import("Limit(255 chars) for custom text fields in release #{@release.display_id} was exceeded.So they are trimed to 255 chars")
				else
					FsLogger.import("Release Failed due to #{e.message} for release #{@release.display_id} when saving custom fields")
				end
			end	
		end

		def check_release_exists(import_id)
			@current_account.releases.find_by(import_id: import_id)
		end

		def save_release_state
            #need to add for more status if needed 
            release_state = @release_params[:release_state_attr]
			@release.release_state.assigned_at =  set_time_or_nil(release_state[:assigned_at]) if @release_params[:responder_id]
			@release.release_state.created_at = @release_params[:created_at]
			@release.release_state.save
        end
        
        def build_and_plan_test_attributes
            begin
                rel_plan = @release.build_build_plan(@release_params[:build_plan_attributes])
                rel_plan.save
                rel_test_plan = @release.build_test_plan(@release_params[:test_plan_attributes])
                rel_test_plan.save
            rescue => e
                FsLogger.import("Unable to save build/test plan due to #{e.message} for release #{@release.display_id}")
            end
        end
end