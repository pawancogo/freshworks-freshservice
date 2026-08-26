class Catalog::RequestedItem < ApplicationRecord

	include Itil::SaveModelChanges
	include Va::Observer::ItilObserverUtil
	include Va::Observer::CommonWorkflowUtil
	include FormatDates
	include Catalog::TaskSchedulerMethods
	include Catalog::LoanedAssetHelper
	include Enrichment::Constant
	include Search::ElasticSearchIndex
	include ::UtilityConcerns::CentralService
	include LookupFields::Constants
  include LookupFields::HandlerMethods
  include ::InfraConcerns::BigBrother
  include ::SearchConcerns::EsIndex
  include Workspace::NonArchivedScope
  include ::SearchConcerns::Esv2CentralSync
  include ::Itam::CmdbRequestsAssociation
  include ::Ticket::RequestedItemCiAssociationConcern
  include Ticket::ItamLookupFieldsLoader
  include FormService::Formula::ModelMethods
  include FormService::Attachment::ModelMethods
  include HelpdeskAttachable::InstanceMethods
  include ServiceBot::AiAgent::A3ConversationResolver

	self.table_name = "catalog_requested_items"
	self.primary_key = :id
	belongs_to_account
	belongs_to :service_request, -> { where(ticket_type: "Service Request") }, class_name: "Helpdesk::Ticket"
	belongs_to :ticket, class_name: "Helpdesk::Ticket", foreign_key: :service_request_id
	belongs_to :archived_service_request, -> { where(ticket_type: "Service Request") }, class_name: "Helpdesk::ArchivedDB::Ticket", foreign_key: :service_request_id, inverse_of: :requested_catalog_items
  belongs_to :item, class_name: "Catalog::Item"
  has_one :requested_item_value, class_name: "Catalog::RequestedItemValue", foreign_key: :requested_item_id, 
    dependent: :destroy, inverse_of: :requested_item
  has_one :requested_item_additional_value, class_name: "Catalog::RequestedItemAdditionalValue", foreign_key: :requested_item_id, 
    dependent: :destroy
  has_one :requested_item_additional_value_ext, class_name: "Catalog::RequestedItemAdditionalValueExt", dependent: :destroy
  has_one :lookup_field_value, class_name: "LookupFieldValue", foreign_key: :object_id,
    dependent: :destroy
  has_one :multi_select_value, class_name: 'Catalog::RequestedItemMsValue', foreign_key: :requested_item_id, dependent: :destroy

  belongs_to :location,class_name: "Cmdb::Location"
  has_many :cmdb_requests, class_name: "Cmdb::Request", as: :requestable, dependent: :destroy
  has_many :application_requests, class_name: "Cmdb::ApplicationRequest", as: :requestable, dependent: :destroy

  has_many :fulfilled_items, class_name: "Cmdb::Request", foreign_key: :bigint_cr_01, dependent: :nullify
  has_many :fulfilled_software, class_name: "Cmdb::ApplicationRequest", foreign_key: :bigint_cr_01, dependent: :destroy
  has_many :fulfilled_devices, -> { where(item_type: Itam::Cmdb::Request::ITEM_TYPE[:devices]) }, class_name: "Itam::Cmdb::Request", foreign_key: :requested_item_id, dependent: :nullify
  has_many :fulfilled_itam_software, -> { where(item_type: Itam::Cmdb::Request::SOFTWARE_TYPE) }, class_name: "Itam::Cmdb::Request", foreign_key: :requested_item_id, dependent: :nullify
  has_many :config_items, -> { where(deleted: false, disabled: false) }, class_name: "Cmdb::ConfigItem", 
    through: :cmdb_requests, source: :item
  has_many :applications, class_name: 'Cmdb::Application', through: :application_requests, source: :item
  has_many :requested_documents, class_name: "Catalog::RequestedDocument", inverse_of: :requested_item
  has_one :active_requested_document, -> { active.order(id: :desc) }, class_name: "Catalog::RequestedDocument", foreign_key: :requested_item_id, inverse_of: :requested_item
  has_many :signature_requests, -> { where(deleted: false) }, foreign_key: :requested_item_id, class_name: 'SignatureRequest'
  has_many_attachments
  has_many_cloud_files
  has_many :default_attachments, -> { where('parent_type IS NULL') }, class_name: 'Helpdesk::Attachment', as: :attachable

  has_many :field_attachments, -> { where('parent_type IS NOT NULL') }, class_name: 'Helpdesk::Attachment', as: :attachable, dependent: :destroy
  accepts_nested_attributes_for :field_attachments

  validate :check_from_and_to , if: :loaned?

	xss_sanitize only: [:remarks]

	attr_accessor :avail_asset, :selected, :freddy_trace_id, :event_source, :feedback_type, :conversation_id,
               :retry_formula_sync_after_commit, :formula_sync_retry_after_seconds

	accepts_nested_attributes_for :requested_item_value, :update_only => true
	accepts_nested_attributes_for :lookup_field_value, update_only: true
	accepts_nested_attributes_for :multi_select_value, update_only: true

	scope :active, -> {
			query = ActiveRecord::Base.send(:sanitize_sql_array,
				['helpdesk_tickets.spam = false and helpdesk_tickets.deleted = false and helpdesk_tickets.ticket_type in (?)',
					TicketConstants::SR_TYPES_BY_NAME.keys])

    joins("inner join helpdesk_tickets on catalog_requested_items.account_id = helpdesk_tickets.account_id 
      and catalog_requested_items.service_request_id = helpdesk_tickets.id")
    .where(query)
  }

  strategic_scope :from_portal_workspaces
  scope :from_portal_workspaces_itsm, -> {
    return all if !Account.current.esm_multiple_portals_itsm? || Account.current.msp_enabled?
    return all if Portal.current_or_main.all_workspaces_mapped?
    joins(:item)
      .where(catalog_items: { workspace_id: Portal.current_or_main.workspace_display_ids })
  }

	central_publishable central_target: :requested_item, blueprint: ::Ticket::RequestedItemBlueprint

	before_save :set_stage_and_qty
  before_save :associate_asset, if: :allocation_conditions?
  before_save :set_association_model_changes
  before_save :lookup_value_changed?
  before_save :reset_checklist_id, if: :checklist_status_changed?
  before_create :set_item_type
  before_create :set_checklist_attributes
  after_commit :notify_stage_change, on: :update
  after_commit :enqueue_formula_sync_retry, on: %i[create update], if: -> { retry_formula_sync_after_commit }

  after_commit :loaner_stage_change, on: :update, if: :loaned?
  after_commit :set_due_by, on: :update, if: :loaned?
  after_commit :check_for_reminder, on: :update, if: :loaned?

  after_commit :update_model_changes
  after_commit :send_freddy_feedback, on: :create
  after_commit :auto_generate_document, on: :create, if: :valid_auto_generation?
  concerned_with :rabbitmq, :esv2_methods

  include ::Catalog::RequestedItem::Rabbitmq
  include ::Catalog::RequestedItem::Esv2Methods

	 # has_fields flexifield_classes: ['Catalog::RequestedItemValue'],
  #            form_id: 'catalog_item_form_id'

# @TODO - actions - change to symbols
	after_commit ->(obj) { obj.send(:update_service_request_data_for_reports, "create")}, on: :create

  after_commit ->(obj) { obj.send(:update_service_request_data_for_reports, "update")}, on: :update
  
  after_commit ->(obj) { obj.send(:update_service_request_data_for_reports, "destroy")}, on: :destroy

  before_destroy :cleanup_documents_and_attachments

  delegate :requester_id, :responder_id, :group_id,:department_id, to: :service_request, allow_nil: true, prefix: :sr
  
  include RabbitMq::Publisher
  
  include ::Itil::Activities

  # These two workflow callbacks(trigger_observer,trigger_create_observer) to be added in the last - Racing issue.
  after_commit :trigger_observer, on: :update
  after_commit :trigger_create_observer, on: :create
  after_commit :clear_memoized_variable, on: :update

  after_commit :update_ticket_es_index, on: [:create, :destroy]
  after_commit :delete_forever, on: :destroy, if: -> { is_a?(Catalog::Archived::RequestedItem) }
  after_commit :send_checklist_status_rts_event, on: :update, if: -> { saved_change_to_checklist_status? }

	REQUESTED_ITEM_STAGE = [
		[:requested, "catalog.activities.requested_item.stage.requested", 1],
		[:delivered, "catalog.activities.requested_item.stage.delivered", 2],
		[:cancelled, "catalog.activities.requested_item.stage.cancelled", 3],
		[:fulfilled, "catalog.activities.requested_item.stage.fulfilled", 4],
		[:partially_fulfilled, "catalog.activities.requested_item.stage.partially_fulfilled", 5]
	]

	LOANER_REQUESTED_ITEM_STAGE = [
		[:requested, "catalog.activities.requested_item.stage.requested", 1],
		[:reserved, "catalog.activities.requested_item.stage.reserved", 2],
		[:delivered, "catalog.activities.requested_item.stage.delivered", 3],
		[:cancelled, "catalog.activities.requested_item.stage.cancelled", 4],
		[:returned, "catalog.activities.requested_item.stage.returned", 5]
	]

	DOCUMENT_REQUESTED_ITEM_STAGE = [
          [:requested, "catalog.activities.requested_item.stage.requested", 1],
          [:cancelled, "catalog.activities.requested_item.stage.cancelled", 3],
          [:fulfilled, "catalog.activities.requested_item.stage.fulfilled", 4]
        ]

	enum checklist_status: {
		no_checklist: 0,
		rule_evaluation_pending: 1,
		no_checklist_matched: 2,
		checklist_matched: 3
	}

	def checklist_status_for_central
		{ id: self.class.checklist_statuses[checklist_status], name: checklist_status }
	end

	# REQUESTED_ITEM_STAGE_OPTIONS = REQUESTED_ITEM_STAGE.map { |i| [i[1], i[2]] }
	# REQUESTED_ITEM_STAGE_NAMES_BY_KEY = Hash[REQUESTED_ITEM_STAGE.map { |i| [i[2], i[1]] }]
	REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN = Hash[REQUESTED_ITEM_STAGE.map { |i| [i[0], i[2]] }]

	DOCUMENT_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN = Hash[DOCUMENT_REQUESTED_ITEM_STAGE.map { |i| [i[0], i[2]] }]

	# LOANER_REQUESTED_ITEM_STAGE_OPTIONS = LOANER_REQUESTED_ITEM_STAGE.map { |i| [i[1], i[2]] }
	# LOANER_REQUESTED_ITEM_STAGE_NAMES_BY_KEY = Hash[LOANER_REQUESTED_ITEM_STAGE.map { |i| [i[2], i[1]] }]
	LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN = Hash[LOANER_REQUESTED_ITEM_STAGE.map { |i| [i[0], i[2]] }]	

	ITEM_ATTRIBUTES = [:cost, :delivery_time]

	def self.all_stage_labels_by_name
		[REQUESTED_ITEM_STAGE, LOANER_REQUESTED_ITEM_STAGE, DOCUMENT_REQUESTED_ITEM_STAGE].flat_map(&:itself).to_h { |stage| [stage[0].to_s, I18n.t(stage[1])] }
	end

	def self.stage_name_by(type, stage_value)
		lt = (Catalog::ItemConstants::ITEM_TYPE[:loaner] == type)
		lt && (h = Hash[LOANER_REQUESTED_ITEM_STAGE.map { |i| [i[2], i[0]] }])
		lt || (h = Hash[REQUESTED_ITEM_STAGE.map { |i| [i[2], i[0]] }])
		h[stage_value]
	end

  def self.requested_item_stage_options
    REQUESTED_ITEM_STAGE.map { |i| [I18n.t(i[1]), i[2]] }
  end

  def self.requested_item_stage_names_by_key
    Hash[REQUESTED_ITEM_STAGE.map { |i| [i[2], I18n.t(i[1])] }]
  end

  def self.loaner_requested_item_stage_options
    LOANER_REQUESTED_ITEM_STAGE.map { |i| [I18n.t(i[1]), i[2]] }
  end

  def self.loaner_requested_item_stage_names_by_key
    Hash[LOANER_REQUESTED_ITEM_STAGE.map { |i| [i[2], I18n.t(i[1])] }]
  end

  def self.document_requested_item_stage_names_by_key
    Hash[DOCUMENT_REQUESTED_ITEM_STAGE.map { |i| [i[2], I18n.t(i[1])] }]
  end

  def self.checklist_freezable_stage?(stage, loaned: false)
    return stage == LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:delivered] if loaned

    stage == REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:fulfilled]
  end

	def requested_item_value_attributes=(attributes)
		self.build_requested_item_value unless self.requested_item_value
		build_requested_item_additional_value_ext if account.itsm_sr_new_fields? && !requested_item_additional_value_ext
		if attributes.present?
			valid_fields_hash(attributes)
			item_fields.each { |field|
				set_field_values(field, attributes)
				set_section_field_values(field, attributes) if field.has_section?
			}
		end
		requested_item_value.requested_item_additional_value.save if account.catalog_extra_fields? && !new_record? && requested_item_value.requested_item_additional_value&.changed?
		requested_item_additional_value_ext.save! if account.itsm_sr_new_fields? && !new_record? && requested_item_additional_value_ext&.changed?
	end

	def set_section_field_values field, attributes
		sec_option = self.requested_item_value.send(field.column_name)
		sec_field_ids = field.fetch_opted_choice(sec_option)
		field.sec_fields.each do |f|
			f.id.in?(sec_field_ids) ? set_field_values(f, attributes) : set_nil_field_values(f)
		end
	end

	def set_field_values(field, attributes)
		# Handle formula fields - store computed value in ext table's formulas JSON
		return store_formula_field_value(requested_item_additional_value_ext, field, attributes[field.name]) if field.formula_field?

		if field.lookup_field? # Handling for lookup fields present under dynamic sections.
			unless self.lookup_field_value
				self.build_lookup_field_value
				self.lookup_field_value.module_id = LOOKUP_FIELD_SUPPORTED_MODULES[:service_catalog]
			end
			self.lookup_field_value&.send("#{field.column_name}=", attributes[field.name])
		elsif field.multi_select_field?
			value = attributes[field.name]
			if value.nil?
				attributes[field.name] = []
			else
				val = (value.is_a?(Array) ? value : value.split(","))
				attributes[field.name] = field.multi_lookup_field? ? val.map(&:to_i) : val
			end
			ms_row = multi_select_value.present? ? multi_select_value : build_multi_select_value
			ms_row.multi_dropdown_data = ms_row.multi_dropdown_data.merge(field.column_name => attributes[field.name])
		elsif field.rich_text_field?
			requested_item_additional_value_ext.send("#{field.column_name}=", ::Helpdesk::HtmlSanitizer.clean(attributes[field.name]))
		elsif field.attachment_field?
			set_attachment_field_value(field, attributes)
		else
			if date_field_condition(field) && attributes[field.name].present?
				requested_item_value.set_date_value(field.column_name, attributes[field.name])
			else
				requested_item_value.send("#{field.column_name}=", (attributes[field.name].blank? ? ((field.service_field_type == :custom_checkbox) ? 0 : nil) : truncate_field_value(attributes[field.name], field.dropdown? )))
				field.nested_fields.each { |nf|
					requested_item_value.send("#{nf.column_name}=", attributes[nf.name].blank? ? nil : truncate_field_value(attributes[nf.name], true))
				} if field.dependent?
			end
		end
	end

  def set_nil_field_values(field)
    return clear_lookup_multi_data(field) if field.lookup_field? || field.multi_select_field?
    return requested_item_additional_value_ext&.send("#{field.column_name}=", nil) if field.rich_text_field?
    return field_attachments.where(parent_type: field.column_name).destroy_all if field.attachment_field?
    return store_formula_field_value(requested_item_additional_value_ext, field, nil) if field.formula_field?
    requested_item_value.send("#{field.column_name}=", nil)
    field.nested_fields.each do |nf|
      requested_item_value.send("#{nf.column_name}=", nil)
    end if field.dependent?
  end

  def clear_lookup_multi_data(field)
    lookup_field_value.send("#{field.column_name}=", nil) if field.lookup_field? && lookup_field_value.present?
    return unless field.multi_select_field? && multi_select_value.present?
    multi_data = multi_select_value.multi_dropdown_data
    multi_data[field.column_name] = []
    multi_select_value.multi_dropdown_data = multi_data
  end

  def item_display_id
    item.display_id
  end

	def requested_item_values
		item_fields.each_with_object({}) do |field, values|
			get_ri_field_details(field, values)
  			field.sec_fields.each { |fld| get_ri_field_details(fld, values) } if field.has_section?
		end || {}
	end

	def truncate_field_value(fld_val, truncate_fld_value = false)
	  truncate_fld_value ? fld_val&.truncate(Catalog::ItemFormField::DROPDOWN_CHOICE_LIMIT, omission: '') : fld_val
	end

	def get_ri_field_details field, values
		if field.formula_field?
			values[field.label] = get_formula_value(requested_item_additional_value_ext, field)
		elsif field.lookup_field?
			values[field.label] = self.lookup_field_value&.send(field.column_name)
		elsif field.multi_select_field?
			values[field.label] = msf_data(field, :value)
		elsif field.rich_text_field?
			values[field.label] = requested_item_additional_value_ext&.send(field.column_name)
		elsif field.attachment_field?
			values[field.label] = attachment_data(field)
		else
			values[field.label] = self.requested_item_value.field_value(field.column_name, field.is_date_only?)
			if field.dependent?
				field.nested_fields.each do |nested_field|
					values[nested_field.label] = self.requested_item_value.send(nested_field.column_name)
				end
			end
		end
	end

	def requested_item_values_activities (custom_fields)
		updated_fields = get_updated_field_details(custom_fields)
		updated_fields.each_with_object({}) do |field, values|
			raw_change = custom_fields_change_for_column(custom_fields, field.column_name)
			get_ri_field_details_activities(field, values, :value_as_str, raw_change)
		end || {}
	end

	def get_updated_field_details(custom_fields)
		updated_fields = []
		item.flat_fields.each do |field|
			next if field.field_type.eql?(Catalog::ItemConstants::CUSTOM_STATIC_RICH_TEXT) || field.column_name.nil?
			custom_fields.each_key do |column_name|
				updated_fields << field if field.column_name.to_s == column_name.to_s
			end
		end
		updated_fields
	end

	def get_ri_field_details_activities(field, values, fetch_type = :value, raw_change = nil)
		key = field.multilingual_display_name
		# Attachment payload may have symbol or string keys after JSON round-trip in Sidekiq
		attachment_value = attachment_payload_value(raw_change)
		if field.attachment_field? && attachment_value
			field_hash = { label: field.label, type: field.field_type, value: attachment_value }
		else
			value = fetch_ri_value(field, fetch_type)
			field_hash = { label: field.label, type: field.field_type, value: value }
		end
		field_hash[::Enrichment::Constant::FORMULA_FIELD_FLAG] = true if field.formula_field?
		values[key] = field_hash
		values
	end

	def fetch_ri_value(field, fetch_type)
		if field.field_type == Enrichment::Constant::CUSTOM_PARAGRAPH
			Enrichment::Constant::MODIFIED_FIELD
		elsif field.rich_text_field?
			# RTE fields should show only "Modified" without content
			Enrichment::Constant::MODIFIED_FIELD
		elsif field.formula_field?
			get_formula_value(requested_item_additional_value_ext, field)
		elsif field.lookup_field? && lookup_field_value.present?
			fetch_lookup_field_value(field, lookup_field_value.send(field.column_name))
		elsif field.multi_select_field?
			msf_data(field, fetch_type)
		elsif field.is_date_only?
			requested_item_value.get_date_value(field.column_name, field.is_date_only?)&.strftime('%F')
		elsif field.attachment_field?
			attachment_data(field)
		else
			requested_item_value.send(field.column_name)
		end
	end

	 # approver_visible_fields param is only expected in case of mobile api requests.
  def items_field_details(translate: false, approver_visible_fields: false)
		fields = approver_visible_fields ? item.non_content_portal_visible_approver_fields : item.non_content_portal_visible_fields
		fields.each_with_object([]) do |field, values|
		   values << get_field_hash(field, translate)
		end || []
	end

	def fetch_lookup_field_value(field, column_value)
	  field.bo_lookup? ? bo_source_values(field.bo_id, column_value) : LookupFields::ViewHandler.get_datasource_value(field.data_source, column_value)
	end

	def fetch_non_lookup_field_value(field, translate = false)
		if field.formula_field?
		  get_formula_value(requested_item_additional_value_ext, field)
		elsif field.field_type == Catalog::ItemConstants::CUSTOM_DATE
		  requested_item_value.get_date_value(field.column_name, field.field_options[:date_only])
		elsif field.multi_select_field?
		  ms_values = msf_data(field, :value)
		  translate ? translate_ms_values(field, ms_values) : ms_values
		elsif field.rich_text_field?
			requested_item_additional_value_ext&.send(field.column_name)
		elsif field.attachment_field?
			attachment_data(field, view: :custom_attachment_field_support)
		else
		  f_value = requested_item_value.send(field.column_name)
			(translate && (field.dropdown? || field.dependent?)) ? translate_value(field, f_value) : f_value
		end
	end

	def get_field_hash(field, translate = false)
		if field.lookup_field? # Send display value to Conversation UI
		  value = fetch_lookup_field_value(field, lookup_field_value&.send(field.column_name))
		else
		  value = fetch_non_lookup_field_value(field, translate)
		end
		{
				id: field.id,
				parent_id: field.parent_id,
				position: field.position,
				name: field.name,
				label: translate ? field.translated_label : field.label,
				value: value,
				field_type: field.field_type,
				field_options: field.field_options,
				nested_fields: field.dependent? ? item_nested_field_details(field.nested_fields, translate) : [],
				section_fields: field.has_section? ? section_field_details(field, translate) : []
		}
	end

	def item_nested_field_details(nested_fields, translate = false)
		nf_values = []
		nested_fields.each do |nf|
			nf_values << {
							id: nf.id,
							parent_id: nf.parent_id,
							position: nf.position,
							label: translate ? nf.translated_label : nf.label,
							field_type: nf.field_type,
							value: translate ? translate_value(nf, requested_item_value.send(nf.column_name)) : requested_item_value.send(nf.column_name)
						}
		end
		nf_values
	end

	def section_field_details(field, translate = false)
		sec_fields = []
		sec_option = requested_item_value.send(field.column_name)
		return [] unless sec_option.present?
		dependent_ids = field.fetch_opted_choice(sec_option)
		dependent_ids.each do |field_id|
			sf = field.fetch_portal_sec_field_by_id(field_id)#from portal
			next unless sf
			sec_fields << get_field_hash(sf, translate)
		end
		sec_fields
	end

	def requested_item_values_for_mob
		item_fields.select { |fld| fld.field_options["visible_in_portal"] == "true" }.each_with_object({}) do |field, values|
			if field.formula_field?
				values[field.label] = get_formula_value(requested_item_additional_value_ext, field)
			elsif field.lookup_field?
        lf_value = fetch_lookup_field_value(field, lookup_field_value&.send(field.column_name) )
				values[field.label] = lf_value if lf_value
			elsif field.multi_select_field?
				values[field.label] = multi_select_value.present? ? multi_select_value.multi_dropdown_data[field.column_name] : nil
			elsif field.rich_text_field?
				values[field.label] = requested_item_additional_value_ext&.send(field.column_name)
			elsif field.attachment_field?
				values[field.label] = attachment_data(field)
			else
				values[field.label] = self.requested_item_value.send(field.column_name)
				if field.dependent?
					field.nested_fields.each do |nested_field|
						values[nested_field.label] = self.requested_item_value.send(field.column_name)
					end
				end
			end
		end || {}
	end

  def fulfilled_quantity
    if Account.current.itam_powered_from_device42?
      if permanent?
        fulfilled_devices.size
      else
        fulfilled_itam_software.size
      end
    elsif item.ci_type&.is_consumable?
      fulfilled_items.sum(Cmdb::Request.quantity_field)
    elsif permanent?
      fulfilled_items.size
    else
      fulfilled_software.size
    end
  end

	def fulfilled?
		self.quantity <= fulfilled_quantity
	end

	def stage_name
		loaned? ? self.class.loaner_requested_item_stage_names_by_key[self.stage] :
		self.class.requested_item_stage_names_by_key[self.stage]
	end

	def cancelled?
		self.stage == (loaned? ? LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:cancelled] : REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:cancelled])
	end

	def delivered?
		self.stage == (loaned? ? LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:delivered] : REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:delivered])
	end

	def reserved?
		self.stage == LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:reserved]
	end

	def returned?
		self.stage == LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:returned]
	end

	def catalog_item
		self.item.try(:name)
	end

	def stage_hash
		{id: stage, name: stage_name}
	end

	def location_info
		(location_id && location) ? { id: location_id, name: location.name } : nil
	end

	def update_ticket_es_index
		service_request&.update_es_index(true)
	end

	# custom_field_hash_v2 returns an array of hashes with all custom_fields except content_field
	def custom_field_hash_v2
		load_requested_item_itam_lookup_fields_values(self)
		item.agent_fields.each_with_object([]) { |cf, arr|
			push_custom_fields(cf, arr)
			cf.fields.each {|fld| push_custom_fields(fld, arr)} if cf.has_section?
		}
	end

	# custom_fields_va_hash returns an array of hashes with all custom_fields except content_field
	def custom_fields_va_hash
		item.fields.each_with_object([]) do |custom_field, custom_fields_array|
			push_custom_field_hash(custom_field, custom_fields_array)
			custom_field.fields.each { |field| push_custom_field_hash(field, custom_fields_array) } if custom_field.has_section?
		end
	end

	def custom_fields_requester_va_hash
		item.fs_portal_requester_visible_fields.each_with_object([]) do |custom_field, custom_fields_array|
			push_custom_field_hash(custom_field, custom_fields_array)
			custom_field.fs_portal_requester_visible_fields.each { |field| push_custom_field_hash(field, custom_fields_array) } if custom_field.has_section?
		end
	end

	def deleted_field_arr(deleted_field, arr)
		push_custom_fields(deleted_field, arr)
		deleted_field.fields.each { |fld| push_custom_fields(fld, arr) } if deleted_field.has_section?
		arr
	end

	def push_custom_fields cf, arr
				# Commenting multiselect temporarily. Will be enabled when we support reporting or rule engine is changed
    return if cf.content_field?
		arr.push(construct_field_hash(cf))
		if cf.field_type.eql? 'nested_field'.freeze
			cf.nested_fields.map { |item| arr.push(construct_field_hash(item, 'nested_field'.freeze)) }
		end
	end

	def parse_model_changes(_changes)
		if _changes.has_key?(:stage_name)
			_changes[:stage_name] = [DONT_CARE_VALUE, _changes[:stage_name]]
		end
		if _changes.has_key?(:name)
			_changes[:name] = [DONT_CARE_VALUE, _changes[:name].last]
		end
		_changes[:custom_fields] = requested_item_values_activities(_changes[:custom_fields]) if _changes.key?(:custom_fields)
		_changes[:translate] = true
		_changes[:service_item_id] = item_id # to get item_translations
		_changes
	end

	def to_mob_json		
		as_json(                                  
		    :methods => [:stage_name,:requested_item_values_for_mob],
		    :only => [:service_request_id,:quantity],		    
		    :include => { :item => {:only => [:id,:name,:quantity_visibility,:cost_visibility]}}
		)
    end

  	def requested_item_cost
  		self.item.cost.to_f * self.quantity.to_f
  	end

	def requested_item_total_cost
		item.is_cost_visible? ? "#{"%.2f" % requested_item_cost}" : nil
	end

  def item_cost_with_currency
    "#{Account.current.currency_symbol}#{requested_item_cost}" if item.is_cost_visible?
  end

  	def respond_to?(attribute, include_private=false)
  		return false if respond_to_overrides(attribute)
  		super(attribute, include_private) || item_property?(attribute) || custom_field_names.include?(attribute.to_s)
  	end

	# Workflow supporting methods starts here
	def lookup_field(value)
		unless @lookup_data.present?
			@lookup_data = {}.tap { |h| item.lookup_fields.each { |f| h[f.name] = lookup_field_value&.safe_send(f.column_name) } }
			@lookup_data.merge!({}.tap { |h| item.multi_lookup_fields.each { |f| h[f.name] = multi_select_value&.multi_dropdown_data[f.column_name] } }) if multi_select_value&.multi_dropdown_data.present?
		end
		@lookup_data[value[:name]]
	end

	def multi_select_field(value)
		msf_value = msf_values[value[:name]]
		msf_value.map { |data| data[:id] } if msf_value.present?
	end
	# Workflow supporting methods ends here

	def method_missing(method, *args, &block)
		begin
			super
		rescue NoMethodError, NameError => e
			return item.send(method) if item_property?(method)
			method = method.to_s
			include_archived = args.first.is_a?(Hash) && args.first[:include_archived]
			field_names = include_archived ? custom_field_names_with_archived : custom_field_names
			if field_names.include?(method)
				field_values = include_archived ? custom_field_values_with_archived : custom_field_values
				return field_values[method]
			end
			raise e
		end
	end

	def cancel_reason
		return unless self.cancelled?
		content = CustomTranslate.by_strategy('catalog.service_request.form.stage_cancel_reason')
		content << "<br>"
		content << "#{self.remarks}"
		content << "<br><br>"
		content.html_safe
	end
  	
	def custom_field_values
  		@field_values ||= item_fields.each_with_object({}) do |field, values|
  			get_field_values(field, values)
  			field.sec_fields.each { |f| get_field_values(f, values) } if field.has_section?
		end
  	end

	def custom_field_values_with_archived
		@field_values_with_archived ||= item_fields_with_archived.each_with_object({}) do |field, values|
			get_field_values(field, values)
			field.sec_fields.each { |f| get_field_values(f, values) } if field.has_section?
		end
	end

	def get_field_values(field, values)
		if field.formula_field?
			values[field.name] = get_formula_value(requested_item_additional_value_ext, field)
		elsif field.lookup_field?
			lf_object_id = lookup_field_value&.send(field.column_name)
			lf_value = fetch_lookup_field_value(field, lf_object_id)
			values[field.name] = lf_value ? {id: lf_object_id.to_s, name: lf_value  } : nil
		elsif field.multi_select_field?
			values[field.name] = msf_data(field)
		elsif field.is_date_only?
			values[field.name] = requested_item_value.get_date_value(field.column_name, true)
		elsif field.rich_text_field?
			values[field.name] = sanitized_rich_text_value(field)
		elsif field.attachment_field?
			values[field.name] = attachment_data(field)
		else
			values[field.name] = requested_item_value.send(field.column_name)
			field.nested_fields.each { |n_f| values[n_f.name] = requested_item_value.send(n_f.column_name) } if field.dependent?
		end
	end

	def custom_field_v2_param_values(options = {})
		translate = options[:translate] ? true : false
		filtered_fields = options[:approver_visible_fields].present? ? approver_visible_item_fields : item_fields
		@field_values ||= filtered_fields.each_with_object({}) do |field, values|
			get_v2_param_field_values(field, values, Current.private_api?, false, translate)
			field.sec_fields.each { |f| get_v2_param_field_values(f, values, Current.private_api?, false, translate) } if field.has_section?
		end
	end

	def custom_field_support_v2_param_values
		support_portal = true
		@field_values ||= portal_item_visible_fields.each_with_object({}) do |field, values|
			get_v2_param_field_values(field, values, false, support_portal)
			field.portal_sec_fields.each { |f| get_v2_param_field_values(f, values, false, support_portal) } if field.has_section?
		end
	end

	def msf_data(field, fetch_type = nil)
		msf_value = msf_values[field.name]
		return unless msf_value.present?
		if fetch_type == :id
			value = msf_value.map { |data| data[:id] }
		elsif fetch_type == :value
			value = msf_value.map { |data| unescape_html(data[:name], Current.private_api?) }
		elsif fetch_type == :value_as_str
			value = msf_value.map { |data| data[:name] }.join(", ")
		else
			value = msf_value
		end
		value
	end

	def get_v2_param_field_values(field, values, lookup_field_hash = false, support_portal = false, translate = false)
		if field.formula_field?
			values[field.api_name] = get_formula_value(requested_item_additional_value_ext, field)
		elsif field.lookup_field?
			get_v2_param_lookup_field_values(field, values, lookup_field_hash, support_portal)
		elsif field.multi_select_dropdown?
			get_v2_param_ms_dropdown_field_values(field, values, support_portal, translate)
		elsif field.multi_lookup_field?
			values[field.api_name] = (lookup_field_hash || support_portal) ? msf_data(field) : msf_data(field, :id)
		elsif field.number_field? && lookup_field_hash # lookup_field_hash is basically private api response check. Number field as string in private api response.
			values[field.api_name] = requested_item_value.send(field.column_name)&.to_s
		elsif field.rich_text_field?
			values[field.api_name] = requested_item_additional_value_ext&.send(field.column_name)
		elsif field.attachment_field?
			values[field.api_name] = attachment_data(field)
		else
			get_param_other_field_values(field, values, support_portal, translate)
		end
	end

	def get_v2_param_ms_dropdown_field_values(field, values, support_portal, translate = false)
		field_name = field.api_name
		values[field_name] = support_portal ? msf_data(field) : msf_data(field, :value)
		values[field_name] = translate_ms_values(field, values[field_name]) if translate
	end

	def get_v2_param_lookup_field_values(field, values, lookup_field_hash, support_portal)
		values[field.api_name] = support_portal ? get_lookup_field_value(field, true) : get_lookup_field_value(field, lookup_field_hash)
	end

	def get_param_other_field_values(field, values, support_portal, translate = false)
		private_api = Current.private_api?
		field_name = field.api_name
		values[field_name] = field.is_date_only? ? requested_item_value.get_date_value(field.column_name, field.is_date_only?)&.strftime('%F') :
		                          unescape_html(requested_item_value.send(field.column_name), private_api)
		values[field_name] = translate_value(field, values[field_name]) if translate && field.dropdown?
		field.nested_fields.each do |n_f|
			nf_name = support_portal ? n_f.api_name : n_f.api_name(!private_api)
			values[nf_name] = unescape_html(requested_item_value.send(n_f.column_name), private_api) # nested is passed as false for private API to handle the duplicate nested field names.
			values[nf_name] = translate_value(n_f, values[nf_name]) if translate
		end if field.dependent?
	end

	def translate_ms_values(field, values)
		return values if values.blank?
		values.map { |value| field.translate_choice_value(choice_value: value) }
	end

	def translate_value(field, value)
		return value if value.nil?
		field.translate_choice_value(choice_value: value)
	end

	def get_lookup_field_value(field, lookup_field_hash = false)
		lf_object_id = lookup_field_value&.send(field.column_name)
		return lf_object_id unless lookup_field_hash
		lf_value = fetch_lookup_field_value(field, lf_object_id)
		if lf_value
			result = { id: lf_object_id, name: lf_value }
			result[:text] = lf_value if ITAM_LOOKUP_DATA_SOURCE_ID_TO_CI_CATEGORY[field.data_source].present?
			result
		else
			nil
		end
	end

    # Returns hash Eg. {"cf_lookup_location_1"=>{id: 11, name: "India"}, "cf_lookup_assets_1"=>{id: 3, name: "Laptop", display_id: 2}}
    def lookup_field_values
      return nil unless lookup_field_value
			load_requested_item_itam_lookup_fields_values(self)
      @lookup_field_values ||= {}
      datasource_value_hash = {}
	  bo_value_hash = {}
      lookup_fields.each do |field|
		if field.bo_lookup?
			bo_value_hash[field.bo_id] ||= {}
			bo_value_hash[field.bo_id][field.name] = lookup_field_value.send(field.column_name)
		else
          datasource = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source] || LookupFields::Constants::ITAM_DATA_SOURCES_TOKEN_BY_KEY[field.data_source]
          datasource_value_hash[datasource] ||= {}
          datasource_value_hash[datasource][field.name] = lookup_field_value.send(field.column_name)
		end
      end
      @lookup_field_values = get_source_values(datasource_value_hash)
	  @lookup_field_values.merge!(bo_values(bo_value_hash)) if bo_value_hash.present?
	  @lookup_field_values
    end

	def fetch_field_value_for_approvals(field)
		if field.formula_field?
			requested_item_additional_value_ext&.get_formula_field_value_for_approvals(field)
		elsif field.field_type == Catalog::ItemConstants::CUSTOM_DATE
			requested_item_value.get_date_value(field.column_name, field.field_options[:date_only])
		elsif field.attachment_field?
			attachment_objects(field)
		elsif field.rich_text_field?
			requested_item_additional_value_ext&.send(field.column_name)
		else
			requested_item_value.send(field.column_name)
		end
	end

    def lookup_fields
      @lookup_fields ||= self.item.lookup_fields
    end

    # def lookup_field_columns_by_data_source
    #   @lookup_field_columns_by_data_source ||= {}
    #   lookup_fields.each do |lookup_field|
    #     data_source = lookup_field.data_source
    #     if @lookup_field_columns_by_data_source.key?(data_source)
    #       @lookup_field_columns_by_data_source[data_source].push(lookup_field.column_name)
    #     else
    #       @lookup_field_columns_by_data_source[data_source] = [lookup_field.column_name]
    #     end
    #   end
    # end

 	def loaned?
  		self.item_type == Catalog::ItemConstants::ITEM_TYPE[:loaner]
  	end

  	def permanent?
  		self.item_type == Catalog::ItemConstants::ITEM_TYPE[:permanent]
  	end

    def software?
      item_type == Catalog::ItemConstants::ITEM_TYPE[:software]
    end

    def document?
      item_type == Catalog::ItemConstants::ITEM_TYPE[:document]
    end

		def restricted_document?
			item.document_template.restricted
		end

    def esign_document?
      return false unless document?

      item.esign_document?
    end

  	def cmdb_requests_attributes=(req_attr)
			RequestStore.store[TicketConstants::ASSOCIATE_CI_TO_TICKET] = true
			errors.add(:base, I18n.t("catalog.service_request.asset_not_avail")) and return false unless check_availability(req_attr["item_ids"])
    	cmdb_requests.create(from_date: from_date, to_date: to_date, item_id: req_attr["item_ids"])
  	end

  	def schedule_reminder
 		SidekiqWorker.enqueue(Scheduler::TaskScheduler, schedule_args(account,from_date,to_date,service_request_id,true,"sc_lr".freeze))
  	end

  	def deschedule_reminder
		SidekiqWorker.enqueue(Scheduler::TaskScheduler, delete_args(account,service_request_id,"sc_lr".freeze))
  	end

  	def replace_ci(asset_id)
  		self.errors.add(:base,I18n.t("catalog.service_request.asset_not_avail")) and return false unless check_availability(asset_id, true)
  		cmdb_req = cmdb_requests.first
      ActiveRecord::Base.transaction do
        cmdb_req&.destroy!
        cmdb_requests.create!(item_id: asset_id, item_type: Itam::Cmdb::Request.cmdb_request_devices_item_type, from_date: from_date, to_date: to_date)
      end
	end

    def to_liquid
    	@requested_item_drop ||= Itil::CatalogRequestedItemDrop.new self
 	end

 	def current_user_id
     	User.current.try(:id)
  	end

    def lookup_ids_hash
		data = {}
		@msf_data ||= multi_select_value&.multi_dropdown_data
		@lf_data ||= lookup_field_value
		item.all_lookup_fields.each do |field|
			data[field.name] = (field.lookup_field? ? @lf_data&.safe_send(field.column_name) : @msf_data&.dig(field.column_name))
		end
		data
	end

	def custom_fields_hash(strip_id: true, raw_lookup: false, context: :email)
		item.agent_fields.each_with_object({}) do |cf, field_hash|
			ci_field_hash(strip_id, cf, field_hash, raw_lookup, context)
			if cf.has_section?
				cf.sec_fields_with_content_fields.each do |fld|
					ci_field_hash(strip_id, fld, field_hash, raw_lookup, context)
				end
			end
		end || {}
	end

	def custom_date_iso_fields
		date_fields = {}
    item.date_fields.each_with_object({}) do |cf|
    	field_value = fetch_date_field_values(cf)
			date_fields["#{ strip_item_id(cf.name)}_iso"] = (cf.is_date_only? && field_value) ? Date.parse(field_value).strftime('%Y-%m-%d') : field_value
		end
		date_fields
	end

	# rubocop:disable Metrics/PerceivedComplexity
	# rubocop:disable Metrics/CyclomaticComplexity
	def ci_field_hash(strip_id, cf_field, field_hash, raw_lookup, context = :email)
		custom_field_name = strip_id ? strip_item_id(cf_field.name) : cf_field.name
		# Formula field check first - formula fields need special handling regardless of underlying type
		if cf_field.formula_field? && account.itsm_sr_new_fields?
			field_hash[custom_field_name] = get_formula_value(requested_item_additional_value_ext, cf_field)
			return
		end

		case cf_field.field_type
	    when 'custom_static_rich_text'.freeze
	    	field_hash[custom_field_name] = CGI.unescapeHTML(cf_field.label)
		when 'custom_date'.freeze
			field_hash[custom_field_name] = fetch_date_field_values(cf_field)
		when 'nested_field'.freeze
			field_hash[custom_field_name] = requested_item_value.safe_send(cf_field.column_name)
			cf_field.nested_fields.each do |nested|
				nested_item_value = requested_item_value.safe_send(nested.column_name)
				custom_field_name = strip_id ? strip_item_id(nested.name) : nested.name
				field_hash[custom_field_name] = nested_item_value if nested_item_value
			end
    when 'custom_lookup_bigint'.freeze
			column_value = lookup_field_value&.read_attribute(cf_field.column_name)
			if raw_lookup
				field_hash[custom_field_name] = column_value
			else
				field_hash["#{custom_field_name}_id"] = column_value
				field_hash["#{custom_field_name}_email"] = Account.current.all_users.find_by(id: column_value)&.email if lookup_data_source_check(cf_field.data_source) && column_value
				lf_value = fetch_lookup_field_value(cf_field, column_value)
				field_hash[custom_field_name] = lf_value if lf_value
			end
		when 'custom_multi_select_dropdown'.freeze
			field_hash[custom_field_name] = msf_data(cf_field, :value_as_str)
			ids = msf_data(cf_field, :id)
			field_hash["#{custom_field_name}_id"] = ids.join(', ') if ids.present?
			field_hash["#{custom_field_name}_email"] = Account.current.all_users.where(id: ids).pluck(:email).join(', ') if lookup_data_source_check(cf_field.data_source) && ids.present?
		when 'custom_multi_lookup'.freeze
			ids = msf_data(cf_field, :id)
			if raw_lookup
				field_hash[custom_field_name] = ids.join(', ') if ids.present?
			else
				field_hash[custom_field_name] = msf_data(cf_field, :value_as_str)
				field_hash["#{custom_field_name}_id"] = ids.join(', ') if ids.present?
				field_hash["#{custom_field_name}_email"] = Account.current.all_users.where(id: ids).pluck(:email).join(', ') if lookup_data_source_check(cf_field.data_source) && ids.present?
			end
		when 'custom_rich_text'.freeze
			rte_value = requested_item_additional_value_ext&.send(cf_field.column_name)
			field_hash[custom_field_name] = (context == :document) ? sanitize_rich_text_content(rte_value, cf_field.name) : rte_value
		when 'custom_attachment'.freeze
			field_hash[custom_field_name] = (context == :document) ? attachment_file_names(cf_field) : attachment_data_as_links(cf_field)
		else
			field_hash[custom_field_name] = requested_item_value.safe_send(cf_field.column_name)
		end
	end

    def get_item_field_value(item_field, options = {})
      if item_field.formula_field?
        requested_item_additional_value_ext&.get_formula_field_value_for_approvals(item_field)
      elsif item_field.lookup_field? # Get the id from lookup_field_values table and query the DB to get the actual name mapping to the id.
        lookup_field_value = self.lookup_field_value
        return unless lookup_field_value
        column_value_as_id = lookup_field_value&.send(item_field.column_name)
        return unless column_value_as_id
        fetch_lookup_field_value(item_field, column_value_as_id)
      elsif item_field.multi_select_field?
				msf_data(item_field, :value_as_str)
      elsif item_field.rich_text_field?
        rte_value = requested_item_additional_value_ext&.send(item_field.column_name)
        # Sanitize RTE HTML to plain text for document generation to avoid nested table corruption
        (options[:rendering_context] == 'document') ? sanitize_rich_text_content(rte_value, item_field.name) : rte_value
      elsif item_field.attachment_field?
        attachment_data_as_links(item_field)
      else
        requested_item_value.send(item_field.column_name) if item_field.column_name.present?
      end
	end

	# rubocop:enable Metrics/CyclomaticComplexity
	# rubocop:enable Metrics/PerceivedComplexity

	def fetch_date_field_values(cf_field)
		cf_field.is_date_only? ? requested_item_value.get_date_value(cf_field.column_name, cf_field.is_date_only?).try(:strftime, Account.current.date_type(:short_day_with_week)) : requested_item_value.read_attribute(cf_field.column_name)
	end

	def multi_select_fields_for_es
		msf_ids = []
		msf_values = []
		item.multi_select_fields.each do |field|
			msf_ids << msf_data(field, :id)
			msf_values << msf_data(field, :value)
		end
		{ ids: msf_ids.flatten, values: msf_values.flatten }
	end

	def collect_properties_v2(options = {})
		params = super(options)
   # FS-191985: The existing bug needs to be fixed first. Only then, @service_request will not be nil
	  @service_request ||= service_request.nil? ? (account.tickets.find_by(id: service_request_id) || archived_service_request) : service_request
		params[:central_properties].merge!(service_request_display_id: @service_request.display_id)
		if destroyed?
			params.merge!(associations: blueprint.render_as_hash(self, view: is_a?(Catalog::Archived::RequestedItem) ? :archived_central_associations : :central_associations))
		end
		params
	end

	def item_fields
		@item_fields ||= item.non_content_visible_fields
	end

	def item_fields_with_archived
		@item_fields_with_archived ||= item.non_content_fields
	end

	def approver_visible_item_fields
		 item.non_content_portal_visible_approver_fields
	end

	def portal_item_visible_fields
		@item_fields ||= item.fs_portal_visible_fields.select { |field| field.field_type != Catalog::ItemConstants::CUSTOM_STATIC_RICH_TEXT } # to remove the content fields for edit
	end

	def portal_item_editable_fields
		@item_fields ||= item.fs_portal_editable_fields
	end

  # Mandatory methods for Gem - Begin
# def set_flexifield_form_id
# #flexifield.form_id = custom_form.id 
# end

# def custom_form
# @custom_form ||= item
# end

# def custom_field_aliases
# @custom_field_aliases ||= begin
#   custom_form.active_fields.select { |field| field.custom == true }.map(&:name)
# end
# end

	def service_request
		@_service_request ||= account.tickets.request_type_tickets.find_by(id: service_request_id)
	end

	def archived_service_request
		@_archived_service_request ||= account.archived_tickets.request_type_tickets.find_by(ticket_id: service_request_id) || super
	end

  def document_fulfilled?
    if Account.current&.esm_doc_list_view_m1?
      requested_documents.where(status: :completed).any? ||
        (service_request || archived_service_request)&.notes&.active_requested_document&.any? { |req_doc| req_doc.requested_document&.requested_item_id == id }
    else
      (service_request || archived_service_request).notes.active_requested_document.any? { |req_doc| req_doc.requested_document.requested_item_id == id }
    end
  end

	def migrate(attributes, callback = true)
		ActiveRecord::Base.transaction do
			nullify_requested_item_values
			update_item_id(attributes[:item_id])
			process_requested_item_values(attributes[:requested_item_value_attributes], callback)
			callback ? save!(touch: false) : update_columns(item_id: item_id) if item_id_changed?
		end
	end

	def final_transaction_callback
		sync_with_central
		update_es_index(true)
	end

	def push_archived_central_payload
		params = collect_properties_v2
		# handle requested_item_archived payload
		central_params = params.merge(
			central_properties: (params[:central_properties].merge(archived: false)),
			payload_type: 'requested_item_archived',
			central_operation: 'destroy'
		)
		push_to_central_v2(central_params)
	end

	def delete_forever
		# requester_item_destroy payload sent when archived_requested_item is deleted_permanently
		params = collect_properties_v2
		central_params = params.merge(
			payload_type: 'requested_item_destroy',
			parent_class_name: 'Catalog::RequestedItem'
		)
		push_to_central_v2(central_params)
	end

	def unescape_html(value, private_api)
		# HTML decoding is managed within Ember, so there is no need to use CGI.unescapeHTML on private api
		private_api ? value : CustomFieldTransformer.unescape_html_string_for(value)
	end

	def auto_generate_document
		worker_class = esign_document? ? DocumentGenerator::Ticket::ESignatureAutoGenerationWorker : DocumentGenerator::Ticket::AutoGenerationWorker
		SidekiqWorker.enqueue(worker_class, {requested_item_id: id})
		BaseRedis.set_key_and_expiry(Redis::RedisKeys.multi_key(:e_signature_status, account.id, id), { status: DocumentGenerator::Constants::PENDING }.to_json)
	end

  def checklist_completed?
    return true unless Account.current.esm_agent_checklist?
    return false if rule_evaluation_pending?
    return true if !checklist_matched? || checklist_id.blank?

    TaskManagement::Service.all_mandatory_checked?(checklist_id:)
  end

	# RequestedItemFormulaSyncWorker saves only RequestedItemAdditionalValueExt, so after_commit :trigger_observer
	# does not run. Call with construct_formula_model_changes(ext) after ext.save! so @model_changes matches a field update.
	def enqueue_workflow_after_formula_sync(formula_changes)
		@model_changes ||= {}
		@model_changes[:requested_item_field] = 'update'.freeze
		merge_formula_model_changes(formula_changes)
		enqueue_workflow_job
	end

  private

	def custom_fields_change_for_column(custom_fields, column_name)
		custom_fields[column_name.to_sym]
	end

	# Attachment change payload is [[], { value: [...], added: [...] }]
	def attachment_payload_value(raw_change)
		return unless raw_change.is_a?(Array) && raw_change[1].is_a?(Hash)
		raw_change[1][:value]
	end

	def nullify_requested_item_values
		self.requested_item_value_attributes = custom_fields_hash(strip_id: false, raw_lookup: true).transform_values { nil }
	end

	def update_item_id(item_id)
		self.item_id = item_id
		@item_fields = nil
	end

	def process_requested_item_values(requested_item_value_attr, callback)
		self.requested_item_value_attributes = requested_item_value_attr
		items_to_save = collect_changed_items
		callback ? items_to_save.each { |item| item.save!(touch: false) } : items_to_save.each { |item| item.update_columns(item.changed.index_with { |attr| item.send(attr) }) if item.changed? }
	end

	def collect_changed_items
		[
				requested_item_value,
				requested_item_value&.requested_item_additional_value,
				lookup_field_value,
				multi_select_value
		].compact.select(&:changed?)
	end

  def nullify_deleted_fields_in_analytics(field)
    central_properties = collect_properties_v2
    central_properties[:event_uuid] = UUIDTools::UUID.timestamp_create.hexdigest
    payload = { params: central_properties, version: 2 }
    central_obj = FreshpipeServices::PushToCentral.new(:central_v2)
    central_obj.build_payload(payload[:params])
    central_obj.payload[:skip_payload_building] = true
    Array(central_obj.payload[:payload][:model_properties][:custom_fields]).concat(deleted_field_arr(field, []))
    LoadBalancedSidekiqWorker.enqueue(FreshPipe, { params: central_obj.payload })
  end

  def send_freddy_feedback
    return unless @freddy_trace_id
    ServiceBot::Freddy::Feedback.new(trace_id: @freddy_trace_id, property: "service_request_created:#{item.display_id}", params: feedback_params).call
  end

  def feedback_params
    { item_id: item_id, ticket_id: service_request_id, event_source: @event_source, feedback_type: @feedback_type, conversation_id: @conversation_id }
  end

  def es_index_fields_changed?
		previous_changes.present? || (requested_item_value && requested_item_value.previous_changes.slice(*Catalog::ItemConstants::ES_FIELDS_TO_FETCH).present?) ||
			(account.catalog_extra_fields? && requested_item_value&.requested_item_additional_value && requested_item_value.requested_item_additional_value.previous_changes.slice(*Catalog::ItemConstants::CHARACTER_ADDN_FIELDS).present?) || requested_item_additional_value_ext_changed? ||
 			@model_changes.slice(*item.multi_select_fields.map(&:column_name)).present? || field_attachments_changed?
	end

	def requested_item_additional_value_ext_changed?
		return unless account.itsm_sr_new_fields? && requested_item_additional_value_ext
		requested_item_additional_value_ext.previous_changes.slice(*Catalog::ItemConstants::ES_FIELDS_TO_FETCH).present?
	end

	def field_attachments_changed?
		account.itsm_sr_new_fields? && super
	end

  def lookup_value_changed?
  	lookup_value_changes = lookup_field_value&.value_model_changes
  	return if lookup_value_changes.blank?
  	@model_changes.merge!({lookup_value_changed: "update".freeze})
  	update_model_changes_custom_fields(lookup_value_changes)
  end

	# rubocop:disable all
	def trigger_observer
		model_changes.blank? && return

		(model_changes.keys - [:stage]).present? && (@model_changes[:requested_item_field] = 'update'.freeze)

		flag_enabled = Account.current.er_wf_stg_chg_event? || Account.current.er_wf_qw_msp?
		if flag_enabled && model_changes.key?(:stage)
			if model_changes.key?(:item_type)
				o = self.class.stage_name_by(model_changes[:item_type][0], model_changes[:stage][0])
				n = self.class.stage_name_by(model_changes[:item_type][1], model_changes[:stage][1])
			else
				o = self.class.stage_name_by(item_type, model_changes[:stage][0])
				n = self.class.stage_name_by(item_type, model_changes[:stage][1])
			end
			@model_changes[:requested_item_stage] = [o.to_s, n.to_s]
		end

		(@model_changes.key?(:requested_item_field) || @model_changes.key?(:requested_item_stage)) && user_present? && enqueue_workflow_job
	end
	# rubocop:enable all

	def trigger_create_observer
		return unless Current.add_item_key
		@model_changes.merge!({requested_item_added: @model_changes[:item_id][1]})
		@model_changes.merge!({any_requested_item_added: @model_changes[:item_id][1]})
		enqueue_workflow_job if user_present?
	end

	# push_custom_field_hash -> push the custom_field hash in a custom_fields_array
	# custom_field hash constructed for all the custom_field expect content
	# custom_field hash sample response: {:name=>"hr_department_1", :column=>"msf_ri_01", :label=>"Hr department", :type=>"multi_lookup", :value=>[{:id=>61, :name=>"aliquid sequi"}, {:id=>278, :name=>"Cierra Homenick"}]}

	def push_custom_field_hash(custom_field, custom_fields_array)
		return if custom_field.content_field?
		options = { attachment_value_as_links: true }
		custom_fields_array.push(construct_field_hash(custom_field, nil, options))
		return unless custom_field.field_type.eql? 'nested_field'.freeze
		custom_field.nested_fields.map { |item| custom_fields_array.push(construct_field_hash(item, 'nested_field'.freeze, options)) }
	end

	def construct_field_hash(field, field_type = nil, options = {})
		field_hash = {
			name: field.name,
			column: field.column_name,
			label: field.label,
			type: field_type || field.field_type.sub('custom_', ''),
			level: field.level
		}
		field_hash[:value] = field_hash_value(field, options)
		field_hash
	end

	# rubocop:disable Cop/CopDisableFinder
	# rubocop:disable Metrics/PerceivedComplexity
	# rubocop:disable Metrics/CyclomaticComplexity
	def field_hash_value(custom_field, options = {})
		case
		when custom_field.formula_field?
			get_formula_value(requested_item_additional_value_ext, custom_field)
		when custom_field.multi_select_dropdown? || custom_field.multi_lookup_field?
			msf_data(custom_field)
		when custom_field.is_date_only?
			requested_item_value&.field_value(custom_field.column_name, true)&.to_date
		when custom_field.lookup_field?
			get_lookup_field_value(custom_field, true)
		when custom_field.rich_text_field?
			sanitized_rich_text_value(custom_field)
		when custom_field.attachment_field?
			options[:attachment_value_as_links] ? attachment_data_as_links(custom_field) : attachment_data(custom_field)
		else
			requested_item_value&.safe_send(custom_field.column_name)
		end
	end
	# rubocop:enable Metrics/PerceivedComplexity
	# rubocop:enable Metrics/CyclomaticComplexity
	# rubocop:enable Cop/CopDisableFinder

	def sanitized_rich_text_value(custom_field)
		rich_text_value = requested_item_additional_value_ext&.send(custom_field.column_name)
		sanitize_rich_text_content(rich_text_value, custom_field.column_name)
	end

	# Common method to sanitize a single rich text field value
	def sanitize_rich_text_content(value, field_name)
		return if value.blank?
		::Helpdesk::HtmlSanitizer.plain(value).gsub('&nbsp;', ' ').squish
	rescue => e
		Rails.logger.error("[RequestedItem#sanitize_rich_text_content] Error sanitizing rich text for field: #{field_name}, requested_item_id: #{id}, error: #{e.message}, account_id: #{Account.current.id}")
		nil
	end

	def collect_model_changes
		begin
			# Merge model_changes for Catalog::RequestedItemValue
			if requested_item_value.model_changes.present?
				@model_changes.merge!(requested_item_value.model_changes)
				update_model_changes_custom_fields(requested_item_value.model_changes)
			end
			if account.catalog_extra_fields? && requested_item_value.requested_item_additional_value&.model_changes.present?
				@model_changes.merge!(requested_item_value.requested_item_additional_value.model_changes)
				update_model_changes_custom_fields(requested_item_value.requested_item_additional_value.model_changes)
			end
			if account.itsm_sr_new_fields? && requested_item_additional_value_ext&.model_changes.present?
				# Exclude formulas JSON column - it's expanded to individual fields by construct_formula_model_changes
				ext_changes = requested_item_additional_value_ext.model_changes.except(:formulas)
				@model_changes.merge!(ext_changes)
				update_model_changes_custom_fields(ext_changes)
				formula_changes = construct_formula_model_changes(requested_item_additional_value_ext)
				merge_formula_model_changes(formula_changes) if formula_changes.present?
			end
			if multi_select_value.present?
				multi_select_changes = multi_select_value.model_changes
				if multi_select_changes[:model_changes].present?
					@model_changes.merge!(multi_select_changes[:model_changes])
					multi_select_model_changes = multi_select_changes[:model_changes].select { |k, _v| k.to_s.include?('msf_ri_') }
					update_model_changes_custom_fields(multi_select_model_changes)
				end
			end
			if field_attachments_changed?
				# When we have :added, use hashes stored in associate_attachments so we do not query again
				field_attachments_change = field_attachments_central_changes.each_with_object({}) do |(column_name, change_info), result_hash|
					value_hashes = change_info.is_a?(Hash) ? (change_info[:added_attachment_hashes] || []) : []
					added_names = value_hashes.filter_map { |h| h[:name] }
					payload_value = { value: value_hashes }
					payload_value[:added] = added_names if added_names.present?
					result_hash[column_name] = [[], payload_value]
				end
				update_model_changes_custom_fields(field_attachments_change)
				field_attachments_central_changes.clear
			end
			@model_changes[:custom_fields] = @model_changes[:custom_fields].reject { |_, v| v[1].blank? } if @model_changes.key?(:custom_fields)
			super()
			if destroyed?
				@central_changes = {}
			else
				if @central_changes.has_key?(:stage)
					@central_changes[:stage_name] = self.stage_name
				end
			end
			@central_changes[:name] = [nil,self.item.name]
			if  !@central_changes.has_key?(:stage) && transaction_include_any_action?([:update])
				# V1 tracks changes only for :stage. But for V2 we need to other keys as well.
				# So removing only :name(that was set before this if condition) for V1 backward compatibility
				@central_changes.delete(:name)
			end
		rescue => e
			NewRelic::Agent.notice_error(e)
			@central_changes = nil
		end
	end

	 def update_model_changes_custom_fields(model_changes)
  	@model_changes[:custom_fields] ||= {}
    @model_changes[:custom_fields].merge!(model_changes)
  end

	def item_property?(method_name)
	  	ITEM_ATTRIBUTES.include? method_name.to_sym
	end

  def set_stage_and_qty
		self.stage = REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested] unless stage_valid?
		self.quantity = 1 if quantity.to_i < 1
		self.remarks = nil unless self.cancelled?
	end

	def stage_valid?
		self.stage.in? (loaned? ? LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN.values : REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN.values)
	end

	def custom_field_names
  		@field_names ||= item_fields.each_with_object([]) { |field, names|
  			get_field_names(field,names)
  			field.sec_fields.each { |fld| get_field_names(fld, names) } if field.has_section?
  		}
  	end

	def custom_field_names_with_archived
		@field_names_with_archived ||= item_fields_with_archived.each_with_object([]) do |field, names|
			get_field_names(field, names)
			field.sec_fields.each { |fld| get_field_names(fld, names) } if field.has_section?
		end
	end

  	def get_field_names field, names
  		names << field.name
  		names.concat(field.nested_fields.map(&:name)) if field.dependent?
  	end

	def generate_activity_hash
	   {
		  :stage => {:owner => User.current, :description => 'catalog.activities.requested_item.stage.long',
		    :short_desc => 'catalog.activities.requested_item.stage.short',
		    activity_data: {'stage': (loaned? ? self.class.loaner_requested_item_stage_names_by_key[stage] : self.class.requested_item_stage_names_by_key[stage]), 'item_name': item.name, item_id: item_id },
		    :log_for => self.service_request},
		  :initial => {:owner => User.current, :description => 'catalog.activities.requested_item.initial.long',
		  	:short_desc => 'catalog.activities.requested_item.initial.short',
		  	activity_data: {'item_name': item.name, item_id: item_id },
		    :log_for => self.service_request},
		  :destroyed => {:owner => User.current, :description => 'catalog.activities.requested_item.deleted.long',
		  	:short_desc => 'catalog.activities.requested_item.deleted.short',
		  	activity_data: {'item_name': item.name, item_id: item_id},
		  	:log_for => self.service_request}
		}
 	end

    def send_checklist_status_rts_event
      return unless Account.current.esm_agent_checklist?

      trace_id = "#{DocumentGenerator::Constants::DOCUMENT_RTS_EVENT_CONTEXT_TYPE}_checklist_#{id}_#{SecureRandom.hex(4)}"
      channel_name = "#{DocumentGenerator::Constants::RTS_DOCUMENT_CHANNEL_NAME}#{service_request.display_id}"
      payload = {
        event_type: 'checklist_status',
        data: {
          checklist_status: checklist_status,
          checklist_id: checklist_id,
          requested_item_id: id
        }
      }

      Rts::Sender.new(
        context: { 'channel_name': channel_name, 'ti': trace_id, 'context_type': DocumentGenerator::Constants::DOCUMENT_RTS_EVENT_CONTEXT_TYPE },
        message: { payload: payload }
      ).call
    rescue => e
      Rails.logger.error({ message: '--- RTS Checklist Status Event Error ---', requested_item_id: id, error: e.message }.to_json)
    end

    def update_service_request_data_for_reports(action)
      # @TODO - handle cost changes in Catalog::Item
      return unless service_request && service_request.schema_less_ticket
      begin
        service_request.schema_less_ticket.send("update_sr_qty_and_cost")
        service_request.schema_less_ticket.save
				service_request.trigger_central_changes_v2
        service_request.manual_publish_to_rmq("update", RabbitMq::Constants::RMQ_REPORTS_TICKET_KEY, {:manual_publish => true})
      rescue => e
        HelpdeskReports::Logger.log("Ticket Reports - service_request data update err", e)
      end
    end

 	def notify_stage_change
 		if @model_changes.include?(:stage) && (self.reserved? || self.delivered? || self.cancelled?)
 			SidekiqWorker.enqueue(Itil::ParentChild::StageNotification, {service_request_id: self.service_request_id, requested_item_id: self.id})
 		end
 	end

 	def non_text_custom_fields
 		item_fields.any? ? non_text_fields.map(&:column_name) : []
 	end

 	def non_text_fields
		non_text_cf = []
 		item_fields.collect do | field |
			non_text_cf << field if ["custom_text","custom_paragraph"].exclude?(field.field_type)
			non_text_cf = non_text_cf + field.nested_fields if field.field_type.eql?("nested_field") 
		end
		non_text_cf
 	end
    
    def update_model_changes
 	  @model_changes.merge!(requested_item_value.model_changes) unless requested_item_value&.model_changes.blank?
 	end

 	def set_association_model_changes
 		multi_select_value&.set_model_changes
 		lookup_field_value&.set_model_changes
 	end

  def loaner_stage_change
    return unless @model_changes.include?(:stage) && account.ham_enabled?

    if Account.current.itam_powered_from_device42?
      handle_itam_loaner_stage_change
    else
      handle_legacy_loaner_stage_change
    end
  end

  def handle_itam_loaner_stage_change
    return remove_devices if cancelled?

    device_id = cmdb_requests.devices.first&.item_id
    return unless device_id

    body_params = if delivered?
      { state: Itam::Constants::CI_STATES[1], user_id: service_request.requested_for }
    elsif returned?
      { state: Itam::Constants::CI_STATES[4], user_id: nil }
    end

    Itam::Services::Cmdb::DevicesWriter.new.update(device_id, { body: body_params }) if body_params
  end

  def remove_devices
    Itam::Cache::Device.filter_and_pluck(filters: { id: cmdb_requests.devices.pluck(:item_id) })
    cmdb_requests.destroy_all
  end

  def handle_legacy_loaner_stage_change
    return cmdb_requests.destroy_all if cancelled?

    config_item = config_items.first
    return unless config_item

    state, user_id = if delivered?
      [Cmdb::CmdbHelper::IN_USE, service_request.requested_for]
    elsif returned?
      [Cmdb::CmdbHelper::IN_STOCK, nil]
    end

    return unless state

    config_item.update(
      level_field_attributes: { config_item.indexed_fields_hash[:default_asset_state] => state },
      user_id: user_id
    )
  end

 	def set_due_by
 		if @model_changes.include?(:from_date)
 			self.service_request.update({:due_by => self.from_date})
 		end
 	end

  	def check_from_and_to
  		if from_date && to_date
  			if from_date > to_date
  				self.errors.add(:base,I18n.t("catalog.service_request.from_to"))
  			end
  			if self.new_record? && from_date < Time.zone.now 
  				self.errors.add(:base,I18n.t("catalog.service_request.from_current_time"))
  			end
  			f_min = from_date.strftime("%M").to_i
  			t_min = to_date.strftime("%M").to_i
  			self.errors.add(:base,I18n.t("catalog.service_request.from_to_minutes")) unless (f_min ==0 || f_min == 30) && (t_min == 0 || t_min == 30)
  		else
  			self.errors.add(:base,I18n.t("catalog.service_request.from_to_presence"))
  		end
  	end

 	def check_for_reminder
 		if @model_changes.include?(:stage)
 			if self.delivered?
 				 schedule_reminder
 			elsif @model_changes[:stage][0] == LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:delivered]
 				 deschedule_reminder
 			end
 		elsif @model_changes.include?(:to_date) && self.delivered?
 			schedule_reminder
 		end
 	end

 	def associate_asset
 		associate_ci and return if avail_asset.present? && check_availability(avail_asset)# avail_asset will refer to available device when itam_powered_from_device42 flag is enabled
 		cmdb_req = cmdb_requests.first unless new_record?
 		return if (cmdb_req && availability_extended?(cmdb_req)) || ci_type_missing?(cmdb_req)
 		find_and_replace_ci(cmdb_req)
 	end

 	def allocation_conditions?
 		loaned? && (self.new_record? || location_id_changed? || from_date_changed? || to_date_changed?) && account.ham_enabled?
 	end

	# Strip item_id or account_id at suffix for custom field name
	def strip_item_id(field_name)
		rindex = field_name.rindex(/_\d+\z/)
		rindex ? field_name[0...rindex] : field_name
	end
	
	def date_field_condition(field)
		(self.requested_item_value.skip_tz_conv && field.type == Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time]) || 
							(!field.field_options.nil? && field.field_options["date_only"].to_s == "true".freeze)
	end

  def set_item_type
    self.item_type = item.item_type
	end

  def enqueue_formula_sync_retry
    return unless Account.current.itsm_sr_new_fields?
    retry_at = formula_sync_retry_delay_at(formula_sync_retry_after_seconds)
    self.retry_formula_sync_after_commit = false
    self.formula_sync_retry_after_seconds = nil
    SidekiqWorker.enqueue_at(retry_at, Catalog::RequestedItemFormulaSyncWorker, { requested_item_id: id, account_id: account_id, current_user_id: User.current&.id })
  end

	def msf_values
		@msf_values ||= begin
			return {} unless multi_select_value.present?
			msf_data = multi_select_value.multi_dropdown_data
			data = {}
			item.multi_select_dropdown_fields.each do |field|
				next unless msf_data[field.column_name]
				data[field.name] = field.admin_choices.each_with_object([]) { |c, arr| arr << {id: c[:id], name: c[:value]} if c[:id].in?(msf_data[field.column_name]) }
			end
			item.multi_lookup_fields.each do |field|
				next unless msf_data[field.column_name].present?
				values_list = fetch_lookup_field_value(field, msf_data[field.column_name]) || []
				data[field.name] = values_list.map do |value|
					result = { id: value[0], name: CGI.unescapeHTML(value[1]) }
					result[:text] = CGI.unescapeHTML(value[1]) if ITAM_LOOKUP_DATA_SOURCE_ID_TO_CI_CATEGORY[field.data_source].present?
					result
				end
			end
			data
		end
	end

	def lookup_data_source_check(data_source)
		return (data_source == DATA_SOURCES_BY_TOKEN[:all_users] || data_source == DATA_SOURCES_BY_TOKEN[:requesters] || data_source == DATA_SOURCES_BY_TOKEN[:agents])
	end

  def separator
    Search::Utils::FIELD_ID_VALUE_SEPARATOR
  end

  private

  def clear_memoized_variable
	remove_instance_variable('@msf_values') if instance_variable_defined?('@msf_values')
  end

  def reset_checklist_id
    self.checklist_id = nil unless checklist_matched?
  end

  def set_checklist_attributes
    return unless Account.current.esm_agent_checklist?

    self.checklist_status = item.has_checklist ? :rule_evaluation_pending : :no_checklist
  end

  def valid_auto_generation?
    is_valid = document? && item.auto_gen_document
    if is_valid && esign_document? && item.document_template.native_provider? && !Metering::Helper.metering_method(:e_signature, :permitted?)
      key = Redis::RedisKeys.multi_key(:e_signature_status, account.id, id)
      BaseRedis.set_key_and_expiry(key, { status: ::DocumentGenerator::Constants::ESIGN_LIMIT_REACHED }.to_json)
      is_valid = false
    end
    is_valid
	end

  def cleanup_documents_and_attachments
    # TODO: move this logic to a separate worker
    requested_documents.each do |document|
      next if document.nil?
      next unless should_delete_document?(document)
      document.destroy
		end
  end

  def should_delete_document?(document)
    return true unless Account.current&.esm_doc_list_view_m1?
		return true unless document.status_completed?
		document.document_template&.delete_documents_on_ticket_delete != false
	end

	def merge_formula_model_changes(formula_changes)
		@model_changes.merge!(formula_changes)
		update_model_changes_custom_fields(formula_changes)
	end
end
