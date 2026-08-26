class Ticket::TicketDrop < BaseDrop

	include Rails.application.routes.url_helpers
	include Va::Webhook::Constants
	include TicketConstants
	include TimeEntryPlaceholdersHelper
	include PlaceholdersMethodHelper
	include BusinessRules::ExecControllerMethods
	include TimeHelperMethods
	include Ticket::ItamLookupFieldsLoader
  include ItamPlaceholdersMethodHelper

	SERVICE_FIELD_OPTIONS = {cost_condition: "item.cost", quantity_condition: "requested_item.quantity"}.deep_freeze
	VISIBLE_FIELD_OPTIONS = {cost_condition: "item.cost && item.is_cost_visible?", quantity_condition: "requested_item.quantity && item.is_quantity_visible?"}.deep_freeze
	# Match requested item custom field placeholder
	# Example field name ri_30_cf_requester_name
	SR_FIELD_PATTERN = /^ri_(\d+)_(.*)/
	# Match shared field placeholder
	# Example field name sf_cf_field_name
	SHARED_FIELD_PATTERN = /^sf_(.*)/
	JOURNEY_FIELDS = %w[journey_data journey_request].freeze
	FIELD_TYPES_ENCODED_N_PERSISTED = [:custom_dropdown, :nested_child, :nested_field]

	# NOTE_LIMIT = 30 # Added tentatively. Can be changed based on observations

	self.liquid_attributes += [:requester , :deleted]

	delegate :group, :ticket_type, :from_email, :description_html, :attachments, :cloud_files, :archive_ticket?,
						:requester, :actual_requester, :requester_status_name, :source, :source_name,
						:portal_name, :department_head, :closed?, :active?, :major_ticket?, :minor_ticket?,
						:incident?, :service_request?, :predecessor_ticket, :successor_tickets,
						:acknowledged_by, :workspace, to: :actual_source

	delegate :workspace, to: :actual_source

	def initialize(source)
		super source
	end

	# hack cause we've defined source as a method/attr on the drop.
	# ideally, we should change @source in base_drop to @_source to avoid
	# such name conflicts
	def actual_source
		@source
	end

	# gives primary alert only if AMS is enabled and INC/MI has source as alert
	def primary_alert
		return unless @source.ams_ticket?

		@source.primary_alert
	end

	def subject
		escape_liquid_attribute(@source.subject)
	end

	def parent_change
		@source.list_changes(skip_multiple: true)
	end 

	def parent_ticket
		@source.major_ticket	
	end

	def approval
		@source.get_final_approval
	end

	def id
		@source.human_display_id
	end

	def raw_id
		@source.id
	end

	def encode_id
		@source.encode_display_id
	end

	def description
		resolved_portal = @context&.registers&.dig(:resolved_portal) if Account.current.multiple_portals_itsm_enabled?
		@description_with_attachments ||= @source.description_with_attachments(resolved_portal: resolved_portal)
	end

	def description_text
		@source.description
	end

	def agent
		@source.responder
	end

	def status
		@source.status_name
	end

	def priority
		TicketConstants.priority_list[@source.priority]
	end

	def problem
		@source.list_problems
	end

	def tags
		@source.tag_names.join(', ')
	end

	def due_by_time
		in_user_time_zone(@source.due_by)
	end

	def due_by_time_iso
		date_in_iso(@source.due_by)
	end

	def due_by_hrs
		in_user_time_zone(@source.due_by, "%I:%M %p")
	end

	def fr_due_by_time
		in_user_time_zone(@source.frDueBy)
	end

	# def fr_due_by_time
	# 	in_user_time_zone(@source.frDueBy).strftime("%B %e %Y %I:%M %p")
	# end

	def fr_due_by_hrs
		in_user_time_zone(@source.frDueBy, "%I:%M %p")
	end

	def planned_start_date
		in_user_time_zone(@source.planned_start_date)
	end

	def planned_end_date
		in_user_time_zone(@source.planned_end_date)
	end

	def planned_start_date_iso
		date_in_iso(@source.planned_start_date)
	end

	def planned_end_date_iso
		date_in_iso(@source.planned_end_date)
	end

	def planned_effort
		@source.planned_effort
	end

	def url
		resolve_url @context&.registers&.dig(:recipient_host)
	end

	def url_contact_view
		resolve_url
	end

	def full_domain_url
		support_ticket_url(@source, :host => @source.account.full_domain, :protocol=> @source.url_protocol)
	end

	def public_url
		resolve_public_url @context&.registers&.dig(:recipient_host)
	end

	def public_url_contact_view
		resolve_public_url
	end

	def portal_url
		host, protocol = resolved_host_and_protocol(
			fallback_host: WorkspaceStrategies::Helpers::Ticket.fetch('portal_host', @source, @context&.registers&.dig(:recipient_host)),
			fallback_protocol: @source.url_protocol
		)
		support_ticket_url(@source, host: host, protocol: protocol) if host.present?
	end

	def current_portal_url
		helpdesk_ticket_url(@source, :host => get_portal_host, :protocol=> get_portal_protocol)
	end

	def latest_public_comment
		resolved_portal = @context&.registers&.dig(:resolved_portal)
		@last_public_comment ||= @source.liquidize_comment(@source.latest_public_comment, resolved_portal: resolved_portal)
	end

	def latest_private_comment
		@last_private_comment ||= @source.liquidize_comment(@source.latest_private_comment)
	end

	def public_comments
		# source.notes.public_notes.exclude_source('meta').newest_first
		notes = @source.public_notes_support_portal
		notes.includes([:attachments_sharable, :schema_less_note, :note_body, :attachments, {:user => :avatar} ])
	end

	def task_dependency_status
		@source.task_dependency&.finish_to_start_dependency? ? I18n.t('itil.task.enabled') : I18n.t('itil.task.disabled')
	end

	def xla_score
		@source.xla_score
	end

	def xla_status
		level = @source.xla_score_level
		::XlaConstants::SCORE_LEVEL_BY_VALUE[level].to_s
	end

	def total_time_spent
		@formatted_time ||= calculate_time_spent
	end

	def satisfaction_survey
		if Account.current.csat_survey_serv?
			@satisfaction_survey_embed_content ||= ::Csat::SurveyMatcher.satisfaction_survey_embed_content(@source)
		else
			Survey.satisfaction_survey_html(@source)
		end
	end

	def preview_survey
		if Account.current.csat_survey_serv?
			@survey_embed_content ||= ::Csat::SurveyMatcher.survey_embed_content(@source)
		else
			Survey.preview_survey_html(@source)
		end
	end

	def surveymonkey_survey
		Integrations::SurveyMonkey.survey_html(@source)
	end

	def created_on
		@source.created_at
	end

	def created_at
		in_user_time_zone(@source.created_at)
	end

	def created_at_iso
		date_in_iso(@source.created_at)
	end

	def modified_on
		@source.updated_at
	end

	def status_changed_on
		@source.ticket_states.status_updated_at
	end

	def freshness
		@source.freshness.to_s
	end

	def default_resolution_notes
		@source.resolution_notes&.notes_html
	end

	def close_ticket_url
		@close_ticket_url ||= close_support_ticket_path(@source, :host => @source.portal_host, :protocol=> @source.url_protocol)
	end

	def support_ticket_view_tab_url
		view_tab_support_ticket_path(@source) + '?tab_type=related_tickets'
	end

	def before_method(method)
		return JourneyService::Utils.associated_journey(@source)&.dig(method.to_sym) if JOURNEY_FIELDS.include?(method)

		if service_request? && (item_field?(method) || (Account.current.itsm_wf_sf_placeholders? && shared_field?(method)))
			item_display_id = parse_item_display_id(method)
			return if !item_display_id && item_field?(method)

			load_requested_items_data if @ri_custom_fields.nil?
			if item_field?(method)
				resolved_value = resolve_item_level_field(item_field_name(method), item_display_id)
				return resolved_value if resolved_value.present?
			elsif shared_field?(method)
				return resolve_shared_field(method)
			end
		end

		# Handle regular ticket custom fields
		content_fields = @source.custom_content_fields
		custom_fields = @source.active_custom_fields_values(:value_as_str)
		@date_fields ||= @source.ticket_custom_date_iso_fields
		field_val = "#{method}_#{@source.account_id}"
		custom_field_value = custom_fields[field_val]
		custom_field_value = escape_newline_char(custom_field_value) if Account.current.placeholder_new_line_format? && fetch_para_fields.include?(field_val) && custom_field_value
		# custom_field_value = custom_fields["#{method}_#{@source.account_id}"]
		content_field_value = content_fields["#{method}_#{@source.account_id}"]
		date_field_value = @date_fields["#{method}_#{@source.account_id}"]
		if custom_field_value

			is_field_with_choice_encoded_from_ui = @source.workspace.all_ticket_custom_fields.any? { |field| FIELD_TYPES_ENCODED_N_PERSISTED.include?(field.field_type.to_sym) && field[:name] == field_val }
  		is_field_with_choice_encoded_from_ui ? custom_field_value : escape_custom_field_value(custom_field_value)
		elsif content_field_value
			CGI.unescapeHTML(content_field_value)
		elsif date_field_value
			date_in_iso(date_field_value)
		elsif (custom_lookup_value = all_lookup_values(@source, method, 'ticket')).present?
			val = custom_lookup_value.is_a?(Array) ? custom_lookup_value.join(', ') : custom_lookup_value
			escape_custom_field_value(val)
		else
			super
		end
	end

    def fetch_para_fields
      @source.workspace.memoized_non_filterable_ticket_fields_by_name.each_with_object([]) { |(key, val), arr| arr.push(key) if val.field_type.eql?('custom_paragraph') }
    end

    def fetch_sr_para_fields(source_item)
      @source_item_sr_para_fields[source_item.display_id] ||= source_item.flat_fields.select { |x| x.field_type == 'custom_paragraph' }.map { |x| x.name.split('_')[(0...-1)].join('_') }
    end

	def current_portal
		@portal
	end

	def cc_content
      CcViewHelper.new(@source, @source.cc_email_hash[:tkt_cc], @source.cc_email_hash[:dropped_cc_emails]).cc_content
    end

	def claz_name
	    @source.class.name.demodulize
	end

	def human_display_id
		@source.human_display_id
	end

	def status_id
		@source.status
	end

	def ticket_sharers_list
		@source.ticket_sharers_hash
	end

	def ticket_cc_list
		@source.cc_emails_hash
	end

	def category_def
    @source.category
  end

  def sub_category_def
    @source.sub_category
  end

  def item_category_def
    @source.item_category
  end

  def associated_asset_ids
		@source.config_items.pluck(:display_id).join(',')
  end

  def associated_asset_names
		@source.config_items.pluck(:name).join(',')
	end

	def associated_service_ids
		@source.config_service_items.pluck(:display_id).join(',')
	end

	def associated_service_names
		@source.config_service_items.pluck(:name).join(',')
	end

  def original_id
    @source.display_id
  end
  alias_method :id_numeric, :original_id

  def department
    @source.department_name
  end

  def service_request_cost
    "#{@source.account.currency_symbol} #{"%.2f" % @source.service_request_cost}" if service_request?
  end

  def service_requested_for
    @source.requested_for_user.name_details if service_request?
  end

  def service_request_item_names
    @source.catalog_items.map(&:name).join(", ") if service_request?
  end

  def service_request_item_details
    return unless service_request?
    currency_symbol = @source.account.currency_symbol
    item_details = ""
    @source.requested_catalog_items.includes([{item: :category}, :location]).each{|req_item|
      item = req_item.item
      item_details << "Name: #{item.name}"
      item_details << ", Category: #{item.category.name}" if item.category_id
      item_details << ", Cost: #{currency_symbol} #{"%.2f" % item.cost}" if item.cost
      item_details << ", Quantity: #{req_item.quantity}" if item.is_quantity_visible?
      item_details << ", From: #{in_user_time_zone(req_item.from_date,:short_day_with_month_and_time)}" if req_item.from_date
      item_details << ", To: #{in_user_time_zone(req_item.to_date,:short_day_with_month_and_time)}" if req_item.to_date
      item_details << ", Location: #{req_item.location.name}" if req_item.location_id?
      item_details << ". <br />"
    }
    item_details
  end

  TicketConstants::URGENCY_IMPACT.each do |ticket_field|
    define_method("#{ticket_field}") do
      TicketConstants.send("translate_#{ticket_field}_name", @source.send("#{ticket_field}"))
    end
  end

  def service_item_fields
    return unless service_request?
		fetch_service_item_fields(:agent_fields, SERVICE_FIELD_OPTIONS)
  end

  def visible_service_item_fields
    return unless service_request?
		fetch_service_item_fields(:requester_fields, VISIBLE_FIELD_OPTIONS)
	end

	def formatted_service_item_fields
		return format_content([]) unless service_request?
		raw_fetch_service_item_fields(:agent_fields, SERVICE_FIELD_OPTIONS)
	end

	def formatted_visible_service_item_fields
		return format_content([]) unless service_request?
		raw_fetch_service_item_fields(:requester_fields, VISIBLE_FIELD_OPTIONS)
	end

  def request_summary
    return unless service_request?
    item_hash = fetch_requested_items

    return if item_hash.blank?
    item_details = "<strong style='margin-top:30px;display: inline-block;'> #{I18n.t('catalog.service_request.request_summary')} </strong><table style='margin-left:20px;width:100%;'>"
    item_hash.each do |k,v|
      item_details << "<tr><td style='width:50%;'>#{v[:name]}</td>"
      item_details << (v[:qty] ? "<td>Qty : #{v[:qty]}</td>" : "<td></td>")
      item_details << "</tr>"
    end

    item_details << "</table>"
  end

  def require_approval?
    return false if !(portal_user && @source.service_request?)
    @approval = @source.approvals.all_approvals(portal_user.id).requested_approvals.first
  end

	#Added to Intimate freshteam when parent ticket is resolved or closed via workflow
	def onb_req_display_id
			 onboarding_request&.display_id
	end

  def onboarding_request
		(@source.minor_ticket? ? parent_ticket : @source).onboarding_request if @source.onboarding?
	end

	def offb_req_display_id
		offboarding_request&.display_id
	end

	def offboarding_request
		(@source.minor_ticket? ? parent_ticket : @source).offboarding_request if @source.offboarding?
	end

	def resolved_at
		in_user_time_zone(@source.resolved_at)
	end

	def resolved_at_iso
		date_in_iso(@source.resolved_at)
	end

	def acknowledged_at
		in_user_time_zone(@source.acknowledged_at)
	end

	def acknowledged_at_iso
		date_in_iso(@source.acknowledged_at)
	end

	def closed_at
		in_user_time_zone(@source.closed_at)
	end

	def closed_at_iso
		date_in_iso(@source.closed_at)
	end

	def mttd
		# Using .to_i as #formatted_time_diff rounds the seconds which causes the calculations to have 1 second extra when invoked as a placeholder.
		formatted_time_diff(@source.mean_time_to_detect.to_i) if @source.mean_time_to_detect
	end

	def mtta
		# Using .to_i as #formatted_time_diff rounds the seconds which causes the calculations to have 1 second extra when invoked as a placeholder.
		formatted_time_diff(@source.mean_time_to_acknowledge.to_i) if @source.mean_time_to_acknowledge
	end

	def mttr
		# Using .to_i as #formatted_time_diff rounds the seconds which causes the calculations to have 1 second extra when invoked as a placeholder.
		formatted_time_diff(@source.mean_time_to_resolve.to_i) if @source.mean_time_to_resolve
	end

	def duration
		# Using .to_i as #formatted_time_diff rounds the seconds which causes the calculations to have 1 second extra when invoked as a placeholder.
		formatted_time_diff(@source.duration.to_i) if @source.duration
	end

	def promoted_at
		in_user_time_zone(@source.promoted_at)
	end

	def promoted_at_iso
		date_in_iso(@source.promoted_at)
	end

	def client
		WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('resolve_pseudo_associations', self, :client)
	end

	def contact
		WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('resolve_pseudo_associations', self, :contact)
	end

	private

		def escape_custom_field_value(custom_field_value)
			if custom_field_value.is_a?(Time)
				in_user_time_zone(custom_field_value) if custom_field_value.is_a?(Time)
			elsif custom_field_value.is_a?(String)
				escape_liquid_attribute(custom_field_value)
			elsif custom_field_value.is_a?(Date)
				in_user_time_zone(custom_field_value, :short_day_with_week)
			else
				custom_field_value
			end
		end

	  def escape_newline_char(val)
	  	val.gsub(/\n/, '<br>')
	  end

		def calculate_time_spent
			minutes = @source.time_sheets.inject(0){ |total,time_sheet| total + time_sheet.time_spent }/60
			"%02d:%02d" % [ minutes/60, minutes%60]
		end

		def fetch_requested_items
	      request_summary_from_redis = $redis_others.hgetall((Itil::RedisKeys::REQUEST_ITEM_SUMMARY % {:account_id => @source.account_id, :ticket_id => @source.id}))
	      unless request_summary_from_redis.blank?
	        ids = request_summary_from_redis.keys
	        @source.account.catalog_items.active.visible.select("id,name,quantity_visibility")
	          .where(id: ids).order(Arel.sql("field(id, #{ids.join(',')})")).each_with_object({}) do |item, hsh|
	          hsh[item.id] = {:name => item.name, :qty => (item.is_quantity_visible? ? request_summary_from_redis[item.id.to_s] : nil)}
	        end
	      else #not joining as the time taken is more compared to eager load
	        @source.account.requested_catalog_items.includes(:item).where(service_request_id: @source.related_ticket_ids).each_with_object({}) do |req_item, hsh|
	          hsh[req_item.item_id] = {:name => req_item.item.name, :qty => (req_item.item.is_quantity_visible? ? req_item.quantity : nil)}
	        end
	      end
	    end

    def create_table_row(field,value,separator = ":")
      row_html = ""
      row_html << "<tr>\n<td style='text-align:left; vertical-align:top;'>\n #{field} \n</td>"
      row_html << "<td style='vertical-align:top;'> #{separator} </td>\n"
      value = value.to_s.gsub(/[\r\n]+/, "<br />")
      row_html << "<td style='text-align:left; vertical-align:top;'>\n #{value} \n</td></tr>"
      row_html
    end

    def get_date_time_format
      :short_day_with_time_and_zone
    end

    def format_date_field_value(date_field, requested_item, item_value = nil, time_format: get_date_time_format)
      date_only = !date_field.field_options.nil? && (date_field.field_options['date_only'].to_s == 'true')
      field_value = if date_field.formula_field? && item_value.present?
        item_value
      else
        date_only ? requested_item.requested_item_value.get_date_value(date_field.column_name, date_only) : requested_item.requested_item_value.send(date_field.column_name)
      end
      date_only ? field_value.strftime(Account.current.date_type(:short_day_with_week)) : in_user_time_zone(field_value, time_format)
    end

    def get_item_field_data(item_field, requested_item, fields_list, item_value)
       return if item_field.field_type == Catalog::ItemConstants::CUSTOM_STATIC_RICH_TEXT
        case item_field.field_type
        when "custom_date".freeze
          time = format_date_field_value(item_field, requested_item, item_value)
          fields_list << create_table_row(item_field.label, time)
        when "custom_checkbox".freeze
          fields_list << create_table_row(item_field.label,"Yes".freeze)
        when "nested_field".freeze
          fields_list << create_table_row(item_field.label,item_value)
          item_field.nested_fields.each do |nested|
          	nested_item_value = requested_item.requested_item_value.send(nested.column_name)
          	fields_list << create_table_row(nested.label,nested_item_value) if nested_item_value
      	  end
        else
          fields_list << create_table_row(item_field.label,item_value)
        end
    end

    def fetch_service_item_fields (selected_item_fields,options)
      fields_list = String.new
      fields_list << "\n<table style='margin:0px;padding:0px;'>\n"
      currency_symbol = @source.account.currency_symbol
      sec_visibile_fields = selected_item_fields.eql?(:agent_fields) ? :sec_fields : :portal_sec_fields
      @source.requested_catalog_items.includes([:requested_item_value, :lookup_field_value, :requested_item_additional_value_ext, :field_attachments,
        { :item => [:category, { (selected_item_fields.eql?(:agent_fields) ? :visible_fields : :portal_visible_fields) => :nested_fields }] },:location ]).each do |requested_item|
				load_requested_item_itam_lookup_fields_values(requested_item)
        item = requested_item.item
        fields_list << create_table_row(I18n.t('catalog.category.item.item_name').freeze, item.name)
        fields_list << create_table_row(I18n.t('catalog.category_title').freeze, item.category.name) if item.category_id
        fields_list << create_table_row(I18n.t('catalog.category.item.cost').freeze, "#{currency_symbol} #{"%.2f" % item.cost}") if eval(options[:cost_condition])
        fields_list << create_table_row(I18n.t('portal.catalog_item.quantity').freeze, requested_item.quantity) if eval(options[:quantity_condition])
        fields_list << create_table_row(I18n.t('portal.tickets.sr.from').freeze, in_user_time_zone(requested_item.from_date, :short_day_with_month_and_time)) if requested_item.from_date
        fields_list << create_table_row(I18n.t('portal.tickets.sr.to').freeze, in_user_time_zone(requested_item.to_date, :short_day_with_month_and_time)) if requested_item.to_date
        fields_list << create_table_row(I18n.t('portal.tickets.sr.location').freeze, requested_item.location.name) if requested_item.location_id?
        item.send(selected_item_fields).each do |item_field|
        	next if selected_item_fields.eql?(:requester_fields) && hidden_service_request_field?(requested_item.id, item_field.name)
          rendering_context = @context ? @context['rendering_context'] : nil
          item_value = requested_item.get_item_field_value(item_field, rendering_context: rendering_context)
          get_item_field_data(item_field, requested_item, fields_list, item_value) if item_value
          if item_field.has_section?
          	item_field.send(sec_visibile_fields).each do |sec_field|
          		next if selected_item_fields.eql?(:requester_fields) && hidden_service_request_field?(requested_item.id, sec_field.name)
          		item_value = requested_item.get_item_field_value(sec_field, rendering_context: rendering_context)
          		get_item_field_data(sec_field, requested_item, fields_list, item_value) if item_value
          	end
          end
        end
        fields_list << "<tr><td colspan='3' style='height:5px;'></td></tr>\n" if requested_item != @source.requested_catalog_items.last
      end
      fields_list << "</table>\n"
      fields_list
		end

		def raw_fetch_service_item_fields(selected_item_fields, options)
			items = []
			currency_symbol = @source.account.currency_symbol
			@source.requested_catalog_items.includes([:requested_item_value, :lookup_field_value, :requested_item_additional_value_ext, :field_attachments,
        { :item => [:category, { (selected_item_fields.eql?(:agent_fields) ? :visible_fields : :portal_visible_fields) => :nested_fields }] },:location ]).each do |requested_item|
				load_requested_item_itam_lookup_fields_values(requested_item)
				item = requested_item.item
				fields_hash = Hash.new
				fields_hash['id'] = item.id
				fields_hash['name'] = item.name
				fields_hash['category'] = item.category.name if item.category_id
				fields_hash['cost'] = "#{currency_symbol} #{"%.2f" % item.cost}" if eval(options[:cost_condition])
				fields_hash['quantity'] = requested_item.quantity if eval(options[:quantity_condition])
				fields_hash['from'] = in_user_time_zone(requested_item.from_date,:short_day_with_month_and_time) if requested_item.from_date
				fields_hash['to'] = in_user_time_zone(requested_item.to_date,:short_day_with_month_and_time) if requested_item.to_date
				fields_hash['location'] = requested_item.location.name if requested_item.location_id?
				custom_fields = Hash.new
				item.send(selected_item_fields).each do |item_fields|
					item_value = requested_item.get_item_field_value(item_fields)
					if item_value then
						case item_fields.field_type
							when "custom_date".freeze
								time = format_date_field_value(item_fields, requested_item, item_value, time_format: :short_day_with_time)
								custom_fields[item_fields.label] = time
							when "custom_checkbox".freeze
								custom_fields[item_fields.label] = item_value
							when "nested_field".freeze
								custom_fields[item_fields.label] = item_value
								item_fields.nested_fields.each do |nested|
									nested_item_value = requested_item.requested_item_value.send(nested.column_name)
									custom_fields[nested.label] = nested_item_value if nested_item_value
								end
							else
								custom_fields[item_fields.label] = item_value
						end
					end
				end
				fields_hash['custom_fields'] = custom_fields
				items << fields_hash
			end
			format_content(items)
		end

		def format_content(items)
			content_type = @context.registers[:content_type]
			return case content_type
				when XML
					items.to_xml(root: 'items', skip_instruct: true)
				when JAVASCRIPT_OBJECT_NOTATION
					items.to_json
				else
					items
			end
		end

	def item_field?(method)
		method =~ SR_FIELD_PATTERN
	end

	def parse_item_display_id(method)
		(method.match(SR_FIELD_PATTERN) || [])[1]
	end

	def item_field_name(method)
		(method.match(SR_FIELD_PATTERN) || [])[2]
	end

	def shared_field?(method)
		method =~ SHARED_FIELD_PATTERN
	end

	def shared_field_name(method)
		(method.match(SHARED_FIELD_PATTERN) || [])[1]
	end

	# Load requested items data (custom fields, date fields, shared fields)
	def load_requested_items_data
		@ri_custom_fields ||= {}
		@ri_date_fields ||= {}
		@ri_shared_field_mappings ||= {}
		@source_items_hash ||= {}
		@reference_form ||= @source.workspace&.service_catalog_reference_form

		@source.requested_catalog_items.includes(:item, :requested_item_additional_value_ext, :field_attachments).each do |requested_item|
			load_requested_item_itam_lookup_fields_values(requested_item)
			source_item = requested_item.item
			load_item_custom_fields(requested_item, source_item)
			load_item_date_fields(requested_item, source_item)
			load_item_shared_fields(source_item)
		end
	end

	# Load custom fields for item-level placeholders and store source item
	def load_item_custom_fields(requested_item, source_item)
		@source_items_hash[source_item.display_id] = source_item
		custom_fields_data = requested_item.custom_fields_hash
		custom_fields_data['description'] = source_item.description
		@ri_custom_fields[source_item.display_id] = custom_fields_data
	end

	# Load date fields for item-level placeholders
	def load_item_date_fields(requested_item, source_item)
		@ri_date_fields[source_item.display_id] = requested_item.custom_date_iso_fields
	end

	def load_item_shared_fields(source_item)
		source_item.send(:active_derived_fields).each do |derived_field|
			# remove account_id suffix from derived field name
			derived_field_name = derived_field.name[0..derived_field.name.rindex('_') - 1]
			next unless derived_field_name

			# Use derived field name as mapping key for consistent placeholder resolution.
			# For non-nested fields, shared and derived names are identical (minus account suffix).
			# For nested fields, the derived name has an extra identifier (e.g., cf_02_dep_2 vs cf_dep_2).
			mapping_key = shared_field_mapping_key(derived_field) || derived_field_name

			# Only persist derived_field_name when it differs from the mapping key (nested fields).
			# For non-nested fields, mapping_key == derived_field_name, so no need to store it.
			is_nested = derived_field.nested_field?
			item_data = { item_id: source_item.display_id }
			item_data[:derived_field_name] = derived_field_name if is_nested

			@ri_shared_field_mappings[mapping_key] ||= []
			@ri_shared_field_mappings[mapping_key] << item_data

			# Register lookup field _id and _email variants
			if derived_field.all_lookup_field?
				@ri_shared_field_mappings["#{mapping_key}_id"] ||= []
				@ri_shared_field_mappings["#{mapping_key}_id"] << { item_id: source_item.display_id }
				@ri_shared_field_mappings["#{mapping_key}_email"] ||= []
				@ri_shared_field_mappings["#{mapping_key}_email"] << { item_id: source_item.display_id }
			end

			# Register date field variant for ISO date resolution
			if derived_field.date_field?
				@ri_shared_field_mappings["#{mapping_key}_iso"] ||= []
				@ri_shared_field_mappings["#{mapping_key}_iso"] << { item_id: source_item.display_id }
			end
		end
	end

	# Look up the original shared field name from the reference form for nested fields.
	# Only nested child fields (level 2/3) have a name mismatch — populate_meta_data inserts
	# a unique identifier (e.g., derived: cf_02_dep_2 vs shared: cf_dep_2).
	# For non-nested fields, returns nil (caller falls back to derived field name which matches).
	def shared_field_mapping_key(derived_field)
		return unless derived_field.nested_field? && @reference_form

		shared_field_id = derived_field.reference&.dig('field_id')
		return unless shared_field_id

		shared_field = @reference_form.find_field_by(:id, shared_field_id)
		return unless shared_field&.name

		shared_field.name[0..shared_field.name.rindex('_') - 1]
	rescue StandardError
		nil
	end

	# Resolve item-level field placeholder (ticket.ri_11_cf_field_name)
	def resolve_item_level_field(field_name, item_display_id)
		custom_field_value = @ri_custom_fields.dig(item_display_id.to_i, field_name)
		source_item = @source_items_hash[item_display_id.to_i]
		@source_item_sr_para_fields ||= {}
		custom_field_value = escape_newline_char(custom_field_value) if Account.current.placeholder_new_line_format? && source_item && fetch_sr_para_fields(source_item).include?(field_name) && custom_field_value
		date_field_value = @ri_date_fields.dig(item_display_id.to_i, field_name)

		return escape_custom_field_value(custom_field_value) if custom_field_value
		return date_in_iso(date_field_value) if date_field_value
	end

	# Resolve shared field placeholder (ticket.sf_cf_field_name)
	# When multiple requested items share the same field, resolve to the last item's value
	# (nil if the last item has the field but no value).
	def resolve_shared_field(method)
		field_name = shared_field_name(method)
		return unless field_name

		items_with_field = @ri_shared_field_mappings[field_name]
		return if items_with_field.blank?

		last_item_data = items_with_field.last
		lookup_name = last_item_data[:derived_field_name] || field_name
		resolve_item_level_field(lookup_name, last_item_data[:item_id])
	end

	def hidden_service_request_field?(requested_item_id, field_name)
			hidden_service_request_fields&.dig(requested_item_id.to_s)&.include?(field_name)
		end

		def hidden_service_request_fields
		@_hidden_fields ||= init_business_rules_hidden_fields(@source, :requester)
	end

	def resolve_url(recipient = nil)
			host, protocol = resolved_host_and_protocol(
				fallback_host: WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('host', @source, recipient),
				fallback_protocol: @source.url_protocol
			)
			helpdesk_ticket_url(@source, host: host, protocol: protocol) if host.present?
		end

		def resolve_public_url(recipient_host = nil)
			@source.populate_access_token if @source.access_token.blank?

			host, protocol = resolved_host_and_protocol(
				fallback_host: WorkspaceStrategies::Helpers::Ticket.fetch('portal_host', @source, recipient_host),
				fallback_protocol: @source.url_protocol
			)
			public_ticket_url(@source.access_token, host: host, protocol: protocol) if host.present?
		end
end
