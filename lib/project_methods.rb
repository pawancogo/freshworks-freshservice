module ProjectMethods
	def parse_keys hash, result = {}
		hash.inject({}) do |hash, (key,value)| 
			result[JSON.parse(key)] = value.blank? ? value : parse_keys(value) 
		end
		result
	end

	def project_activity # Association and Dissociation
		project = self.project
		
		if !project.blank?
			project.symbolize_keys!
			@model_changes[:project_properties] = {
				display_id: project[:display_id],
				title: project[:title]
			}
			log_for = self.is_a?(Itil::Change) ? self : self.ticket
			module_type = self.is_a?(Itil::Change) ? "change" : "incident"
			proj_desc = self.project_id ? "itil.activities.#{module_type}.linked_to_project" : "itil.activities.#{module_type}.detached_from_project"
			desc = self.project_id ? "activities.projects.linked_to_#{module_type}" : "activities.projects.detached_from_#{module_type}"


			module_hash = {:owner => User.current, :description => "#{desc}.long" , :short_desc => "#{desc}.short", :activity_data => { :project_title => project[:title] } }
			create_log(log_for, module_hash)

			project_log = { :account_id => self.account_id,
	     					:activity => { :description => "#{proj_desc}.long", 
	     								:short_descr => "#{proj_desc}.short",
	                                    :user_id => module_hash[:owner].id,
										:activity_data => { :title => "#{project[:title]} (#PRJ - #{project[:display_id]})",
												   			:path => "/projects/#{project[:display_id]}",
												   			:name => project[:title], 
												   			:module_name => "#{log_for.subject}", 
												   			:module_type => log_for.class.name.demodulize.downcase 
												   		}, 
										:notable_id => project[:id], 
										:notable_type => "Project", 
										:created_at => Time.now 
							}
						}
			SidekiqWorker.enqueue(ServiceActivity, project_log)
		end
	end
end
