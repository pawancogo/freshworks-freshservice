class Itil::TaskDrop < BaseDrop

	include Rails.application.routes.url_helpers
	include JwtUtil
	delegate :workspace, to: :source
	alias_method :client, :workspace

	def initialize(source)
		super source
	end

	def id
		@source.human_display_id
	end

	def title
		@source.title
	end

	def description
		@source.description
	end

	def due_date
		in_user_time_zone(@source.due_date)
	end

	def start_date
		in_user_time_zone(@source.start_date)
	end

	def planned_start_date
		in_user_time_zone(@source.planned_start_date)
	end

	def planned_end_date
		in_user_time_zone(@source.planned_end_date)
	end

	def before_method(method)
		custom_fields = @source.custom_field
		field_val = "#{method}"
		custom_field_value = custom_fields[field_val]
		custom_field_value = get_dropdown_choice_value(method, custom_field_value) if(custom_fields[field_val].is_a?(Integer))
		custom_field_value = escape_newline_char(custom_field_value) if Account.current.placeholder_new_line_format? && custom_field_value && get_field_type(method) == :custom_paragraph
		if custom_field_value
			escape_custom_field_value(custom_field_value)
		else
			super
		end
	end

	def escape_custom_field_value(custom_field_value)
			return in_user_time_zone(custom_field_value) if custom_field_value.is_a?(Time)
			custom_field_value
	end

	def escape_newline_char(val)
		val.gsub(/\n/, '<br>')
	end

	def get_dropdown_choice_value(field_name, custom_field_value)
		@source.custom_form.custom_dropdown_fields.each do |field|
			return field.choices_id_to_value[custom_field_value] if field.dropdown? && field.name == field_name
		end
		custom_field_value
	end

	def get_field_type(field_name)
		@source.custom_form.custom_non_dropdown_fields.each do |field|
			return field.field_type if field.name == field_name
		end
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

	def requester
		@source.user
	end

	def user
		@source.user
	end

	def agent
		@source.owner
	end

	def group
		@source.group
	end

	def stack_rank
		parent_type = @source.taskable_type.demodulize.downcase
		task_sequencing_enabled = parent_type.to_sym.in?(%i(ticket problem change release))
		return unless task_sequencing_enabled
		@source.stack_rank
	end
	
	def url
		return journey_task_url if @source.journey_task?

		type = @source.taskable.class.name.split('::').join('_').downcase
		host, protocol = resolved_host_and_protocol(
			fallback_host: WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('host', @source, @context&.registers&.dig(:recipient_host)),
			fallback_protocol: @source.url_protocol,
			workspace:  @source.try(:workspace) || @source.taskable.try(:workspace)
		)
		send("#{type}_url", { id: @source.taskable.display_id, host: host, protocol: protocol })
	end

	def portal_url
		# Journey tasks use the same support URL builder (portal host via build_base_payload); no separate journey_*_url helper.
		return journey_task_url if @source.journey_task?

		type = @source.taskable.class.name.split('::').join('_').downcase
		host, protocol = resolved_host_and_protocol(
			fallback_host: get_portal_host,
			fallback_protocol: get_portal_protocol,
			workspace:  @source.try(:workspace) || @source.taskable.try(:workspace)
		)
		send("#{type}_url", { id: @source.taskable.display_id, host: host, protocol: protocol })
	end

	def status
		return journey_status if @source.journey_task?

		taskable_type = @source.taskable_type.demodulize.downcase
		Task::Status.fetch_status_name_by_key(taskable_type, @source.status)
	end

  def journey
    @source.journey
  end

  def journey_status
    return unless @source.journey_task?

    status_type = @source.deleted ? :DELETED : Task::Status::DEFAULT_STATUSES_ID_WITH_TYPE[@source.status]
    I18n.t("portal.journey.status.#{status_type}")
  end

	private

	def journey_task_url
		payload = build_base_payload

		activity_id = fetch_activity_id_from_meta || nil

		return build_journey_url(payload) if activity_id.blank?
		payload[:activity_id] = activity_id
		payload[:source] = 'action_items'
		build_journey_url_with_activity(payload)
	end

	def build_base_payload
		journey_obj = @source.taskable
		resolved_host = resolve_journey_portal_host(journey_obj)
		base = {
			id: @source.display_id,
			host: resolved_host,
			protocol: @source.account.url_protocol,
			journey_id: @source.taskable_display_id,
			type: @source.task_type
		}
		base[:token] = generate_guest_token if @source.owner&.guest_user?
		base
	end

	def resolve_journey_portal_host(journey_obj)
		return @source.account.host unless Account.current&.esm_multiple_portals_itsm?
		owner = @source.owner
		initiator = journey_obj&.requester
		resolution_type = owner&.guest_user? ? :requester : :task_fulfiller

		portal = Email::PortalResolver.resolve(
			resolution_type: resolution_type,
			recipient:       owner,
			workspace:       journey_obj&.workspace,
			requester:       initiator
		)
		portal&.host
	end

	def build_journey_url_with_activity(payload)
		route_helper = guest_user? ? :support_guest_journey_task_activity_web_path_url : :support_journey_task_activity_web_path_url
		Rails.application.routes.url_helpers.send(route_helper, payload)
	end

	def build_journey_url(payload)
		route_helper = guest_user? ? :support_guest_journey_task_web_path_url : :support_journey_task_web_path_url
		Rails.application.routes.url_helpers.send(route_helper, payload)
	end

	def guest_user?
		@source.owner&.guest_user?
	end

	def generate_guest_token
		generate_jwt_token({ account_id: @source.account.id, user_id: @source.owner_id })
	end

	def fetch_activity_id_from_meta
		return if @source.additional_data.blank?
		@source.additional_data['activity_display_id']
	end
end