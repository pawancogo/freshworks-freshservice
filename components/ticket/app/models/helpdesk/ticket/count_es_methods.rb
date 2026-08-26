class Helpdesk::Ticket
  module CountEsMethods
    extend ActiveSupport::Concern

  TICKET_INDEXED_FIELDS = [
      :created_at, :account_id, :deleted, :due_by, :group_id, :updated_at, :subject,
      :impact, :priority, :requester_id, :responder_id, :source, :spam, :status, :urgency, :frDueBy]

  def count_fields_updated?
    (@model_changes.try(:keys) & count_es_columns).try(:any?)
  end

  def to_search_count_es_json
    ::Ticket::TicketBlueprint.render_as_hash(self, view: :ticket_search_count).merge(count_custom_fields).to_json
  end

  def count_es_columns
    @@count_es_columns ||= [:tags_added, :tags_removed, :category, :sub_category, :item_category, :ticket_type, :multi_select_changes,
                           ::TicketConstants::DEPARTMENT_ID_COLUMN, ::Helpdesk::SchemaLessTicket.survey_rating_column, :additional_data_changes]
                           .concat(TICKET_INDEXED_FIELDS).concat(count_custom_columns)
  end

  def count_custom_columns
    @@count_es_ffs_columns ||= ::Flexifield.column_names.map { |v| v.to_sym if v =~ /^ffs/ or v =~ /^ff_date/ or v =~ /^ff_boolean/ or v =~ /^ff_int/ or v =~ /^ff_decimal/ }.compact
  end

  def count_global_custom_columns
    @@count_global_custom_columns ||= ::Import::CustomField::GLOBAL_FIELD_COLUMNS.slice(:custom_date, :custom_checkbox, :custom_dropdown, :custom_number, :custom_decimal).values.flatten.uniq
  end

  def count_custom_fields
    count_fields = flexifield.as_json(root: false, only: count_custom_columns).merge(ticket_count_doc_ms_fields)
    return count_fields if ticket_additional_data.blank?
    count_fields.merge!(ticket_additional_data.as_json(root: false, only: count_global_custom_columns))
    (1..::Import::CustomField::GLOBAL_FIELD_LIMITS[:custom_number]).each do |n|
      count_fields["gf_int#{"%02d" % n}"] = count_fields.delete("gf_int_#{"%02d" % n}")
    end
    (1..::Import::CustomField::GLOBAL_FIELD_LIMITS[:custom_decimal]).each do |n|
      count_fields["gf_decimal#{"%02d" % n}"] = count_fields.delete("gf_decimal_#{"%02d" % n}")
    end
    count_fields
  end

  # Used for central - IRIS Auto-refresh notifications
  def ticket_association_fields
    ::Ticket::TicketBlueprint.render_as_hash(self, view: :association_iris_fields)
  end

  def requester_vip
    requester.vip_user
  end

  def asset_details
    @asset_details ||= begin
      native_itam_asset_details
    end
  end

  def impacted_services_details
    @impacted_services_details ||= begin
      native_itam_impacted_service_details
    end
  end

  def config_item_details
    @config_item_details ||= ::Itam::Cmdb::AssociatedInventoryAndServicesCentralFieldsService.new(id, :ticket, loaner_service_request?).call
  end

  def software_details
    @software_details ||= begin
      details = { ids: [], type_ids: [], managed_by: [] }
      applications.each do |app|
        details[:ids] << app.id
        details[:type_ids] << app.application_type
        details[:managed_by] << app.user_id if app.user_id.present?
      end
      details
    end
  end

  def lookup_field_values_hash
    ::Helpdesk::TicketAdditionalData.column_names.map { |v| v if v =~ /^lf_bigint/ or v =~ /^gf_lf_bigint/ }.compact.each_with_object({}) do |column_name, hsh|
      modified_column_name = column_name.gsub('bigint', 'string').to_sym
      hsh[modified_column_name] = multi_select_hash[:lookup_hash][modified_column_name]
    end
  end

  private

  def default_config_items_hash
    { ids: [], type_ids: [], managed_by: [], managed_by_groups: [] }
  end

  def native_itam_asset_details
    return default_config_items_hash if Account.current.itam_powered_from_device42?
    item_types = [config_items]
    item_types << loaned_assets if loaner_service_request?
    cmdb_config_items_hash(item_types)
  end

  def native_itam_impacted_service_details
    return default_config_items_hash if Account.current.itam_powered_from_device42?
    services = cmdb_impacted_services.includes(:item).map(&:item)
    cmdb_config_items_hash([services])
  end

  def ticket_count_doc_ms_fields
    ms_hash = {}
    begin
      RequestStore.store[:search_results] = true # to send unassigned values in lookup fields
      ms_hash[:custom_multi_select_dropdown_with_tags] = multi_select_hash[:ids]
      ms_hash[:custom_multi_select_dropdowns] = multi_select_hash[:values]
      ms_hash[:custom_multi_select_dropdown_fieldids] = multi_select_hash[:filled_field_ids]
      ms_hash.merge!(lookup_field_values_hash)
    ensure
      RequestStore.store[:search_results] = nil
    end
    ms_hash
  end

  # item_types example. [config_items, loaned_assets]
  def cmdb_config_items_hash(item_types = [])
    details = default_config_items_hash
    item_types.each do |item_objects|
      item_objects.each do |item|
        details[:ids] << item.id
        details[:type_ids] << item.ci_type_id
        details[:managed_by] << item.agent_id if item.agent_id.present?
        details[:managed_by_groups] << item.group_id if item.group_id.present?
      end
    end
    details
  end
  end
end 
