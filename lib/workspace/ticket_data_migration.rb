# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class Workspace::TicketDataMigration < Workspace::DataMigration
  private

  def scoper
    disable_optimisations = BaseRedis.get_key('disable_optimisations').to_s.to_bool
    if disable_optimisations
      Account.current.tickets.permissible(User.current)
    else
      preload_associations = [:ticket_states, :post_incident_report, :ticket_responders,
                              :ticket_additional_data, :multi_select_values,
                              :ticket_status, :requester, :integrated_resources,
                              { account: :collab_settings },
                              :workspace,
                              :group, { schema_less_ticket: { sla_policy: :sla_details } },
                              itil_ticket: :requested_for_user,
                              flexifield: :flexifield_def
      ]
      # Following associations are skipped due to high volume
      # :cmdb_impacted_services, :time_sheets, department_users, flexifield_def_entries
      # :tag_uses, :approvals, :non_filterable_data , :resolution_notes
      Account.current.tickets.permissible(User.current).preload(preload_associations)
    end
  end

  def load_from_cache(ticket)
    ticket.ws_migration_cache = @ws_migration_cache
  end

  def set_to_cache
    @ws_migration_cache = {}
    @ws_migration_cache[:ams_config] = ::Ams.account_config
    @ws_migration_cache[:default_sla_policy] = @target_workspace.sla_policies.includes(:sla_details).ticket_default
  end

  def query_conditions
    @where_conditions ||= begin
                            @index_filter = Account.current.ticket_filters.new(Helpdesk::Filters::CustomTicketFilter::MODEL_NAME).deserialize_from_params({data_hash: migration_params[:filter]})
                            sql_conditions = @index_filter.sql_conditions
                            add_triggered_date_condition(sql_conditions)
                            sql_conditions
                          end
  end

  def add_triggered_date_condition(sql_conditions)
    sql_conditions[0].concat('and helpdesk_tickets.updated_at <= ?')
    sql_conditions.push(Time.zone.parse(migration_params[:triggered_at]))
  end

  def joins
    @index_filter.get_joins(query_conditions)
  end

  def move_entity(ticket, attributes, callback = true)
    before_human_id = nil
    ActiveRecord::Base.transaction do
      custom_fields = matching_field_data(ticket)
      attributes[:custom_field] = custom_fields if custom_fields.present?
      before_human_id = ticket.human_display_id
      ticket.migrate(attributes, callback, true)
      Rails.logger.info "[WS_Mig]:: ticket update params a: #{Account.current.id}, #{ticket.id}, #{attributes.to_json}"
      move_service_requests(ticket, callback) if ticket.service_request?
    end
    transaction_callbacks(ticket) unless callback
    [before_human_id, I18n.t('tools_migration.status.success'), '']
  end
  
  def transaction_callbacks(ticket)
    #added this begin rescue as failure in this place should not fail entire migration. because transaction is completed
    begin
      ticket.final_transaction_callback
      ticket.requested_catalog_items.each do |requested_item|
        requested_item.final_transaction_callback
      end
    rescue => e
      Rails.logger.error "[WS_Mig]:: a: #{Account.current.id}, tkt: #{ticket.display_id} Is not successful with post transaction callbacks , Trace: #{e.backtrace.join("\n")} "
    end
  end

  def prepare_for_move(ticket)
    errors = []
    errors << I18n.t('tools_migration.major_incident_not_supported') and return [{}, errors] if ticket.major_incident? && non_it_target_ws?
    attributes = {workspace_id: target_workspace.display_id}
    target_group = nil
    if ticket.group_id.present?
      target_group = find_matching_group(ticket, errors)
      attributes[:group_id] = target_group.id if target_group.present?
      Account.current.features_included?(:oncall_scheduling) && ticket_has_oncall_group?(ticket, errors)
    end
    if ticket.responder.present?
      responder_id = get_agent_id(ticket, target_group, errors)
      attributes[:responder_id] = responder_id if responder_id.present?
    end

    validate_service_items(ticket, errors) if ticket.service_request?
    [attributes, errors]
  end

  def validate_service_items(ticket, errors)
    source_items = service_requests(ticket).map(&:item)
    target_items_api_name_hash = construct_api_name_hash(source_items)
    target_items_name_hash = construct_name_hash(source_items)
    missing_items = source_items.reject do |source_item|
      target_sr_item(source_item, target_items_api_name_hash, target_items_name_hash).present?
    end.map(&:name)
    errors << I18n.t('tools_migration.sr_not_exist', sr_item_names: missing_items.join(','), workspace: target_workspace.name) if missing_items.present?
  end

  def construct_api_name_hash(source_items)
    all_target_items.where(api_name: source_items.pluck(:api_name)).index_by(&:api_name)
  end

  def construct_name_hash(source_items)
    all_target_items.where(name: source_items.pluck(:name)).group_by { |item| item.name }.transform_values { |items| items.index_by { |item| item.category.name } }
  end

  def target_api_match(target_items_api_hash, source_item)
    target_item = target_items_api_hash[source_item.api_name]
    (target_item && loaner_match?(source_item, target_item)) ? target_item : nil
  end

  def target_name_match(target_items_name_hash, source_item)
    target_items = target_items_name_hash[source_item.name]
    return nil unless target_items
    target_item = (target_items.count > 1) ? target_items[source_item.category.name] : target_items.values.first
    (target_item && loaner_match?(source_item, target_item)) ? target_item : nil
  end

  def all_target_items
    target_workspace.catalog_items.active.includes(:category)
  end

  def loaner_match?(source_item, target_item)
    source_item.loaned? == target_item.loaned?
  end

  def get_agent_id(ticket, target_group, errors)
    is_ticket_resolved = ::Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.include?(ticket.status)
    unless is_ticket_resolved || ticket.responder.deactivated_user? || ticket.responder.workspace_ids.include?(target_workspace.display_id)
      errors << I18n.t('tools_migration.agent_not_exist.workspace', agent_name: ticket.responder.name, workspace: target_workspace.name)
      return
    end
    if !is_ticket_resolved && target_group.present? && !ticket.responder.deactivated_user? && !agent_group_member?(ticket.responder.id, target_group.id)
      errors << I18n.t('tools_migration.agent_not_exist.member_of', agent_name: ticket.responder.name, group_name: target_group.name, workspace: target_workspace.name)
      return
    end
    ticket.responder.id
  end

  def ticket_has_oncall_group?(ticket, errors)
    is_ticket_resolved = ::Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.include?(ticket.status)
    @ocs_group ||= Account.current.groups_from_cache.select { |group| group.ocs_schedule_id.present? }
    if !is_ticket_resolved && (@ocs_group.any? { |group| group.id == ticket.group_id } ||
      Helpdesk::TicketResponder.where(ticket_id: ticket.id).exists?)
      errors << I18n.t('tools_migration.ticket.oncall_group_error')
    end
  end

  def target_ws_fields
    @target_ws_fields ||= target_workspace.all_ticket_custom_fields
  end

  def field_type(field_obj)
    field_obj.flexifield_def_entry&.flexifield_coltype || field_obj.field_type
  end

  def service_requests(ticket)
    ticket.requested_catalog_items.joins(:item).includes(item: [:category]).where('catalog_items.deleted = false')
  end

  def move_service_requests(ticket, callback = true)
    requested_items = service_requests(ticket).to_a
    target_items_api_name_hash = construct_api_name_hash(requested_items.map(&:item))
    target_items_name_hash = construct_name_hash(requested_items.map(&:item))
    requested_items.each do |req|
      source_item = req.item
      target_item = target_sr_item(source_item, target_items_api_name_hash, target_items_name_hash)
      # to handle edge case for changes in items after prepared for migration
      if target_item.blank?
        Rails.logger.error "[WS_Mig]:: a: #{Account.current.id}, tkt: #{ticket.display_id}, item: #{source_item.name} is not present, req item #{req.id}"
        raise "Service Item #{source_item.name} does not exist in the #{target_workspace.name} workspace"
      end
      move_service_request(req, source_item, target_item, callback)
    end
  end

  def move_service_request(req, source_item, target_item, callback = true)
    target_fields_api = fetch_item_fields_api(target_item)
    target_fields_label = fetch_item_fields_label(target_item)
    custom_fields = req.custom_fields_hash(strip_id: false, raw_lookup: true)
    custom_field_params = {}
    fetch_item_fields_label(source_item).each do |_s_label, s_field|
      target_field = find_matching_field(s_field, target_fields_api, target_fields_label)
      if target_field.nil?
        Rails.logger.warn "[WS_Mig]:: a: #{Account.current.id}, r: #{req.id}, #{source_item.name}'s field #{s_field.label} is not present in target item"
        next
      end
      should_update = custom_field_params[target_field.name].blank? ? true : s_field.api_name == target_field.api_name
      custom_field_params[target_field.name] = custom_fields[s_field.name] if should_update
    end
    ParamsHelper.convert_values_to_ids(target_item, custom_field_params)
    attributes = {requested_item_value_attributes: custom_field_params, item_id: target_item.id}
    Rails.logger.info "[WS_Mig]:: requested item update params a: #{Account.current.id}, r: #{req.id}, #{attributes.to_json}"
    req.migrate(attributes, callback)
  end

  def fetch_item_fields_label(item)
    item.agent_fields.each_with_object({}) do |f, f_hash|
      f_hash[f.label] = f
      f.nested_fields.each { |nf| f_hash[nf.label] = nf } if f.field_type == 'nested_field'
      f.sec_fields_with_content_fields.each { |sf| f_hash[sf.label] = sf } if f.has_section?
    end
  end

  def fetch_item_fields_api(item)
    item.agent_fields.each_with_object({}) do |f, f_hash|
      f_hash[f.api_name] = f
      f.nested_fields.each { |nf| f_hash[nf.api_name] = nf } if f.field_type == 'nested_field'
      f.sec_fields_with_content_fields.each { |sf| f_hash[sf.api_name] = sf } if f.has_section?
    end
  end

  def target_sr_item(source_item, target_items_api_name_hash, target_items_name_hash)
    target_api_match(target_items_api_name_hash, source_item) || target_name_match(target_items_name_hash, source_item)
  end

  def matching_field_data(ticket)
    custom_fields = {}
    custom_field_values = ticket.custom_field
    target_fields_by_api_name = target_ws_fields.index_by(&:api_name)
    target_fields_by_label = target_ws_fields.index_by(&:label)
    ticket.workspace.all_ticket_custom_fields.each do |s_field|
      next if custom_field_values[s_field.name].blank?
      value = custom_field_values[s_field.name]
      t_field = find_matching_field(s_field, target_fields_by_api_name, target_fields_by_label)
      if t_field.blank?
        Rails.logger.warn "[WS_Mig]:: a: #{Account.current.id}, #{s_field.label} is missing in #{target_workspace.name}, old val:: #{get_field_value(s_field, value)}"
        next
      end
      should_update = custom_fields[t_field.name].blank? ? true : s_field.api_name == t_field.api_name
      custom_fields[t_field.name] = get_field_value(s_field, value) if should_update
    end
    custom_fields
  end

  def find_matching_field(source_field, target_fields_api, target_fields_label)
    target_api_field = target_fields_api[source_field.api_name]
    return target_api_field if target_api_field && field_type_and_date_match?(source_field, target_api_field)
    target_label_field = target_fields_label[source_field.label]
    (target_label_field && field_type_and_date_match?(source_field, target_label_field)) ? target_label_field : nil
  end

  def field_type_and_date_match?(source_field, target_field)
    target_field.field_type == source_field.field_type && source_field.try(:date_only?) == target_field.try(:date_only?)
  end

  def get_field_value(field, value)
    case field.field_type
    when 'custom_multi_select_dropdown'
      value.map { |v| v[:text] }
    when 'custom_multi_lookup'
      value.map { |v| v[:value] }
    when 'custom_lookup'
      value[:value]
    else
      value
    end
  end

  def non_it_target_ws?
    return @is_non_it_ws unless @is_non_it_ws.nil?
    @is_non_it_ws = (target_workspace.template_type != Workspace::TEMPLATE_TYPE[:it]) || !target_workspace.major_incident_enabled?
  end

  def csv_headers
    [I18n.t('ticket_fields.form_fields.ticket_id'), I18n.t('tools_migration.headers.status'), I18n.t('tools_migration.headers.reason_for_failure')]
  end

  def mismatch_csv_headers
    [I18n.t('tools_migration.csv.update_type'), I18n.t('tools_migration.csv.primary_workspace_entity'), I18n.t('tools_migration.csv.name_in_primary_workspace'), I18n.t('tools_migration.csv.name_in_target_workspace')]
  end

  def additional_csv_strings
    res = JSON.parse(validate_response.to_json)
    return [] if res.blank? || res['ticket_fields_diff'].blank? && res['service_item_diff'].blank?
    mismatch_csv_string = generate_csv(mismatch_csv_headers, :move_mismatch_data)
    [[mismatch_csv_string, 'mismatch_fields']]
  end

  def move_mismatch_data(csv)
    begin
      if DataMigrationStatus.fetch&.stopped
        Rails.logger.info "[WS_Mig]:: Data movement stopped for acc: #{Account.current.id}, t: #{total_count} m: #{success_count}, f: #{failed_count}"
        return
      end
      valid_response = validate_response.to_json
      data = JSON.parse(valid_response)
      mismatch_ticket_fields = data['ticket_fields_diff'] || []
      mismatch_service_item = data['service_item_diff'] || []
      ticket_field_labels(mismatch_ticket_fields, csv, I18n.t('tools_migration.csv.ticket_field_label'))
      service_item_names(mismatch_service_item, csv, I18n.t('tools_migration.csv.service_item_name'))
      service_item_field_labels(mismatch_service_item, csv, I18n.t('tools_migration.csv.service_item_field_label'))
    rescue StandardError => ex
      Rails.logger.error "[WS_Mig]:: Error occurred during data movement: #{ex.message}"
    end
  end

  def ticket_field_labels(data, csv, header)
    data.each_with_index do |item, index|
      next unless item["old_name"] && item["new_name"]
      csv << [index.zero? ? header : "", I18n.t('tools_migration.csv.ticket_field'), item["old_name"], item["new_name"]]
    end
  end

  def service_item_names(data, csv, header)
    data.each_with_index do |item, index|
      next unless item["old_name"] && item["new_name"]
      csv << [index.zero? ? header : "", "#{item["old_name"]} (Category = #{item["category_name"]})", item["old_name"], item["new_name"]]
    end
  end

  def service_item_field_labels(data, csv, header)
    data.each_with_index do |item, index|
      next unless item["field_diff"]&.any?
      item["field_diff"].each_with_index do |field, fields_index|
        next unless field["old_name"] && field["new_name"]
        csv << [(index.zero? && fields_index.zero?) ? header : "", "#{item["old_name"]} (Category = #{item["category_name"]})", field["old_name"], field["new_name"]]
      end
    end
  end
end
