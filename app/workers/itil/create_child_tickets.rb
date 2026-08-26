class Itil::CreateChildTickets < BaseWorker
  include Catalog::RequestedItemCommonMethods
  include EmberCloudFilesHelper

  	sidekiq_options queue: :relatedtickets	

	  def perform(args)
	  	account = Account.current
	  	user = account.users.find args[:current_user_id]
	  	user.make_current
	  	parent = account.tickets.find_by(display_id: args[:parent_id])
	  	system_user = account.system_user_from_cache
	  	requested_for = parent.requested_for_user
      	child_tickets_count = 0
      Thread.current[:suppress_child_tickets_count] = true
        @associated_child_ticket_ids =  []
	  	args[:requested_item_values].each do |item_id, values|
	  		next unless values['selected']
	  		values.symbolize_keys!
	  		begin
		  		requested_item = account.catalog_items.active.visible.find(values[:item_id])
		  		ticket = account.service_requests.build(construct_ticket_hash(system_user,requested_for,requested_item, values, parent))
		  		ticket.build_ticket_body(:description_html => requested_item.description)
		  		ticket.build_itil_ticket(hierarchy: 1)
		  		catalog_requested_item = ticket.build_requested_catalog_items(requested_item, values)
		  		add_attachments_to_requested_item(catalog_requested_item, args[:attachments], args[:cloud_attachments]) if requested_item.is_attachment_visible?
		  		ticket.build_major_tickets_association(:major_ticket_id => parent.id, :dont_update_hierarchy => true) if parent.service_request?
          ticket.deleted = true unless parent.service_request?
					ticket.workspace_id = args[:workspace_id] || requested_item.workspace_id
		  		ticket.save_ticket!
		  		@associated_child_ticket_ids << ticket.id
          child_tickets_count += 1
		  	rescue => e
		  		NewRelic::Agent.notice_error(e, {:account_id => account.id, :parent_id => parent.id, :values => values.inspect})
		  	end
	  	end
			if child_tickets_count > 0
				parent.itil_ticket.hierarchy = 2
				parent.itil_ticket.save
			end
	  	ensure
		parent.enqueue_special_workflow_job
	  		$redis_others.del(Itil::RedisKeys::REQUEST_ITEM_SUMMARY % {:account_id => account.id, :ticket_id => parent.id})
        Thread.current[:suppress_child_tickets_count] = nil
        if parent && parent.schema_less_ticket
          unless parent.schema_less_ticket.reports_hash.is_a?(Hash)
            parent.schema_less_ticket.reports_hash = {"init_time" => Time.now.utc.to_fs(:db)}
          end
          parent.schema_less_ticket.reports_hash["child_tickets_count"] = child_tickets_count
          parent.schema_less_ticket.save
          parent.manual_publish_to_rmq("update", RabbitMq::Constants::RMQ_REPORTS_TICKET_KEY, {:manual_publish => true, :skip_comparison => true})
        end
        #Enable only when for central push v2 for ticket
        #parent.push_bulk_child_tickets_to_central_v2 @associated_child_ticket_ids
	  end

	  def construct_ticket_hash(system_user, requested_for, requested_item, item_values, parent)
  		subject = construct_ticket_subject(system_user, requested_for, requested_item, item_values)	
  		ticket_hash = build_hash(system_user, requested_for, subject)
		ticket_hash.merge!(:department_id => parent.department_id)
	  end

	def add_attachments_to_requested_item(catalog_requested_item, attachments, cloud_attachments)
    return unless Account.current.itsm_sr_item_attachment?
    item = catalog_requested_item.item
    associate_attachments(attachments[item.display_id.to_s], false, catalog_requested_item) if attachments[item.display_id.to_s].present?
    build_cloud_files_attachments(catalog_requested_item, cloud_attachments[item.display_id.to_s]) if cloud_attachments[item.display_id.to_s].present?
  end
end
