class Project::TimeSheetsController < ApplicationController

	include ServiceHelpers::ServiceHandler
	include ProjectMethods
	include Project::CommonControllerMethods

  	before_action :project_timesheets_feature_check

	%w(create update destory toggle_timer).each do |element|
		define_method(element) {
			forward_to_service
			response = @parsed_response
			if response['status'] 
				time_entry = response['item']
				if element.to_sym == :toggle_timer
					render :partial => "itil/it_tasks/toggle_timer", :locals => {:time_entry => time_entry}
				else
					head :ok
				end		
			else
				errors = response['errors']
				head :internal_server_error
			end
		}
	end

	def project_timesheets_feature_check
		redirect_to project_path unless current_account.has_features?([:project, :timesheets])
	end

end