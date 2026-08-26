class DetachWorkflow < BaseWorker
	sidekiq_options queue: :detach_workflow

    def perform(args)
    	# nullifying wf_event_id for deleted/draft workflows.
    	assoc_name = { ticket: :schema_less_tickets, change: :itil_changes, problem: :problems, release: :releases, asset: :config_items, task: :itil_tasks, configitem: :config_items, ittask: :itil_tasks, applicationuser: :cmdb_application_users, application_user: :cmdb_application_users }
    	col_name = { ticket: Helpdesk::SchemaLessTicket.wf_event_id, change: :wf_event_id, problem: :wf_event_id, release: :wf_event_id, asset: :wf_event_id, task: :wf_event_id, configitem: :wf_event_id, ittask: :wf_event_id, applicationuser: :wf_event_id, application_user: :wf_event_id }
    	module_type = args[:module_type].to_sym
		Account.current.send(assoc_name[module_type]).where(col_name[module_type] => args[:event_ids]).find_in_batches do |batch|
    		batch.each do |item|
    			item.update_column(col_name[module_type], nil)
    		end
    	end
    end
end
