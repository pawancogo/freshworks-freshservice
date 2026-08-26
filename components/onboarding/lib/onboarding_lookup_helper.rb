# frozen_string_literal: true
module OnboardingLookupHelper
  include LookupFields::Constants
  include Offboarding::Constants
  include Itil::BusinessObject::LegoUtil

  def preload_lookup_fields(requests)
    fields_cache = build_fields_cache(requests)
    requests.each do |request|
      set_lookup_attribute_accesor(request, fields_cache)
    end
  end

  def preload_active_child_tickets_data(requests)
    OnboardingRequest.joins(:child_tickets).where(id: request_ids(requests)).where(active_filter_condition).group(:ticket_id).count
  end

  def preload_closed_child_tickets_data(requests)
    OnboardingRequest.joins(:child_tickets).where(id: request_ids(requests)).where(closed_filter_condition).group(:ticket_id).count
  end

  private

  def set_lookup_attribute_accesor(request, fields_cache)
    lookup_hash = {}
    request.class.send(:attr_accessor, 'lookup_attribute')
    Account.current.employee_onboarding_form.active_actor_ids.each do |actor_id|
      field_data = request.stakeholder_actor_data(actor_id)&.field_data
      next if field_data.nil?
      field_data = flattened_field_data(field_data)
      build_lookup_hash(fields_cache, field_data, actor_id, lookup_hash)
    end
    request.public_send("lookup_attribute=", lookup_hash)
  end

  def build_lookup_hash(fields_cache, field_data, actor_id, lookup_hash)
    active_fields = Account.current.employee_onboarding_form.actor_form(actor_id)&.active_fields
    return if active_fields.blank?

    active_fields_flattened = active_fields.flat_map { |x| [x, x.fields].compact }.flatten

    active_fields_flattened.each do |field|
      next unless DATA_SOURCES_KEYS.include?(field.data_source) || field.data_source.to_s.starts_with?("bo_")
      referenced_fields = field_data.select { |r| r["id"].eql?(field.id) }.reject(&:empty?)
      field_value = referenced_fields.map { |field| field["value"] }.flatten.compact.uniq
      accessor_value = build_accessor_value(field, field_value, fields_cache)
      next if accessor_value.nil?
      lookup_hash[field.name] = accessor_value
    end
    lookup_hash
  end

  def build_accessor_value(field, field_value, fields_cache)
    accessor_value = []
    field_value = field_value.map(&:to_s).reject(&:empty?).map(&:to_i) # converting the field_value to string to cover the public api cases
    return nil if field_value.blank?
    field_value.each do |value|
      accessor_value << fields_cache[field.name][value]
    end
    accessor_value
  end

  def build_fields_cache(requests)
    fields_cache = {}
    Account.current.employee_onboarding_form.active_actor_ids.each do |actor_id|
      Account.current.employee_onboarding_form.actor_form(actor_id)&.active_fields.each do |field|
        build_field_cache(requests, field, actor_id, fields_cache)
        next if field.fields.blank?

        field.fields.each do |field|
          build_field_cache(requests, field, actor_id, fields_cache)
        end
      end
    end
    fields_cache
  end

  def build_field_cache(requests, field, actor_id, fields_cache)
    return unless DATA_SOURCES_KEYS.include?(field.data_source) || field.data_source.to_s.starts_with?("bo_")

    referenced_ids = build_referenced_ids(requests, field, actor_id)
    return if referenced_ids.blank?

    construct_individual_field_cache(field, referenced_ids, fields_cache)
  end

  def build_referenced_ids(requests, field, actor_id)
    referenced_fields = requests.map do |request|
      stakeholder_data = request.stakeholder_actor_data(actor_id)
      next if stakeholder_data.blank?
      stakeholder_data_flattened = flattened_field_data(stakeholder_data.field_data)
      stakeholder_data_flattened.select { |r| r["id"].eql?(field.id) }
    end.compact.uniq.reject(&:empty?)
    referenced_fields.map { |field| field.first["value"] }.flatten.compact.uniq
  end

  def construct_individual_field_cache(field, referenced_ids, fields_cache)
    unless field.data_source.to_s.starts_with?("bo_")
      table_mapping = ACCOUNT_ASSOCIATIONS_BY_KEY[field.data_source]
      fields_cache[field.name] = Account.current.public_send(table_mapping).where(id: referenced_ids.map(&:to_i)).index_by(&:id) || {}
    else
      bo_id = bo_id_from_datasource(field.data_source)
      lego_entity = load_bo(bo_id)
      return fields_cache[field.name] = {} unless lego_entity
      identity_field = fetch_entity_id_field(lego_entity)&.to_sym
      response = fetch_multiple_lego_records(lego_entity.id, referenced_ids.map(&:to_s).reject(&:empty?).map(&:to_i).uniq)
      lego_value = {}
      response.data.each do |record|
        lego_value[record.data[:bo_display_id]] = {id: record.data[:bo_display_id], value: record.data[identity_field]}
      end
      fields_cache[field.name] = lego_value
    end
    fields_cache
  end

  def bo_id_from_datasource(data_source)
    data_source.to_s.split('_').last
  end

  def closed_filter_condition
    { helpdesk_tickets: { status: ticket_statuses, workspace_id: workspace_ids } }
  end

  def active_filter_condition
    { helpdesk_tickets: { workspace_id: workspace_ids } }
  end

  def request_ids(requests)
    requests.map(&:id)
  end

  def workspace_ids
    Account.current.workspaces_from_cache_by_display_ids.keys
  end

  def ticket_statuses
    Ticket::TicketField::TicketStatus::RESOLVED_STATUSES
  end

  def flattened_field_data(field_data)
    field_data.flat_map { |x| [x, x['options_meta']].compact }.flatten
  end
end
