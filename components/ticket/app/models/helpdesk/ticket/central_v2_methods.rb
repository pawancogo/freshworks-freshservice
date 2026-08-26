# frozen_string_literal: true

class Helpdesk::Ticket
  module CentralV2Methods
    extend ActiveSupport::Concern
  
  def custom_field_hash_v2
    # lookup field values instance variable is set to nil to force recalculation when the lookup field has no value. In such cases, the field should be sent as null rather than as symbols
    @lookup_field_values = nil
    workspace.all_ticket_custom_fields.each_with_object([])  do |field_obj, array|
      name = field_obj.name
      flexi_field_entry = field_obj.flexifield_def_entry
      field_type = (flexi_field_entry&.flexifield_coltype || field_obj.field_type)&.sub('custom_', '')
      field_hash = {
        # name is expected to have `_<ACCOUNT_ID>` in suffix. So trimming it before publishing to consumers
        name: name[0..(name.rindex('_') - 1)],
        column: field_obj.field_column_name,
        label: field_obj.label,
        value: custom_field[name],
        type: field_type,
        field_type: field_obj.field_type,
        id: field_obj.id
      }
      field_hash[:date_only] = field_obj.try(:date_only?) if field_obj.field_type.eql?('custom_date')
      array << field_hash
    end
  end

  def nullify_and_sync_analytics_fields(deleted_fields)
    self.event_uuid ||= generate_event_id
    central_properties = collect_properties_v2
    central_properties[:event_uuid] = event_uuid
    payload = { params: central_properties, version: 2 }
    central_obj = FreshpipeServices::PushToCentral.new(:central_v2)
    central_obj.build_payload(payload[:params])
    central_obj.payload[:skip_payload_building] = true
    central_obj.payload[:payload][:event_info][:defer_downstream_consumption] = true
    custom_fields = central_obj.payload[:payload][:model_properties][:custom_fields]
    deleted_fields.each do |field_hash|
      custom_fields << field_hash
    end
    LoadBalancedSidekiqWorker.enqueue(FreshPipe, { params: central_obj.payload })
    update_es_index(true)
  end

  def status_hash
    # Always send agent status name
    { id: status, name: Helpdesk::TicketStatus.translate_status_name(ticket_status, 'name') }
  end

  def sla_policy_hash
    sla_policy_value = { id: sla_policy_id, sla_policy_name: sla_policy&.name }
    sla_policy_value.merge(workspace_id: sla_policy&.workspace_id)
  end

  def responder_email
    responder.try(:email).to_s
  end

  def get_department_name
    department.try(:name).to_s
  end

  # [V1-Cleanup] only id and name to be selected
  def tags_list
    tags.collect { |tag| { id: tag.id, name: tag.name } }
  end

  #table ui methods
  def custom_fields_hash(options)
    custom_fields_hash = {}
    custom_field_from_cache = custom_field_via_cache(apply_translation: true, load_ms: (options[:transform_ms_fields].nil? ? true : options[:transform_ms_fields]), table_view: true, lookup_value: :value)
    RequestStore.store[:custom_fields_without_para] ||= (options[:select_fields] & Account.current.ticket_custom_field_names)
    custom_fields = RequestStore.store[:custom_fields_without_para]
    custom_fields.each{ |cf| custom_fields_hash[cf] = custom_field_from_cache[cf.to_s] }
    custom_fields_hash
  end

  def note_url
    Rails.application.routes.url_helpers.latest_note_helpdesk_ticket_path(self)
  end

  def hover_url
    Rails.application.routes.url_helpers.hover_card_itil_requester_path(requester_id)
  end

  def get_iris_group_agent_info
    group ? group.observer_notification_enabled? ? group.agents.pluck(:user_id) : group.assignable_agent_groups.map(&:user_id) : []
  end

  def get_watchers_info
    subscriptions.pluck(:user_id)
  end

  def get_sharers_info
    sharer_subscriptions.pluck(:user_id)
  end

  def get_agent_notifiers
    #Used for IRIS notifications. Check for email notification enabled not needed here.
    workspace.agents_to_notify_cache(notification_type: EmailNotification::NEW_TICKET)
  end

  def is_merged_ticket
    parent_ticket.present?
  end

  def tkt_fcr_violation
    !first_call_resolution?
  end

  def associated_ci_count
    count = 0
    if RequestStore.store[TicketConstants::ASSOCIATE_CI_TO_TICKET]
      count = associated_assets_count
    else
      count = reports_hash["associated_ci_count"].to_i
    end
    count
  end

  def associated_assets_count
    loaner_service_request? ? get_requested_loaner_item.cmdb_requests.count : cmdb_requests.count
  end

  def associated_itam_ci_count_by_type(item_type)
    return 0 unless Account.current.itam_powered_from_device42?
    ticket_cmdb_requests = loaner_service_request? ? get_requested_loaner_item.cmdb_requests : cmdb_requests
    if item_type == Itam::Cmdb::Request::ITEM_TYPE_BY_ID[2] # business_services
      ticket_cmdb_requests.services.count
    else
      ticket_cmdb_requests.send(item_type).count
    end
  end

  # def tkt_st_rating
  #   Survey.survey_names(Account.current).to_h[schema_less_ticket.st_survey_rating]
  # end

  %w[
    agent_reassigned_count group_reassigned_count agent_reply_count child_tickets_count customer_reply_count
    private_note_count public_note_count reopened_count task_count requester_update_count
  ].each do |method|
    define_method method do
      reports_hash[method].to_i
    end
  end

  # Non Count Reports Hash properties
  %w[
    first_response_group_id first_response_department_id first_response_agent_id ticket_created_by
  ].each do |method|
    define_method method do
      reports_hash[method]
    end
  end

  def total_cost
    reports_hash['total_cost'].to_i if service_request?
  end

  def total_qty_requested
    reports_hash['total_qty_requested'].to_i if service_request?
  end

  def avg_response_time_bhrs
    ticket_states.avg_response_time_by_bhrs ? ticket_states.avg_response_time_by_bhrs.to_i : nil
  end

  def avg_response_time_bhrs_in_ms
    ticket_states.avg_response_time_by_bhrs ? (ticket_states.avg_response_time_by_bhrs * 1000).to_i : nil
  end

  def avg_response_time_chrs
    ticket_states.avg_response_time ? ticket_states.avg_response_time.to_i : nil
  end

  def avg_response_time_chrs_in_ms
    ticket_states.avg_response_time ? (ticket_states.avg_response_time * 1000).to_i : nil
  end

  def first_resp_time_bhrs
    ticket_states.first_resp_time_by_bhrs ? ticket_states.first_resp_time_by_bhrs.to_i : (::Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.include?(status) ? 0 : nil)
  end

  def resolution_time_bhrs_cal
    resolution_time_by_bhrs ? resolution_time_by_bhrs.to_i : (::Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.include?(status) ? 0 : nil)
  end

  def major_ticket_id
    major_ticket&.id if minor_ticket?
  end

  # TODO: some model changes are redundant, eg: department_id, agent_id etc
  def parse_model_changes(_changes)
    return {} unless _changes
    _changes.keys.each do |key|
      case key
      when :status_name, :priority_name, :source_name, :urgency_name, :impact_name, :workspace_name
        _changes[key] = [_changes[key].first, _changes[key].last]
      when :group_name
        old_group_name = _changes[key].first.eql?('No Group') ? ::Enrichment::Constant::NONE : _changes[key].first
        group_name = _changes[key].last.eql?('No Group') ? ::Enrichment::Constant::NONE : _changes[key].last
        _changes[:group_name] = [old_group_name, group_name]
      when :department_id
        # TODO: When department is nullified, department change won't be published
          _changes[:department_name] = [_changes[:department_name].first, _changes[:department_name].last]
          _changes[:department_id] = [_changes[key].first, _changes[key].last]
      when :responder_id
        _changes[:agent_id] = [_changes[key].first, _changes[key].last]
        old_agent_name = _changes[:responder_name].first.eql?('No Agent') ? ::Enrichment::Constant::NONE : _changes[:responder_name].first
        agent_name = _changes[:responder_name].last.eql?('No Agent') ? ::Enrichment::Constant::NONE : _changes[:responder_name].last
        _changes[:agent_name] = _changes[:responder_name] = [old_agent_name, agent_name]
      when :boolean_tc03
        if _changes.key?(:due_by)
          _changes[:manual_due_by] = [_changes[:due_by].first, _changes[:due_by].last]
          _changes.delete(:due_by)
        end
      when :datetime_tc02, :datetime_tc03
        attr_map = { datetime_tc02: :planned_start_date, datetime_tc03: :planned_end_date }
        _changes[attr_map[key]] =  [_changes[key].first, _changes[key].last]
        _changes.delete(key)
      when ::Helpdesk::SchemaLessTicket.planned_effort
        _changes[:planned_effort] = [_changes[key].first, (_changes[key].last || ::Enrichment::Constant::NONE)]
        _changes.delete(key)
      when :spam
        if _changes[key].last
          _changes[:mark_spam] = 1
        else
          _changes[:restore] = 'spam'
        end
      when :deleted
        if _changes[key].last
          _changes[:soft_delete] = 1
        else
          _changes[:restore] = 'deleted'

        end
      when :split_ticket_properties
        type = _changes[key][:is_split_ticket] ? 'parent' : 'child'
        _changes[:split] = {
          id: _changes[key][:id],
          name: _changes[key][:name],
          type: type
        }
      when :merge_ticket_properties
        type = _changes[key][:is_target_ticket] ? 'parent' : 'child'
        _changes[:merged] = {
          tickets: _changes[key][:tickets],
          type: type
        }
      when :detached, :attached
        _changes[key][:id] = ::Enrichment::Constant::DONT_CARE_VALUE.to_i if _changes[key][:id].nil?
      when :attached_association, :detached_association
        _changes[key].each do |payload|
          payload[:id] = ::Enrichment::Constant::DONT_CARE_VALUE.to_i if payload[:id].nil?
        end
      when :minor_ticket_properties
        type = 'Minor_Ticket'
        change_type = ( _changes[:operation] == :create.to_s ) ? :attached : :detached
        _changes["#{change_type.to_s}_association".to_sym] ||= []
        if _changes[key].is_a?(Array)
          _changes.update(
            change_type => {
              tickets: _changes[key],
              type: type
            }
          )
        else
          payload = { id: _changes[key][:id], name: _changes[key][:name], human_display_id: _changes[key][:human_display_id], type: type }
          payload[:association_direction] = _changes[:association_direction] if _changes[:association_direction].present?
          _changes.update(
            change_type => payload
          )
          _changes["#{change_type.to_s}_association".to_sym] << payload
          end
      when :major_ticket_properties
        change_type = ( _changes[:operation] == :create.to_s ) ? :attached : :detached
        _changes["#{change_type.to_s}_association".to_sym] ||= []
        payload = { id: _changes[key][:id], name: _changes[key][:name], human_display_id: _changes[key][:human_display_id], type: 'Major_Ticket' }
        payload[:association_direction] = _changes[:association_direction] if _changes[:association_direction].present?
        _changes.update( change_type => payload )
         _changes["#{change_type.to_s}_association".to_sym] << payload
      when :tags_added
        _changes[:tags] ||= {}
        _changes[:tags][:added] = _changes[key]
      when :tags_removed
        _changes[:tags] ||= {}
        _changes[:tags][:removed] = _changes[key]
      when :ticket_type
        _changes[:type_name] = [_changes[key].first, _changes[key].last]
      when :category, :sub_category, :item_category
        old_value = _changes[key].first.nil? ? ::Enrichment::Constant::NONE : _changes[key].first
        value = _changes[key].last.nil? ? ::Enrichment::Constant::NONE : _changes[key].last
        _changes["#{key}_name"] = [old_value, value]
      when :sla_policy_id
         _changes[:sla_policy] ||= {}
        _changes[:sla_policy].merge!({id: _changes[key].last, name: _changes[:sla_policy_name], workspace_id: _changes[:sla_workspace_id]})
      when :business_calendar_id
        _changes[:sla_policy] ||= {}
        _changes[:sla_policy].merge!({bh_id: _changes[key], bh_name: _changes[:business_calendar_name], bh_workspace_id: _changes[:business_calendar_workspace_id]})
      when :due_by
        _changes[key] = [_changes[key].first, _changes[key].last] if !_changes.key?(:boolean_tc03) && _changes[key].first != _changes[key].last
      when :subject
        [_changes[key].first, _changes[key].last]
      when :description
        _changes[:description] = [::Enrichment::Constant::DONT_CARE_VALUE, ::Enrichment::Constant::MODIFIED_FIELD]
      end
    end
    _changes
  end

  def push_bulk_child_tickets_to_central_v2(tickets)
    child_tickets = minor_tickets.where(id: tickets)
    child_ticket_properties = child_tickets.each_with_object([]) do |obj, array|
      array << { id: obj.display_id, name: obj.subject }
    end
    params = collect_properties_v2
    params[:central_changes][:model_changes] = {
      minor_ticket_properties: child_ticket_properties,
      operation: :create
    }
    push_to_central_v2(params)

    child_tickets.each do |child_ticket|
      params = child_ticket.collect_properties_v2
      params[:central_changes][:model_changes] = {
        major_ticket_properties: { id: display_id, name: subject },
        operation: :create
      }
      push_to_central_v2(params)
    end
  end

  #Using this till central_v2_publish is open for ticket model
  #for survey_results polymorphic assoc, ticket_blueprint class is directly invoked
  def central_v2_target
    :ticket
  end

  def trigger_central_changes_v2(_model_changes = {})
    begin
      collect_model_changes_v2
      @central_changes.merge!(_model_changes)
      push_to_central_v2
    rescue => e
      NewRelic::Agent.notice_error(e, {account_id: account_id, ticket_id: self.id})
    end
  end

  def push_unarchived_central_payload
    params = collect_properties_v2
    # handle archived_ticket_destroy payload
    central_params = params.merge(
      central_properties: (params[:central_properties].merge!(is_archived: false)),
      payload_type: 'archived_ticket_destroy',
      central_operation: 'update',
      central_changes: (params[:central_changes].merge!({model_changes: {is_archived: false}}))
    )
    push_to_central_v2(central_params)
  end

  def restore_unarchived_entities
    ticket_update_dependencies
    ticket_update_payload
  end

  def ticket_update_payload
    generate_event_id
    push_to_central_v2
    update_es_index(true)
  end

  def ticket_update_dependencies
    # note_update and requested_item_update
    dependent_models = [:notes, :requested_catalog_items]
    dependent_models << :itil_tasks if Itil::ItTask.search_migration_enabled?
    dependent_models.each do |dependent_model|
      safe_send(dependent_model).find_each(batch_size: 100) do |record|
        next if dependent_model == :notes && record.meta?
        record.generate_event_id
        record.safe_send(:push_to_central_v2)
        record.update_es_index
      end
    end
  end

  def event_info(event_name)
    lifecycle_hash = event_name == :create && resolved_at ? default_lifecycle_properties : @ticket_lifecycle || {}
    { action_in_bhrs: action_in_bhrs? }.merge(lifecycle_hash)
  end

  def default_lifecycle_properties
    {
      action_time_in_bhrs: 0,
      action_time_in_chrs: 0
    }
  end

  def action_in_bhrs?
    return @action_in_bhrs if defined?(@action_in_bhrs)
    @action_in_bhrs = BusinessCalendar.execute(group, self, true) do
      action_occured_in_bhrs?(time_zone_now, group, self)
    end
  end

  def edit_privilege
    !archive_ticket? && User.current.privilege?(:edit_ticket_properties, self)
  end

  private

  def multiselect_central_changes(ms_field, ms_data)
    deleted_ids = ms_data.first - ms_data.last
    choices = ms_field.ticket_picklist_value_from_cache
    old_values = choices.map { |f| f[:value] if f[:display_id].in?(ms_data.first) }.compact
    new_values = choices.map { |f| f[:value] if f[:display_id].in?(ms_data.last) }.compact
    field_hash = { id: ms_field.id, name: ms_field.label, value: [old_values, new_values], deleted_ids: deleted_ids }
    field_hash[:nullified] = true if new_values.blank?
    @central_changes[:custom_fields].push(field_hash)
  end

  def nested_labels
    @nested_fields_label ||= workspace.nested_fields_from_cache.map(&:nested_ticket_fields).flatten.each_with_object({}) do |nf, hash|
      hash[nf.name] = nf.label
    end
  end
  end
end
