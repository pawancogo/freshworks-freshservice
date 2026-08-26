# frozen_string_literal: true
module Itil
  module CommonMethods
	extend ActiveSupport::Concern

	included do
		include ::Workflow::Inherits::HasWorkflow
		include ::Search::ElasticSearchIndex
		include Services::Unhtml
		include SaveModelChanges
		include ModelMethods
		include ::Va::Observer::ItilObserverUtil
		include ::Va::Observer::ItilWorkflowUtil
		include ::BusinessRulesObserver
		include ::UtilityConcerns::CentralService
		include ::AnalyticsSync
    include ::InfraConcerns::BigBrother
    include ::Itam::CmdbRequestsAssociation

		attr_accessor :email, :custom_field_attributes, :highlight_subject, :highlight_description, :disable_observer

		belongs_to_account
		belongs_to :requester, class_name: 'User'
		delegate :location_id, :location_name, :department_ids, :requester_group_ids, to: :requester, prefix: true
		belongs_to :group, class_name: 'Group'
		belongs_to :owner, -> { where('users.helpdesk_agent = true') }, class_name: 'User'
		belongs_to :department, class_name: 'Itil::Department', foreign_key: "department_id"
		belongs_to :email_config

		belongs_to :responder, -> { where('users.helpdesk_agent = true') }, 
		  class_name: 'User',foreign_key: "owner_id"

		has_many :cmdb_requests, class_name: "Cmdb::Request", :foreign_key => "requestable_id", 
      as: :requestable, dependent: :destroy
		has_many :config_items, -> { where(deleted: false, disabled: false) },
      class_name: "Cmdb::ConfigItem", through: :cmdb_requests, source: :item

    # Non-archived WS config service items associations
    has_many :config_items_from_non_archived_ws, -> { active.exclude_archived_ws }, class_name: "Cmdb::ConfigItem", through: :cmdb_requests, source: :item

		has_many :itil_tasks, as: :taskable, class_name: 'Itil::ItTask', dependent: :destroy
		has_many :all_itil_tasks, -> { unscope(where: :deleted) }, as: :taskable, class_name: 'Itil::ItTask'
    has_many :notes, class_name: 'Itil::Note', as: :notable, dependent: :destroy 
    has_many :activities, class_name: 'Helpdesk::Activity', as: 'notable', dependent: :destroy

    has_many :time_sheets, -> { order(:executed_at) }, class_name: 'Itil::TimeSheet', 
      as: 'workable', dependent: :destroy, inverse_of: :workable

		has_many :integrated_resources, class_name: 'Integrations::IntegratedResource', as: 'local_integratable', 
      dependent: :destroy

		has_many_attachments
		has_many_cloud_files

		scope :visible, -> { where(deleted: false) }
    scope :latest, -> { where(deleted: false).order("updated_at DESC").limit(25) }

    before_validation :set_default_itil_body, on: :create, unless: :description

		after_validation :set_department_params

		before_save :save_custom_field_changes
		before_save :remove_invalid_owner_id, if: :owner_or_group_or_ws_changed_or_reopened?
		before_save :remove_invalid_group_id, if: :owner_or_group_or_ws_changed?
		before_save :unset_business_agent, prepend: true, if: :check_ba_restrict? # added prepend to run before Itil::SaveModelChanges
		before_create :build_cust_field 
		before_create :assign_email_config_and_group
		before_update :assign_email_config, if: :department_id_changed? 

    after_commit :set_task_as_completed, on: :update, if: :is_closed_or_deleted?
    after_commit :filter_observer_events, on: :update, if: :user_present?
    after_commit :fire_update_event, on: :update, if: :module_status_changed?
    after_commit :update_associated_tasks, on: :update
    after_commit :stop_timesheet_timers, on: :update

	end

	def friendly_reply_email
		email_config ? email_config.friendly_email : workspace.default_friendly_email
	end

	def update_sla_values(esc_field, esc_value, esc_level = nil)
		return if is_a?(Itil::Release) # not to be used on release object.
		columns_to_update = { esc_field => esc_value }
		columns_to_update[:escalation_level] = esc_level if esc_level
		update_columns(columns_to_update)
		# manual trigger for reports
		push_association_to_central(esc_field => [send(esc_field), esc_value])
	end

	def sla_status
		return if is_a?(Itil::Release) || !due_by # applicable only for change and problem.
		comparison_time = (self.class::RESOLVED_STATUSES.include?(status) && closed_at) ? closed_at.to_fs(:db) : Time.zone.now.to_fs(:db)
		(comparison_time < due_by) ? Sla::Public::Constants::WITHIN_SLA : Sla::Public::Constants::SLA_VIOLATED
	end

	def ignore_due_by_activity?
		return false unless @central_changes[:due_by]
		old_due_by, new_due_by = @central_changes[:due_by]
		# ignore seconds changes, capture only minute changes
		(old_due_by && new_due_by && old_due_by.strftime('%Y-%m-%d %H:%M') == new_due_by.strftime('%Y-%m-%d %H:%M')) || sla_service.sla_timer_off?(status)
	end

	def set_default_itil_body
    send("#{mod_type.downcase}_body").assign_attributes(description: "", description_html: "") if send("#{mod_type.downcase}_body")
	end

	def _bb_user_id
		requester_id
	end
	
	def to_param
		display_id ? display_id.to_s : nil
	end

	def subject_or_description
		[subject, description]
	end

	def associated_assets
		config_items.exclude_archived_ws.order(:display_id).pluck(:display_id)
	end

	def associated_asset_ids
		config_items.exclude_archived_ws.ids
	end

	def associated_cis_and_services_ids
    cmdb_requests.select(:item_id, :item_type).group_by(&:item_type_name).transform_values { |v| v.map(&:item_id) }
  end

  def associated_itam_ci_count_by_type(item_type)
    return 0 unless Account.current.itam_powered_from_device42?
    if item_type == Itam::Cmdb::Request::ITEM_TYPE_BY_ID[2] # business_services
      cmdb_requests.services.count
    else
      cmdb_requests.send(item_type).count
    end
  end

	def cmdb_requests_attributes=(req_attr)
		item_ids = req_attr[:assets] ? req_attr[:assets].map(&:id) :
								 (req_attr["item_ids"].is_a?(Array) ? req_attr["item_ids"] : req_attr["item_ids"].split(",").uniq.reject(&:blank?)).map(&:to_i)
		unless new_record?
			associated_item_ids = cmdb_requests.map(&:item_id)
			if req_attr[:delete_existing_assets]
				destroy_cmdb_requests(item_ids)
				assets_removed = associated_item_ids - item_ids
			end
		end
		item_ids -= (associated_item_ids || [])
		build_cmdb_requests(item_ids)
		create_asset_model_changes(req_attr[:assets], item_ids) if item_ids.present? && (is_a?(Itil::Change) || is_a?(Itil::Problem))
		@assets_added_and_removed = { assets_added: item_ids, assets_removed: assets_removed } if is_a?(Itil::Change)
	end

	def device42_cmdb_requests_attributes=(req_attr)
		request_builder = Itam::Cmdb::RequestsBuilder.new(req_attr, cmdb_requests)
		new_requests = request_builder.collect_new_requests # Build new requests
		@assets_added_and_removed = { assets_added: new_requests }
		filtered_requests = request_builder.remove_duplicates(new_requests) # Remove duplicates new - db
		filtered_requests.each { |attrs| cmdb_requests.build(attrs) }
	end

	def handle_breached_impacts(filtered_requests)
		potential_impacts_count = cmdb_requests.impacted_itam_services.size + filtered_requests.size
		limit = Itam::Constants::MAX_IMPACTED_SERVICES_PER_CHANGE
		if potential_impacts_count > limit
			allowed_impacts_count = (limit - cmdb_requests.impacted_itam_services.size).clamp(0, Float::INFINITY) # Clamp remaining slots to non-negative integer
			filtered_requests.first(allowed_impacts_count)
		else
			filtered_requests
		end
	end

	def build_cmdb_requests(item_ids, type = nil)
		item_ids.each { |req_id| send("cmdb#{type}_requests").build(item_id: req_id) }
	end

	def destroy_cmdb_requests(item_ids, type = nil)
		send("cmdb#{type}_requests").each { |request| item_ids.exclude?(request.item_id) && request.destroy }
	end

	def create_asset_model_changes(asset_added, item_ids)
		if asset_added.present?
			asset_added = asset_added.select { |asset| item_ids.include?(asset.id) } # selecting only the asset requests that built now
		else
			asset_added = account.config_items.where(id: item_ids).select([:display_id, :name])
		end
		# need to use @assets_associated instance variable instead of @model_changes as it will be overridden by Itil::SaveModelChanges
		added_array = asset_added.map { |asset| { display_id: asset.display_id, name: asset.name } }
		@assets_associated = { "assets" => { added: added_array } }
	end

	def agent_assigned?
		model_changes.key?(:owner_id) && self.owner
	end

	def url_protocol
		account.url_protocol
	end

	def requester_info
		requester.get_info if requester
	end

	def requester_has_email?
		requester and requester.email.present?
	end

	def requester_name
		requester.name if requester
	end

	def owner_name
		owner.try(:name)
	end

	def group_name
		group.try(:name)
	end

	def mod_type
		@mod_type ||= self.class.name.demodulize.chomp('Cause') # For Itil::ChangeCause
	end

	def status_name(custom_translate_flag =  false, unescape_html = false)
		Itil::Status.translate_status_name(mod_type.downcase, itil_module_status, Itil.const_get("#{mod_type}Constants")::DEFAULT_STATUSES, custom_translate_flag, unescape_html)
	end

	def unescaped_status_hash
		{ id: status, name: status_name(true, true) }
	end

	def priority_name
			Itil.const_get("#{mod_type}Constants").translate_priority_name(priority)
	end

	def impact_hash
		{
			id: impact,
			name: impact_name
		}
	end

	def timer_active_agents
		time_sheets.timer_active.map(&:user_id)
	end

	def time_tracked_hours
		hhmm(time_tracked)
	end

	def hhmm(seconds)
		seconds = 0 if seconds.nil?
		hh = (seconds / 3600).to_i
		mm = ((seconds % 3600) / 60).to_i
		ss = (seconds % 60).to_i
		"#{hh.to_s.rjust(2, '0')}:#{mm.to_s.rjust(2, '0')}:#{ss.to_s.rjust(2, '0')}"
	end
	
	def respond_to?(attribute, include_private_methods = false)
		return false if respond_to_overrides(attribute)
		super(attribute, include_private_methods) || (custom_field_names_hash && custom_field_names_hash.include?(attribute.to_s.chomp("=").chomp("?")))
	end

	def conversation_count(page = nil, no_of_records = 5)
		notes.visible.size
	end

	def destroy_associated_ci(asset_ids = nil)
		if asset_ids.nil?
			self.cmdb_requests.destroy_all
		else
			items = self.config_items.where(:display_id => asset_ids).select(["#{Cmdb::ConfigItem.table_name}.id", :display_id])
			values = items.any? ? items.map(&:display_id) : []
			unavailable = asset_ids - values
			if unavailable.empty?
				self.cmdb_requests.where({:item_id => items.map(&:id)}).destroy_all
				true
			else
				"Invalid asset ids: '#{unavailable.join(',')}'"
			end
		end
  end

	def to_search_count_es_json
	    parameters = {
	              root: false,
	              tailored_json: true,
	              only: self.class::COUNT_INDEXED_FIELDS
	            }
	    parameters[:methods] = self.class::COUNT_INDEXED_METHODS if defined?(self.class::COUNT_INDEXED_METHODS)
	    parameters[:only] << :category << :sub_category << :item_category if account.features_included?(:default_category)
	    payload = as_json(parameters).merge(field_attributes(count_cluster_columns, global_count_cluster_columns))
	    payload.merge!({custom_multi_select_dropdown_with_tags: multi_select_hash[:lookup_values], custom_multi_select_dropdowns: multi_select_hash[:values]}) if is_a?(Itil::Change)
	    payload.to_json
  	end

    def count_fields_updated?
 	  (@model_changes.try(:keys) & count_es_columns).try(:any?)
 	end

	def status_hash
		{id: status, name: status_name}
	end

	def priority_hash
		{id: priority, name: priority_name}
	end

	def requester_summary
		requester_id ? { id: requester_id, name: requester.try(:name), email: requester.try(:email) } : nil
	end

	def responder_summary
		owner_id ? { id: owner_id, name: responder.try(:name), email: responder.try(:email) } : nil
	end

	def custom_field_hash_v2(fields = nil)
		workspace.send("#{mod_type.downcase}_fields_from_cache").each_with_object([]) do |cf, arr|
			next if cf.field_type.starts_with?('default_'.freeze)
			arr.push(custom_field_hash(cf))
			if cf.field_type == 'nested_field'
				cf.nested_fields.each do |nf|
					arr.push(custom_field_hash(nf))
				end
			end
		end
	end

	def custom_field_hash_api_v2(type_cast_num_to_str: false, ember_source: false, unescape_ms_field_choice: true)
		# As it is uncertain that memoized value has ms_value and lookup_value in ember format.
		@multi_select_values = nil
		fields = workspace.send("#{mod_type.downcase}_fields_from_cache")
		cf_hash = {}
		cf_values = ember_source ? custom_field_values_for_api(ms_value: :ember_field, lookup_value: :ember_field, unescape_ms_field_choice: unescape_ms_field_choice) : custom_field_values_for_api
		fields.each_with_object([]) do |cf, arr|
			next if cf.is_default_field?
			if cf_values[cf.name] && type_cast_num_to_str && cf.field_type == 'custom_number'
				# Ember cannot display more than 16 digits integer in the UI due to browser limitation so type casting integer to string.
				cf_hash[cf.field_display_name] = cf_values[cf.name].to_s
			else
				cf_hash[cf.field_display_name] = cf_values[cf.name]
			end
			process_nested_fields(cf, cf_hash) if cf.nested_field?
		end 
		cf_hash
	end

	def custom_field_hash_api(type_cast_num_to_str: false, unescape_html: false, apply_translation: false, selected_columns: [])
		workspace.send("all_#{mod_type.downcase}_fields_from_cache").each_with_object({}) do |field, values_hash|
			next if ignorable_field_in_custom_field_hash?(field, selected_columns)
			value = get_customfield_value(field)
			value = handle_unescape_translation(value, unescape_html, apply_translation) if Itil::ApiItilConstants::DROP_FIELDS.include?(field.field_type) && value
			value = value.to_s if field.field_type.eql?('custom_number') && type_cast_num_to_str && value
			values_hash[field.field_display_name] = value
		end
	end

	def process_nested_fields(nest_field, cf_hash)
		nest_field.nested_fields.each do |nf|
			cf_hash[nf.field_display_name] = custom_field_values[nf.name]
		end
	end

	def system_changes= args
		@actor ||= Enrichment::Actor.new({
			type: args[:automation][:type],
			id: 0,
			name: Enrichment::Constant::AUTOMATION_NAME_BY_TYPES[args[:automation][:type]]
		})
		@central_changes ||= {}
		@central_changes[:system_changes] ||= []
		@central_changes[:system_changes].push(args[:rule])
	end

	def field_selected? options,field
		options[:select_fields].include? field
  	end

  	def profile_url #requester_profile_url
  		Rails.application.routes.url_helpers.hover_card_itil_requester_path(self.requester)
		end

	def nullify_and_sync_analytics_fields(deleted_fields)
		self.event_uuid ||= generate_event_id
		central_properties = collect_properties_v2
		central_properties[:event_uuid] = event_uuid
		payload = { params: central_properties, version: 2 }
		central_obj = FreshpipeServices::PushToCentral.new(:central_v2)
		central_obj.build_payload(payload[:params])
		central_obj.payload[:skip_payload_building] = true
		custom_fields = central_obj.payload[:payload][:model_properties][:custom_fields]
		deleted_fields.each do |field_hash|
			custom_fields << field_hash
		end
		LoadBalancedSidekiqWorker.enqueue(FreshPipe, { params: central_obj.payload })
		update_es_index(true)
	end

	def update_associated_tasks
      columns_modified = @model_changes.try(:keys) & [:group_id, :owner_id, :status, :workspace_id]
      return if columns_modified.blank?
      Task::Service::UpdateAssociatedTaskService.update_parent_entity_columns(self, columns_modified)
    end

	def encode_display_id
		if account.itsm_watcher_email_fix?
			delimiter = account.ticket_id_delimiter.presence || '#'
			"[#{delimiter}#{human_display_id}]"
		else
			"[#{human_display_id}]"
		end
	end

	def asset_details
		@asset_details ||= cmdb_config_items_hash(config_items)
	end

	private

	def ignorable_field_in_custom_field_hash?(field, selected_columns)
		field.is_default_field? || field.field_type.start_with?("custom_content") || (selected_columns.any? && !selected_columns.include?(field.name))
	end

	def status_changed_now?
		model_changes.key?(:status) && active? && Object.const_get("Itil::#{mod_type.capitalize}Constants::RESOLVED_STATUSES").include?(model_changes[:status][0])
	end

	def owner_or_group_or_ws_changed_or_reopened?
	  owner_or_group_changed? || status_changed_now? || workspace_id_changed?
	end

	def owner_or_group_or_ws_changed?
	  owner_or_group_changed? || workspace_id_changed?
	end

	def check_ba_restrict?
		(workspace_id_changed? || owner_or_group_changed?)
	end

	def owner_or_group_changed?
		group_id_changed? || (owner_id_changed? && owner_id.present?)
	end

	def remove_invalid_owner_id
		return unless group_id && owner_id
		self.owner_id = nil unless workspace.agent_groups.where(user_id: owner_id, group_id: group_id, observer: false).exists?
	end

	def remove_invalid_group_id
		return unless group_id
		self.group_id = nil if workspace.groups_from_cache.detect { |grp| grp.id == group_id }.blank?
	end

	def unset_business_agent
		return if workspace.business_workspace?
		self.owner_id = nil if owner&.business_agent?
	end

	def unescape_translation(value, unescape_html, apply_translation)
		if apply_translation
			unescape_html ? CustomTranslate.unescaped_label(value) : CustomTranslate.label(value)
		else
			unescape_html ? CGI.unescape_html(value) : value
		end
	end

	def handle_unescape_translation(value, unescape_html, apply_translation)
		return unescape_translation(value, unescape_html, apply_translation) unless value.is_a?(Array)
		value.map do |v|
			unescape_translation(v, unescape_html, apply_translation)
		end
	end

	def get_customfield_value(field)
		# this conditon supports both custom_multi_lookup & custom_multi_select_dropdown
		if field.field_type.start_with?("custom_multi_select_dropdown")
			ms_lf_values[field.name].split(', ')
		elsif field.field_type.start_with?("custom_multi_lookup")
			ms_lf_values[field.name].split(', ')
		elsif field.field_type.start_with?("custom_lookup")
			ms_lf_values[field.name]
		elsif field&.global_field?
			additional_data&.safe_send(field.column_name)
		elsif field&.column_name.present?
			custom_field&.safe_send(field.column_name)
		else
			raise ArgumentError, "Alias #{field} Not Found"
		end
	end

  def ms_lf_values
  	@ms_lf_values ||= (is_a?(Itil::Change) ? multi_select_data(:value_as_str).merge!(lookup_field_data(:value_as_str)) : {})
  end

	def custom_fields
		fields = workspace.safe_send("#{mod_type.downcase}_fields_from_cache")
		cust_fields = fields.select{|x| !x.is_default_field?}.map{|field| field.name.to_sym}
		cust_fields.concat(fields.select{|x| !x.is_default_field?}.map(&:nested_fields).flatten.map{|field| field.name.to_sym})              
  	end

	def build_cust_field
		build_custom_field unless custom_field
		build_additional_data unless additional_data
	end

	def stop_timesheet_timers
		return unless @model_changes.key?(:status) && closed?
		time_sheets.timer_active.each do |timer|
			timer.stop_timer
		end
	end

	def save_custom_field_changes
	  @model_changes.merge!(custom_field.changes.symbolize_keys) if custom_field
	  if additional_data&.changes.present?
		additional_data_changes = additional_data.changes.except('account_id')
		@model_changes[:additional_data_changes] = additional_data_changes
		@model_changes.merge!(additional_data_changes.symbolize_keys)
	  end
	  @model_changes
	end

	def field_attributes(columns = es_v2_columns, additional_data_columns = global_es_v2_columns)
	  local_fields = custom_field.attributes.slice(*columns) if custom_field.present?
	  return (local_fields || {}) unless additional_data
	  global_fields = additional_data&.attributes.slice(*additional_data_columns)
	  local_fields.merge(global_fields)
	end

	def custom_field_hash(field)
		{
				name: field.name,
				column: field.column_name,
				label: field.label,
				value: get_field_values(field),
				type: field.field_type.sub('custom_', ''),
				api_name: field.field_display_name
		}
	end

	def get_field_values(field)
		value = custom_field_values(nil, false, true)[field.name]
		(field.field_type == 'custom_multi_select_dropdown') ? return_empty_array_if_blank(value) : value
	end

	def return_empty_array_if_blank(value)
		value.presence || []
	end

	def agent_change_access?(change)
		return false unless User.current.agent?
		User.current.has_change_permission?(change) ? User.current.privilege?(:create_changes) || User.current.privilege?(:edit_changes) : false
	end

	# item_object example. config_items
	def cmdb_config_items_hash(item_object)
		details = { ids: [], type_ids: [], managed_by: [], managed_by_groups: [] }
		return details if Account.current.itam_powered_from_device42?
		item_object.each do |item|
			details[:ids] << item.id
			details[:type_ids] << item.ci_type_id
			details[:managed_by] << item.agent_id if item.agent_id.present?
			details[:managed_by_groups] << item.group_id if item.group_id.present?
		end
		details
  end
  end
end
