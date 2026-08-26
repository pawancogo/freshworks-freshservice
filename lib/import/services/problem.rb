#things to be set in the respective imports
# source mapping,requester_id,responder_id,subject,description,priority_mapping,group_id,
class Import::Services::Problem
	include Import::Constants
	include Import::Servicenow::CommonFunctions
	attr_accessor :problem_params
	attr_reader :custom_fields_params


	def initialize(params)
		@problem_params = params[:problem_params]
		@custom_fields_params = params[:custom_fields_params]
		@current_account = Account.current
	end

	def create_problem
		return false if check_problem_exists @problem_params[:import_id]
		@problem_params[:created_at] = set_time @problem_params[:created_at]
		@problem = @current_account.problems.new(@problem_params.except(:problem_state_attr,:problem_cause_attributes,:problem_impact_attributes,:problem_symptom_attributes))
		if set_display_id_and_save_problem
			save_custom_field
            save_problem_state
            build_association_attributes
			return @problem
		else
			return nil
		end
	end

	private

		def set_display_id_and_save_problem	
			begin
				display_id_exist = @current_account.problems.find_by(display_id: @problem_params[:import_id])
				unless display_id_exist
					@problem.display_id =  @problem_params[:import_id]
				else
					@problem.display_id = nil
				end  
				@problem.save_itil_module!
			rescue => e
				FsLogger.import("Problem creation failed for account_id::#{@current_account.id}, display_id::#{@problem.display_id} and reason is #{e.message},params is #{@problem_params} ")
				return false
			end	
			true
		end

		def save_custom_field
			begin
				unless @custom_fields_params.blank?
					@problem.update_attribute(:custom_field_attributes,@custom_fields_params)
				end
			rescue => e
				if e.message.include?("Mysql2::Error: Data too long")
					char_field_names = @current_account.problem_fields.custom_text_fields.map(&:name)
					@custom_fields_params.each do |field_name,field_value|
						@custom_fields_params[field_name] = field_value.truncate(255) if char_field_names.include?(field_name.to_s) && field_value.length > 255
					end
					@problem.update_attribute(:custom_field_attributes,@custom_fields_params)
					FsLogger.import("Limit(255 chars) for custom text fields in problem #{@problem.display_id} was exceeded.So they are trimed to 255 chars")
				else
					FsLogger.import("Problem Failed due to #{e.message} for problem #{@problem.display_id} when saving custom fields")
				end
			end	
		end

		def check_problem_exists(import_id)
			@current_account.problems.find_by(import_id: import_id)
		end

		def save_problem_state
            #need to add for more status if needed 
            problem_state = @problem_params[:problem_state_attr]
            @problem.problem_state.closed_at = set_time(problem_state[:closed_at]) if @problem_params[:status] == 3
			@problem.problem_state.assigned_at =  set_time_or_nil(problem_state[:assigned_at]) if @problem_params[:responder_id]
			@problem.problem_state.created_at = @problem_params[:created_at]
			@problem.problem_state.save
        end
        
        def build_association_attributes
            begin
                association = [:problem_cause,:problem_impact,:problem_symptom]
                association.each do |association_name|
                    prob_association = @problem.send("build_#{association_name}",@problem_params["#{association_name}_attributes".to_sym])
                    prob_association.save
                end
            rescue => e
                FsLogger.import("Unable to save problem_cause/problem_impact/problem_symptom due to #{e.message} for problem #{@problem.display_id}")
            end
        end
end