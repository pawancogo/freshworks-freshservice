class Helpdesk::MajorMinorTicket < ApplicationRecord

	self.table_name = "helpdesk_major_minor_tickets"
	include Va::Observer::TicketObserverUtil
	include Va::Observer::CommonWorkflowUtil
	include ::UtilityConcerns::CentralService

	belongs_to_account

	attr_accessor :dont_update_hierarchy, :association_direction

	validates_uniqueness_of :major_ticket_id, :scope => [:minor_ticket_id, :account_id]

	belongs_to :major_ticket, :class_name => "Helpdesk::Ticket"
	belongs_to :minor_ticket, :class_name => "Helpdesk::Ticket"

	belongs_to :itil_minor, :class_name => "Itil::Ticket", :foreign_key => :minor_ticket_id, :primary_key => :ticket_id
	belongs_to :itil_major, :class_name => "Itil::Ticket", :foreign_key => :major_ticket_id, :primary_key => :ticket_id

	belongs_to :minor_archived_ticket, class_name: 'Helpdesk::ArchivedDB::Ticket', foreign_key: 'minor_ticket_id'
	belongs_to :major_archived_ticket, class_name: 'Helpdesk::ArchivedDB::Ticket', foreign_key: 'major_ticket_id'

	after_create :update_hierarchy, unless: :dont_update_hierarchy
	after_destroy :update_hierarchy
	
	after_commit ->(obj) { obj.send(:update_child_tickets_count_for_reports, "create"); obj.send(:publish_auto_refresh_updates)}, on: :create
	after_commit ->(obj) { obj.send(:update_child_tickets_count_for_reports, "destroy")}, on: :destroy

	before_create :update_observer_events
	after_commit :filter_observer_events, :if => :user_present?, on: :create
	after_commit :enqueue_workflow_job, on: :create
	
	central_publishable central_target: :ticket, blueprint: ::Ticket::TicketBlueprint, on: %i[create destroy]
	#For observer Rule
	def current_user_id
		User.current.try(:id)
	end

	def major_ticket
		super || major_archived_ticket
	end

	def minor_ticket
		super || minor_archived_ticket
	end

private
	def collect_model_changes
		begin
			@model_changes ||= {}
			super()
			if @central_changes.has_key?(:minor_ticket_id) || destroyed?
				@central_changes[:minor_ticket_properties] = {
					id: minor_ticket&.display_id,
					name: Helpdesk::HtmlSanitizer.plain(minor_ticket&.subject),
					human_display_id: minor_ticket&.human_display_id
				}
			end

			if @central_changes.has_key?(:major_ticket_id) || destroyed?
				@central_changes[:major_ticket_properties] = {
					id: major_ticket&.display_id,
					name: Helpdesk::HtmlSanitizer.plain(major_ticket&.subject),
					human_display_id: major_ticket&.human_display_id
				}
			end
			@central_changes[:association_direction] = association_direction if association_direction.present?
		rescue => e
			NewRelic::Agent.notice_error(e)
			@central_changes = nil
		end
	end

	def push_to_central_v2
		if destroyed?
			collect_model_changes
		end
		operation = transaction_include_any_action?([:create]) ? :create : :delete

		#for the major ticket.
		if major_ticket
			params = major_ticket.collect_properties_v2
			params[:central_changes][:model_changes] = minor_ticket_changes(operation) if @central_changes
			super(params)
		end

		return unless minor_ticket

		#for the minor ticket.
		params = minor_ticket.collect_properties_v2
		params[:central_changes][:model_changes] = major_ticket_changes(operation) if @central_changes
		# Platforms will ignore (Considering as duplicate) if the event_id is not unique. So, generating a new uuid for major_ticket
		generate_event_id
		super(params)
	end

	def major_ticket_changes operation
		h = {
			major_ticket_properties: @central_changes[:major_ticket_properties],
			operation: operation
		}
		h[:association_direction] = @central_changes[:association_direction] if @central_changes[:association_direction].present?
		h
	end

	def minor_ticket_changes operation
		h = {
			minor_ticket_properties: @central_changes[:minor_ticket_properties],
			operation: operation
		}
		h[:association_direction] = @central_changes[:association_direction] if @central_changes[:association_direction].present?
		h
	end

	def self.is_major? (mod)
    	exists?(:major_ticket_id => mod.major_ticket_id,:account_id => mod.account_id)
	end

	def central_v2_operation
		:update
	end

	def update_hierarchy
		if self.destroyed? #on destroy
			self.itil_minor.update_attribute(:hierarchy , 0) if self.itil_minor#make minor orphan
			unless Helpdesk::MajorMinorTicket.is_major? (self) #if it is still a major_incident, do not make it orphan
				self.itil_major.update_attribute(:hierarchy , 0) if self.itil_major
			end
		else #on create
			self.itil_minor.update_attribute(:hierarchy , 1) #mark as minor
			self.itil_major.update_attribute(:hierarchy , 2) unless self.itil_major.major_ticket? #mark as major
		end

	end
	
  def update_child_tickets_count_for_reports(action)
    begin
      return if Thread.current[:suppress_child_tickets_count]
      return unless itil_major && itil_major.ticket && itil_major.ticket.schema_less_ticket
      itil_major.ticket.schema_less_ticket.send("update_child_tickets_count", action)
      itil_major.ticket.schema_less_ticket.save
      itil_major.ticket.manual_publish_to_rmq("update", RabbitMq::Constants::RMQ_REPORTS_TICKET_KEY, {:manual_publish => true, :skip_comparison => true})
    rescue => e
      HelpdeskReports::Logger.log("Ticket Reports - child_tickets count update err", e)
    end
  end

  def publish_auto_refresh_updates
  	begin
      return unless itil_major && itil_major.ticket
      itil_major.ticket.manual_ar_publish("update".freeze, {:manual_publish => true, :child_ticket_update => true })
    rescue => e
      Rails.logger.info("Child ticket create/destroy AutoRefresh Publish error")
    end
  end

	# VA - Observer Rule 
	def update_observer_events
		@model_changes ||= {}
		@model_changes.merge!({:child_ticket_added => self.minor_ticket_id})
	end
  
	def push_to_central_v2?
		# TODO: Uncomment `!dont_update_hierarchy` if necessary. Commenting this to test consistency between V1 and V2 comparison
		# !dont_update_hierarchy
		true
	end
end
