module Va::Observer::Constants

	WORKFLOW = "workflow".freeze
	
	FETCH_EVALUATE_ON_ID = {	
		"Helpdesk::Ticket" => :id,
		"Helpdesk::Note" => :notable_id,
		"SurveyResult" => :surveyable_id,
		"Helpdesk::TimeSheet" => :workable_id,
		"Itil::Ticket" => :ticket_id, 
		"Itil::TimeSheet" => :workable_id, 
		"Helpdesk::MajorMinorTicket" => :major_ticket_id,
		"Catalog::RequestedItem" => :service_request_id,
		"Cmdb::Request" => :requestable_id,
		"Itam::Cmdb::Request" => :requestable_id
	}

	FETCH_EVALUATE_ON_TYPE = {
		"Helpdesk::Note" => :notable,
		"SurveyResult" => :surveyable,
		"Helpdesk::TimeSheet" => :workable,
		"Itil::Ticket" => :ticket, 
		"Itil::TimeSheet" => :workable, 
		"Helpdesk::MajorMinorTicket" => :major_ticket 
	}

	FETCH_DOER_ID = { 	
		"Helpdesk::Note" => :user_id,
		"SurveyResult" => :customer_id,
		"Helpdesk::TimeSheet" => :user_id,
		"Itil::Ticket" => :current_user_id,
		"Itil::TimeSheet" => :user_id,
    	"Helpdesk::MajorMinorTicket" => :current_user_id,
    	"Catalog::RequestedItem" => :current_user_id,
    	"Cmdb::Request" => :current_user_id,
    	"Itam::Cmdb::Request" => :current_user_id
	}

	ASSOCIATED_CI_EVENTS = [:associated_asset_added, :associated_d42_asset_added, :associated_d42_resource_added, :associated_d42_device_added, :associated_d42_business_service_added]

  ASSOCIATED_IMPACTED_SERVICE_EVENTS = [:impacted_service_added, :impacted_d42_business_service_added]

	TICKET_EVENTS = [ :status, :priority, :ticket_type, :group_id, :responder_id, :due_by, :deleted, :spam,
		:time_sheet_action, :reply_sent, :only_reply_sent, :note_type, :customer_feedback, :approval_status, :child_ticket_added,
		:category, :sub_category, :item_category, :impact, :urgency, :requester_id, :source, :requested_item_field,
		:requested_item_added, :any_requested_item_added, :department_id_value,
		:acknowledged_by_id, :workspace_id, :subject, :description, :datetime_tc02, :datetime_tc03, :int_tc03, :requested_item_stage, :email_delivery_failed, :fr_response_sla_violated, :sla_violated] + ASSOCIATED_CI_EVENTS
  ITIL_EVENTS = [:note, :note_type] + ASSOCIATED_IMPACTED_SERVICE_EVENTS + ASSOCIATED_CI_EVENTS

	# TICKET_UPDATED = { :ticket_action => :update }
	INCIDENT_UPDATED = { ticket_action: :update, incident: :update }
	CASE_UPDATED = { ticket_action: :update, case: :update }
	QUERY_UPDATED = { ticket_action: :update, query: :update }
	ISSUE_UPDATED = { ticket_action: :update, issue: :update }
	REQUEST_UPDATED = { ticket_action: :update, request: :update }

	SERVICE_REQUEST_UPDATED = { ticket_action: :update, service_request: :update }
	ALERT_UPDATED = { ticket_action: :update, alert: :update }

	INCIDENT_CREATED = { ticket_action: :create, incident: :create }
	CASE_CREATED = { ticket_action: :create, case: :create }
	QUERY_CREATED = { ticket_action: :create, query: :create }
	ISSUE_CREATED = { ticket_action: :create, issue: :create }
	REQUEST_CREATED = { ticket_action: :create, request: :create }

	# Major incident events
	MAJOR_INCIDENT_CREATED = { ticket_action: :create, major_incident: :create }
	MAJOR_INCIDENT_UPDATED = { ticket_action: :update, major_incident: :update }

	SERVICE_REQUEST_CREATED = { ticket_action: :create, service_request: :create }
	ALERT_CREATED = { ticket_action: :create, alert: :create }	
	# TICKET_DELETED = { :ticket_action => :delete }
	# TICKET_MARKED_SPAM = { :ticket_action => :marked_spam }
	#TICKET_RESTORED = { :ticket_action => :restored }
	#TICKET_UNMARKED_SPAM = { :ticket_action => :unmarked_as_spam }

	CHECK_FOR_EVENT_SPECIAL_CASES = [ :deleted, :spam ]
	# UPDATE_EVENT_SPECIAL_CASES = { 
	# 												true => { :deleted => TICKET_DELETED, :spam => TICKET_MARKED_SPAM },
	# 											  #false => { :deleted => TICKET_RESTORED, :spam => TICKET_UNMARKED_SPAM }
	# 											}	  

end
