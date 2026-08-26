class Helpdesk::SchemaLessTicket < ApplicationRecord
  
	include BusinessHoursCalculation
	include HashUtil
	include PlanningConcern
        include ::SearchConcerns::Esv2CentralSync
	include ::SearchConcerns::EsIndex

	COUNT_COLUMNS_FOR_REPORTS = ["agent_reassigned", "group_reassigned", "reopened", 
                                  "private_note", "public_note", "agent_reply", "customer_reply", "requester_update"]

  NOTE_COUNT_METRICS = ["private_note", "public_note", "agent_reply", "customer_reply"]
  # @FS - added
  FS_COUNT_COLUMNS_FOR_REPORTS = ["associated_ci", "child_tickets", "task"]
	REPORT_COUNT_LIST = [:task_count, :private_note_count, :public_note_count]
  # long_tc06 -> created_by, datetime_tc02 -> planned_start_date, datetime_tc03 -> planned_end_date, int_tc03 -> planned_effort,
  # text_tc04 -> ml_tfs_attributes, long_tc04 -> acknowledged_by_id, long_tc05 -> status_page_ref_id
  SEARCH_INDEXED_TICKET_FIELDS = %w(to_emails long_tc06 datetime_tc02 datetime_tc03 int_tc03 text_tc04 long_tc04 long_tc05)

	self.table_name =  :helpdesk_schema_less_tickets
	self.primary_key = :id

	belongs_to :ticket, class_name: 'Helpdesk::Ticket', foreign_key: 'ticket_id', inverse_of: :schema_less_ticket

	belongs_to :sla_policy, :class_name => "Helpdesk::SlaPolicy", :foreign_key => "long_tc01"
	belongs_to :parent, :class_name => 'Helpdesk::Ticket', :foreign_key => 'long_tc02'

	belongs_to :workflow_event, class_name: "Workflow::WorkflowEvent", foreign_key: 'long_tc09'
	belongs_to :business_hour, class_name: 'BusinessCalendar', foreign_key: 'long_tc03'
	belongs_to :acknowledged_by, class_name: 'User', foreign_key: 'long_tc04'
    belongs_to :created_by_details, class_name: 'User', foreign_key: 'long_tc06'
	belongs_to_account
	belongs_to :assignment_policy, class_name: 'IntelligentAssignment::Policy', foreign_key: 'long_tc08', optional: true

	delegate :deleted, :responder_id, :sync_wlm, to: :ticket

	alias_attribute :skip_notification, :boolean_tc01
	alias_attribute :header_info, :text_tc01
	alias_attribute :st_survey_rating, :int_tc01
	alias_attribute :survey_rating_updated_at, :datetime_tc01
	alias_attribute :trashed, :boolean_tc02
	alias_attribute :sender_email, :string_tc03
	alias_attribute :access_token, :string_tc01
	alias_attribute :escalation_level, :int_tc02
	alias_attribute :sla_policy_id, :long_tc01
	alias_attribute :manual_dueby, :boolean_tc03
	alias_attribute :parent_ticket, :long_tc02
	alias_attribute :reports_hash, :text_tc02
	alias_attribute :summary, :text_tc03
	alias_attribute :ml_tfs_attributes, :text_tc04
	alias_attribute :sds_spam_score, :string_tc04
	alias_attribute :planned_start_date, :datetime_tc02
	alias_attribute :planned_end_date, :datetime_tc03
	alias_attribute :planned_effort, :int_tc03
	alias_attribute :planned, :boolean_tc04
	alias_attribute :owner_id, :responder_id
	alias_attribute :status_page_ref_id, :long_tc05
	alias_attribute :promoted_at, :datetime_tc04
	alias_attribute :additional_config_data, :text_tc05
	alias_attribute :irp_agent_suggestion_applied, :boolean_tc05
	alias_attribute :assignment_policy_id, :long_tc08
	alias_attribute :dex_asset_name, :string_tc02

	# Attributes with association
	alias_attribute :wf_event_id, :long_tc09
	alias_attribute :business_calendar_id, :long_tc03
	alias_attribute :acknowledged_by_id, :long_tc04
	alias_attribute :created_by, :long_tc06
	alias_attribute :conv_store_id, :long_tc07

	serialize :to_emails
	serialize :text_tc01, Hash
	serialize :text_tc02, Hash
	serialize :text_tc04, Hash
	serialize :text_tc05, Hash

	before_create :set_token
	after_commit :unset_detected_language, on: [:update]
	handle_record_not_unique(index: "index_helpdesk_schema_less_tickets_on_ticket_id_and_string_01", message: { access_token: :taken })

	scope :default_select, -> {
		select("id, ticket_id, account_id, to_emails, boolean_tc01, text_tc01, int_tc01, datetime_tc01, boolean_tc02, \
						string_tc03, string_tc01, int_tc02, long_tc01, boolean_tc03, long_tc02, text_tc02, text_tc03, text_tc04, text_tc05, string_tc04, \
						long_tc09, long_tc03, long_tc04, long_tc05, long_tc06, long_tc07, long_tc08, long_tc10, datetime_tc02, datetime_tc03, datetime_tc04, int_tc03, boolean_tc04, boolean_tc05, string_tc02")
	}

	def self.deleted_tickets(display_ids)
		local_scoper = Account.current.schema_less_tickets.joins("INNER JOIN helpdesk_tickets ON helpdesk_tickets.id=helpdesk_schema_less_tickets.ticket_id"\
                    " AND helpdesk_tickets.account_id = helpdesk_schema_less_tickets.account_id").where("helpdesk_tickets.deleted=1")
		local_scoper = local_scoper.where(["helpdesk_tickets.display_id IN  (?)", display_ids]) if display_ids
		query = Workspace::PermissibleQuery::Tickets.build(User.current, :delete_ticket)
		local_scoper = local_scoper.where(query)
		local_scoper
	end

	def unset_detected_language
		return unless account.freddy_translations_enabled?
		summary.present? && summary_changed_in_current_transaction? && ticket.update_summary_lang(nil)
	end

	def summary_changed_in_current_transaction?
		saved_change_to_text_tc03?
	end

	def self.trashed_column
		:boolean_tc02
	end

	def self.survey_rating_column
		:int_tc01
	end

	def self.survey_rating_updated_at_column
		:datetime_tc01
	end

	def self.escalation_level_column
		:int_tc02 
	end

	def self.wf_event_id
		:long_tc09
	end

	def self.planned_start_date_column
		:datetime_tc02
	end

	def self.planned_end_date_column
		:datetime_tc03
	end

	def self.promoted_at
		:datetime_tc04
	end

	def self.planned_effort
		:int_tc03
	end

	def self.planned_column
		:boolean_tc04
	end

	def self.ml_tfs_attributes
		:text_tc04
	end

	# knowledge_cue_info, knowledge_cue_info=
	# response_suggestion_info, :response_suggestion_info=, :summary_info
	[:knowledge_cue_info, :response_suggestion_info, :summary_info, :detected_languages, :detected_languages_change].each do |config_type|
		define_method config_type do
			val = text_tc04.dig(config_type)
			case val
			when Integer # We can add more types in future
				val
			else
				Hash(val)
			end
		end

		define_method "#{config_type}=" do |value|
			text_tc04[config_type] = value
		end
	end

	def reply_translation_disabled_user_ids
		data = text_tc04 || {}
		Array(data[:reply_translation_disabled_user_ids] || data["reply_translation_disabled_user_ids"])
	end

	def reply_translation_disabled_user_ids=(value)
		data = (text_tc04 || {}).dup
		data[:reply_translation_disabled_user_ids] = Array(value)
		self.text_tc04 = data
	end

	def skill_id
		text_tc04.dig(:skill_id)
	end

	def skill_id=(value)
		text_tc04[:skill_id] = value
	end

	# additional data config
	# survey_trigger_info, survey_trigger_info=
	[:survey_trigger_info, :alerts_info].each do |config_type|
		define_method config_type do
			Hash(text_tc05.dig(config_type))
		end

		define_method "#{config_type}=" do |value|
			text_tc05[config_type] = value
		end
	end

	[:source_portal_id].each do |config_type|
		define_method config_type do
			(text_tc05 || {})[config_type]
		end

		define_method "#{config_type}=" do |value|
			text_tc05[config_type] = value
		end
	end

	def self.business_calendar_id
		:long_tc03
	end

	def self.acknowledged_by_id
		:long_tc04
	end

	def self.status_page_ref_id
		:long_tc05
	end

	def self.created_by
        :long_tc06
    end

	def self.find_by_access_token(token)
		find_by(string_tc01: token)
	end

	#updating access_token for old tickets
	def update_access_token
		set_token
		self.update_columns(string_tc01: self.string_tc01)
	end
  
  # Methods for new reports starts here
	def set_first_assign_bhrs(created_at_time, first_assigned, group)
		return if reports_hash.has_key?("first_assign_by_bhrs")
		first_assign_by_bhrs = nil
		BusinessCalendar.execute(ticket.try(:group), ticket) do
			first_assign_by_bhrs = calculate_time_in_bhrs(created_at_time, first_assigned, group, ticket)
		end
  	self.reports_hash.merge!("first_assign_by_bhrs" => first_assign_by_bhrs)
	end
	
	def set_first_response_id(note_id)
		unless reports_hash.has_key?("first_response_id")
      first_responder_details = {
          "first_response_id" => note_id,
          "first_response_group_id" => ticket.group_id,
          "first_response_department_id" => ticket.department_id,
          "first_response_agent_id" => ticket.responder_id
      }
			reports_hash.merge!(first_responder_details)
			self.save
		end
	end

	def set_last_resolved_at(time)
		self.reports_hash['last_resolved_at'] = time
	end

  def update_report_hash
		self.reports_hash ||= {}
		REPORT_COUNT_LIST.each do |item|
			item_count = Thread.current[item].to_i
			self.reports_hash[item.to_s] = self.reports_hash[item.to_s].to_i + item_count unless item_count.zero?
		end
	end

	["agent", "group"].each do |type|
		define_method("set_#{type}_assigned_flag") do
			return if reports_hash.has_key?("#{type}_reassigned_flag")
			if reports_hash.has_key?("#{type}_assigned_flag")
				self.reports_hash.delete("#{type}_assigned_flag")
				flag_name = "#{type}_reassigned_flag"
			else
				flag_name = "#{type}_assigned_flag"
			end
		  self.reports_hash.merge!(flag_name => true)
		end
	end
	
  # @FS - changed
	(COUNT_COLUMNS_FOR_REPORTS + FS_COUNT_COLUMNS_FOR_REPORTS).each do |count_type|
		define_method("update_#{count_type}_count") do |action|
			if self.requires_reports_hash_init?
				self.init_reports_hash
				return
			end
			current_count = nil
			self.reports_hash = {} unless self.reports_hash.is_a?(Hash)
			previous_count = self.reports_hash["#{count_type}_count"]
			case action
			when "create"
				current_count = previous_count.to_i + 1
			when "destroy"
				current_count = (previous_count.to_i == 0 ? nil : previous_count.to_i -  1)
			end
			self.reports_hash["#{count_type}_count"] = current_count unless current_count.nil?
		end
	end
	# Methods for new reports ends here

  # @TODO - initializer
  def get_sr_qty_and_cost
    return unless self.ticket
    total_qty_requested = 0
    total_cost = 0.0
    self.ticket.catalog_items.select("catalog_items.cost, 
      catalog_requested_items.quantity").each do |item| 
      qty = item.quantity.to_i
      total_qty_requested += qty
      total_cost += (item.cost.to_f * qty)
    end
    {"total_qty_requested" => total_qty_requested, "total_cost" => total_cost}
  end

  def update_sr_qty_and_cost
    return if self.ticket.nil? || !self.ticket.service_request?
    if self.requires_reports_hash_init?
      self.init_reports_hash
      return
    end
    self.reports_hash = {} unless self.reports_hash.is_a?(Hash)
    self.reports_hash.merge!(get_sr_qty_and_cost)
  end

  def recalculate_note_counts
    return unless self.ticket
    recalculated_count = Hash.new(0)
    notes = self.ticket.notes.includes(:schema_less_note)
    notes.each do |note|
      category = note.send("reports_note_category")
      recalculated_count["#{category}"]+=1
    end
    NOTE_COUNT_METRICS.each { |metric| self.reports_hash["#{metric}_count"] = recalculated_count[metric] }
  end

  def recalculate_itil_counts
    return unless self.ticket
    self.reports_hash.merge!({
      "associated_ci_count" => self.ticket.cmdb_requests.count,
      "child_tickets_count" => self.ticket.major_ticket? ? self.ticket.minor_tickets_association.count : 0,
      "task_count" => self.ticket.itil_tasks.count,
    })
    self.reports_hash.merge!(get_sr_qty_and_cost) if self.ticket.service_request?
  end

  def requires_reports_hash_init?
    return unless self.ticket
    result = false
    begin
      result = self.ticket.persisted? && !(self.ticket.spam? || self.ticket.deleted?) && \
        !(self.reports_hash.is_a?(Hash) && self.reports_hash.key?("init_time"))
    rescue => e
      HelpdeskReports::Logger.log("Ticket Reports - requires_reports_hash_init? err", e, {account_id: Account.current.id, ticket_id: self.ticket_id})
    end
    result
  end

  def init_reports_hash
    begin
      self.reports_hash = {} unless self.reports_hash.is_a?(Hash)
      recalculate_note_counts
      recalculate_itil_counts
      self.reports_hash["init_time"] = Time.now.utc.to_fs(:db)
    rescue => e
      HelpdeskReports::Logger.log("Ticket Reports - init_reports_hash err", e, {account_id: Account.current.id, ticket_id: self.ticket_id})
      self.reports_hash = nil
    end
  end

  def access_token=(value)
  	# do nothing.
  	# update access_token only via set_token/update_access_token methods
  end

	def ticket_lifecycle_changes(event_time, group)
		last_updated_at = self.reports_hash["lifecycle_last_updated_at"].to_datetime
		action_time_in_bhrs = calculate_action_time_in_bhrs(last_updated_at, event_time, group)
		action_time_hash = {
				action_time_in_bhrs: action_time_in_bhrs,
				action_time_in_chrs: event_time - last_updated_at
		}
		action_time_hash
	end

  def update_lifecycle_changes(event_time, group, resolved_or_closed)
    self.reports_hash ||= {}
    current_ticket = self.ticket
    last_updated_at = self.reports_hash["lifecycle_last_updated_at"] || ([current_ticket.ticket_states.status_updated_at_was, current_ticket.ticket_states.assigned_at_was, current_ticket.created_at].compact.max)
    action_time_in_bhrs = calculate_action_time_in_bhrs(last_updated_at, event_time, group)
		action_time_hash = {
        action_time_in_bhrs: action_time_in_bhrs,
        action_time_in_chrs: event_time - last_updated_at
    }
    self.reports_hash["lifecycle_last_updated_at"] = event_time
    action_time_hash
  end

  def calculate_action_time_in_bhrs(start_time, end_time, group)
    time_in_bhrs = nil
    BusinessCalendar.execute(group, ticket) do
        time_in_bhrs = calculate_time_in_bhrs(start_time, end_time, group, ticket)
    end
    time_in_bhrs
  end

  # overriding planning concern methods
  def planning_attributes_changed?
    changed = (previous_changes.keys.map(&:to_sym) & [self.class.planned_start_date_column,  self.class.planned_end_date_column, self.class.planned_effort]).present?
    changed ||= ticket.previous_changes.include?('responder_id')
    changed
  end

  def dates_changed?
    previous_changes.include?(self.class.planned_start_date_column) || previous_changes.include?(self.class.planned_end_date_column)
  end

  def entity_unassigned?
    ticket.previous_changes.include?(:responder_id) && responder_id.nil?
  end

  def entity_id
    ticket.id
  end

  def entity_type
    'Helpdesk::Ticket'
  end

  def deleted_toggled?
  	false
  end

  def resource_calendar_data
    # todo avoid query by checking the planning attributes
    ticket.workload_data
  end

  def update_es_index(force_count_write = false)
    ticket.send_to_esv2_and_central(force_count_write) if ticket.present? && indexed_in_search?
  end

  def indexed_in_search?
    (saved_changes.keys & SEARCH_INDEXED_TICKET_FIELDS).any?
  end

  private

  def set_token
  	write_attribute(:string_tc01, digest_hash("#{Time.now.to_f} #{Random.rand(100)}", Helpdesk::SECRET_2))
  end

  def es_force_count_write?
    (previous_changes.keys & schema_ticket_count_es_columns).any?
  end

  def schema_ticket_count_es_columns
    %w(datetime_tc02 datetime_tc03 int_tc03 text_tc04 long_tc04 long_tc05)
  end
end
