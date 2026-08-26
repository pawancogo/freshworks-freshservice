# frozen_string_literal: true

module Itil::BusinessObject::LegoUtil
  include Itil::BusinessObject::BoConstants
  include Cmdb::CmdbConstants
  include Itil::BusinessObject::DateTimeHelper

  def create_lego_entity(entity_params, append_meta_fields = true, **options)
    newrelic_begin_rescue do
      meta_fields = META_FIELDS.clone
      entity_params[:fields] = [] if entity_params[:fields].nil?
      entity_params[:fields] |= meta_fields if append_meta_fields
      entity_params = set_create_params(entity_params, **options)
      lego_entity = Lego::LegoEntity.new(entity_params)
      return lego_entity if lego_entity.save
      Rails.logger.error "Lego validation failed- #{lego_entity&.errors&.inspect}"
    end
    false
  end

  def update_lego_entity(lego_entity_id, entity_params, **options)
    newrelic_begin_rescue do
      lego_entity = options[:updated_lego_entity] || load_entity(lego_entity_id)
      lego_entity.title = entity_params[:title] if entity_params[:title]
      lego_entity.description = entity_params[:description] if entity_params[:description]
      lego_entity.fields = new_fields_name(entity_params[:fields]) if entity_params[:fields]
      if entity_params.dig(:form_options, :fs_identity_fields).present?
        lego_entity.form_options = lego_entity.form_options.merge!((entity_params.dig(:form_options) || {}).stringify_keys)
      else
        lego_entity.form_options.delete('fs_identity_fields')
        lego_entity.form_options = lego_entity.form_options
      end
      return_val = lego_entity.save
      return lego_entity if return_val
    end
    false
  end

  def delete_lego_entity(lego_entity_id)
    newrelic_begin_rescue do
      Lego::LegoEntity.delete(lego_entity_id)
      remove_record_display_id(lego_entity_id)
    end
    false
  end

  def add_lego_record(lego_entity_id, record_params, update_meta = true)
    newrelic_begin_rescue do
      public_api = record_params.delete(:bo_public_api)
      record_params.each { |key, val| record_params[key] = RailsFullSanitizer.sanitize(val) if val.is_a?(String) }
      if update_meta
        record_params[:bo_created_by] = record_params[:bo_updated_by] = current_user.id.to_s
        record_params[:bo_created_at] = record_params[:bo_updated_at] = time_now
      end
      record_params[:bo_display_id] = new_display_id(lego_entity_id)
      convert_to_utc_time(record_params, load_entity(lego_entity_id)) unless convertable_record?(public_api)
      lego_record = Lego::LegoRecord.new({ entity_id: lego_entity_id, data: record_params })
      return_val = lego_record.save
      return lego_record if return_val
      return lego_record.errors.messages unless return_val
    end
    false
  end

  def update_lego_record(lego_entity_id, record_id, record_params)
    newrelic_begin_rescue do
      public_api = record_params.delete(:bo_public_api)
      lego_record = record_id.present? ? load_record(record_id, lego_entity_id) : load_record_by_display_id(lego_entity_id, record_params[:bo_display_id])
      return false unless lego_record
      record_params[:bo_updated_by] = current_user.id.to_s
      record_params[:bo_updated_at] = time_now
      record_params[:bo_created_at] = lego_record.data[:bo_created_at]
      record_params[:bo_created_by] = lego_record.data[:bo_created_by]
      record_params[:bo_display_id] = lego_record.data[:bo_display_id]
      lego_entity = load_entity(lego_entity_id)
      identity_field_value = update_association_es?(lego_entity) ? lego_record.data[lego_entity.form_options['fs_identity_fields'].to_sym] : nil
      convert_to_utc_time(record_params, lego_entity) unless convertable_record?(public_api)
      lego_record.data = record_params
      return_val = lego_record.save
      convert_to_user_time(lego_record.data, lego_entity) unless public_api
      update_association_es(lego_record, lego_entity) if update_association_es?(lego_entity) && !identity_field_value.eql?(lego_record.data[lego_entity.form_options['fs_identity_fields'].to_sym])
      return lego_record if return_val
      return lego_record.errors.messages unless return_val
    end
    false
  end

  def update_association_es?(lego_entity)
    lego_entity.form_options.dig('fs_identity_fields').present?
  end

  def delete_lego_records(lego_entity_id, record_ids)
    newrelic_begin_rescue do
      record_ids.each do |record_id|
        Lego::LegoRecord.delete(lego_entity_id, record_id)
      end
      return true
    end
    false
  end

  def nullify_lookup_fields(bo_id)
    item_column_id_mapping = LookupFieldMapping.where({bo_id: bo_id, account_id: Account.current.id}).pluck(:item_id, :column_id).each_with_object({}) do |rec, obj|
      obj[rec[0]] ||= []
      obj[rec[0]] << "lf_bigint_#{format('%02d', rec[1])}"
    end if bo_id.present?
    SidekiqWorker.enqueue(NullifyCustomFields::CatalogBoLookup, item_column_id_mapping: item_column_id_mapping) if item_column_id_mapping.present?
  end

  def load_entity(lego_entity_id)
    newrelic_begin_rescue do
      lego_entity = Lego::LegoEntity.find(lego_entity_id)
      return lego_entity
    end
    false
  end

  def load_bo(bo_id)
    business_object = Account.current.business_objects.find_by(id: bo_id)
    return nil unless business_object.present?
    load_entity(business_object.lego_entity_id)
  end

  def load_record(record_id, lego_entity_id)
    newrelic_begin_rescue do
      lego_record = Lego::LegoRecord.find(record_id, lego_entity_id)
      return lego_record
    end
    false
  end

  def load_record_by_display_id(lego_entity_id, display_id)
    return false if lego_entity_id.nil? || display_id.nil?
    newrelic_begin_rescue do
      records = Lego::LegoRecord.where(lego_entity_id, { bo_display_id: display_id })
      records.data.first
    end
  end

  def load_record_by_identity_field_value(lego_entity, identity_field_value)
    return false if lego_entity.nil? || identity_field_value.nil?
    newrelic_begin_rescue do
      field_name = lego_entity.form_options['fs_identity_fields'].to_sym
      records = Lego::LegoRecord.where(lego_entity.id, { "#{field_name}" => identity_field_value })
      records.data.first
    end
  end

  def load_records_by_lego_display_id(lego_entity_id, lego_display_ids, display_fields)
    if RequestStore.store[:retry_lego_calls]
      ur = ::Utils::Retry
      ctx = ur.try_with_backoff!(
        calc_next_wait: ur::BACKOFF_DECORRELATED_JITTER.call(),
        retry_condition: ur::RETRY_ON_EXCEPTION_LIST.call(exceptions: Lego::Errors::ServiceUnavailableOrDownError)
      ) do |_c|
        Lego::LegoRecord.bulk(lego_entity_id, { display_ids: lego_display_ids, display_fields: display_fields })
      end
      ctx[:result]
    else
      newrelic_begin_rescue do
        Lego::LegoRecord.bulk(lego_entity_id, { display_ids: lego_display_ids, display_fields: display_fields })
      end
    end
  end

  def fetch_multiple_lego_records(lego_entity_id, record_display_ids, page_size: nil)
    newrelic_begin_rescue do
      filter = { bo_display_id: record_display_ids }
      optional_params = {}
      optional_params[:page_size] = page_size if page_size && page_size.to_i > 0
      Lego::LegoRecord.where(lego_entity_id, filter, optional_params)
    end
  end

  def fetch_lego_records_by_cond(lego_entity_id, condition)
    newrelic_begin_rescue do
      Lego::LegoRecord.where(lego_entity_id, condition)
    end
  end

  def search_lego_records_by_cond(lego_entity_id, condition, search_term, lego_entity_data, next_page_link = nil)
    newrelic_begin_rescue do
      id_field = fetch_entity_id_field(lego_entity_data)
      query_string = "\"#{condition.to_json}\""
      query_link_params = {}
      if next_page_link
        begin
          url = Addressable::URI.parse(next_page_link)
          query_link_params['page'] = url.query_values['page']
          query_link_params['page_size'] = url.query_values['page_size']
        rescue URI::InvalidURIError => e
          raise InvalidUrlError, "#{e.message} - Invalid URL:#{url} "
        end
      end
      query_hash = condition.present? ? {'search_field':[id_field], 'query': query_string} : {'search_field':[id_field]}
      Lego::LegoRecord.search(lego_entity_id, search_term, query_hash, query_link_params)
    end
  end

  def fetch_entity_id_field(lego_entity)
    lego_entity.form_options['fs_identity_fields'].to_s
  end

  def fetch_paginated_lego_records(lego_entity_id, next_page_link = nil, filter = {})
    newrelic_begin_rescue do
      public_api = filter.delete(:bo_public_api)
      if next_page_link
        Rails.logger.info(
          'Lego::LegoRecord.fetch_records' +
          " ----- entity_id: #{lego_entity_id}" +
          " ----- next_page_link: #{next_page_link}"
        )
        all_records = Lego::LegoRecord.fetch_records(lego_entity_id, next_page_link)
      else
        optional_params = {
          sort_field: filter.delete(:sort_field) || 'bo_updated_at',
          sort_order: filter.delete(:sort_order) || 'DESC'
        }
        filter[:page_size] = filter[:page_size] || RECORD_PAGE_COUNT
        Rails.logger.info(
          'Lego::LegoRecord.where' +
          " ----- entity_id: #{lego_entity_id}" +
          " ----- filter: #{filter}" +
          " ----- optional_params: #{optional_params}"
        )
        all_records = Lego::LegoRecord.where(lego_entity_id, filter, optional_params)
      end
      Rails.logger.info("Lego::LegoRecord.where/Lego::LegoRecord.fetch_records response: #{all_records.inspect}")
      convert_records_to_user_time(all_records, load_entity(lego_entity_id)) unless convertable_record?(public_api)
      return all_records
    end
    false
  end

  def fetch_lego_records_count(lego_entity_id)
    Rails.logger.info("Lego::LegoRecord.count ----- entity_id: #{lego_entity_id}")
    count_resp = Lego::LegoRecord.count(lego_entity_id)
    Rails.logger.info("Lego::LegoRecord.count response: #{count_resp.inspect}")
    count_resp[:count]
  end

  def delete_record_by_display_id(lego_entity_id, display_id)
    lego_record = Lego::LegoRecord.where(lego_entity_id, { bo_display_id: display_id })
    lego_record.data[0].delete
  end

  def source_name(source_id, field_type)
    return custom_itam_lookup_source(source_id) if custom_itam_lookup_source?(source_id)
    return nil unless source_id.present? && field_type.present?
    source_name = (FIELD_OPTIONS_FIELD_TYPE[:auto_complete] == field_type.to_i) ? LOOKUP_NAME_BY_ID[source_id.to_i] : DD_SOURCE_NAME_BY_ID[source_id.to_i]
    source_name.to_s
  end

  def custom_itam_lookup_source?(source_id)
    Itil::BusinessObject::BoConstants::CUSTOM_LOOKUP_SOURCE_FOR_ITAM.value?(source_id.to_i)
  end

  def custom_itam_lookup_source(source_id)
    Itil::BusinessObject::BoConstants::CUSTOM_LOOKUP_SOURCE_FOR_ITAM.key(source_id.to_i).to_s
  end

  def list_asset_fields(include_cf = false)
    fields = [{id: 'id', label: 'Asset ID', name: 'display_id', choices: []}.merge!(ASSET_DEFAULT_FIELDS[:id])]
    CI_DEFAULT_FIELDS.each do |_name, asset_field|
      asset_field_name = asset_field[:column_name].to_sym
      next if asset_field_name == :assigned_on
      fields << {id: asset_field_name, label: asset_field[:label], name: asset_field_name, choices: list_asset_choice(asset_field_name)}.merge!(ASSET_DEFAULT_FIELDS[asset_field_name])
    end
    fields << { id: :source_account_id, label: I18n.t('admin.workflow.asset_source_account_id'), name: :source_account_id, choices: list_asset_choice('') }.merge!(ASSET_DEFAULT_FIELDS[:source_account_id]) if Account.current.itam_deprecated_cloud_actions?
    fields << { id: :custom_fields, label: I18n.t('admin.workflow.asset_type_fields'), name: :custom_fields, choices: list_asset_choice('type_fields')}.merge!(ASSET_DEFAULT_FIELDS[:custom_fields]) if include_cf
    fields
  end

  def convertable_record?(public_api)
    public_api || Thread.current[:sandbox_data_migration] || Thread.current[:account_clone]
  end

  def convert_to_utc_time(record, lego_entity)
    fields_by_type(lego_entity, 'DATE_TIME').each { |field| record[field.name.to_sym] = to_utc_time(record[field.name.to_sym], LEGO_DATE_TIME_FORMAT) }
  end

  def convert_records_to_user_time(records, lego_entity)
    record_data = records.data.map { |record| record.data }
    record_data.each do |record|
      convert_to_user_time(record, lego_entity)
    end
  end

  def convert_to_user_time(record, lego_entity)
    fields_by_type(lego_entity, 'DATE_TIME').each { |field| record[field.name.to_sym] = to_user_time(record[field.name.to_sym], '%Y-%m-%dT%H:%M:%S') }
  end

  def fields_by_type(lego_entity, field_type)
    lego_entity.fields.select { |field| field.type.eql?(field_type) && field.visible }
  end

  def set_and_fetch_api_name(business_object)
    business_object.safe_send(:set_api_name)
    business_object.api_name
  end

  private

  def set_create_params(entity_params, **options)
    # Lego accepts prefix 2 - 5 characters. prefix has to be unique for every entity
    prefix_key = BaseRedis.incr_key(bo_prefix_redis_key) + PREFIX_START_NUM
    entity_params[:prefix] = prefix_key
    entity_params[:name] = generate_name(entity_params[:title], prefix_key) unless entity_params[:name]
    entity_params[:organisation_id] = fetch_org_id_for_bo
    entity_params[:tenant] = Account.current.id
    entity_params[:product_name] = LEGO_CONFIG['product_name']
    entity_params[:fields] = new_fields_name(entity_params[:fields])
    entity_params[:form_options] ||= {}
    entity_params[:form_options].merge!(searchable_entity: 'true')
    entity_params[:form_options][:workspace_id] = options[:workspace_id] || Workspace.current.display_id
    entity_params[:form_options][:is_analytics_enabled] = 'true' if Account.current.bo_analytics_enabled?
    set_api_name_for_fields(entity_params[:fields], options)
    entity_params
  end

  def set_api_name_for_fields(fields, options)
    fields.each do |field|
      next if options[:bo_api_name].blank? || field[:name].blank?
      field[:api_name] = "#{options[:bo_api_name]}#{Itil::BusinessObject::API_NAME_MODULE_SEPARATOR}#{Itil::BusinessObject.api_name_formator(field[:name])}"
    end
  end

  def update_association_es(lego_record, lego_entity)
    business_obj = Account.current.business_objects.find_by(lego_entity_id: lego_entity.id)
    formatted_display_id = "#{lego_entity.id}$#{lego_record.data[:bo_display_id]}"

    message = {
      module_type: :tickets,
      attribute: :ticket_co_lookup,
      value: formatted_display_id,
      joins: :ticket_additional_data
    }
    message[:conditions] = ::Ticket::Search::WriteHelper.fetch_ticket_lookup_conditions(:business_object, lego_record.data[:bo_display_id], business_obj.id)
    SidekiqWorker.enqueue(SearchV2::BulkSearchIndex, message) if message[:conditions].present?

    message = {
      module_type: :itil_changes,
      attribute: :change_co_lookup,
      value: formatted_display_id,
      joins: :additional_data
    }
    message[:conditions] = ::Change::Search::WriteHelper.fetch_change_lookup_conditions(:business_object, lego_record.data[:bo_display_id], business_obj.id)
    SidekiqWorker.enqueue(SearchV2::BulkSearchIndex, message) if message[:conditions].present?

  end

  def fetch_org_id_for_bo
    # lego requirement: send org_id only for org v2. send 0 for fresh id disabled and v1
    return Account.current.organisation&.org_uid if Account.current.freshid_org_v2_enabled?
    DEFAULT_FRESH_ID
  end

  def time_now
    Time.now.utc.iso8601(3)
  end

  def new_display_id(lego_entity_id)
    start_num = Account.current.is_sandbox? ? SB_DISPLAY_ID_START_NUM : PROD_DISPLAY_ID_START_NUM
    start_num + increment_record_display_id(lego_entity_id)
  end

  def increment_record_display_id(lego_entity_id)
    BaseRedis.incr_key(record_display_id_key(lego_entity_id))
  end

  def remove_record_display_id(lego_entity_id)
    BaseRedis.remove_key(record_display_id_key(lego_entity_id))
  end

  def record_display_id_key(lego_entity_id)
    Redis::RedisKeys.key(:bo_latest_rec_display_id, Account.current.id) + "_#{lego_entity_id}"
  end

  def bo_prefix_redis_key
    Redis::RedisKeys.key(:business_objects_prefix, Account.current.id)
  end

  def new_fields_name(fields)
    fields.each do |field|
      unless field[:name]
        # generate name for newly added fields
        field[:name] = generate_name(field[:label])
        if field[:type].eql?(FIELD_TYPES[:section])
          i = 1
          field[:fields].each do |sub_field|
            sub_field[:name] = field[:name] + "_dd#{i}"
            sub_field[:label] = field[:label] + "-#{i}"
            i += 1
          end
        end
      end
    end
    fields
  end

  def generate_name(label, num = nil)
    label = label.slice(0, 20) + '_' + num.to_s if num
    label.downcase.tr(' ', '_')
  end

  def list_asset_choice(field_name)
    case field_name
    when :ci_type_id then
      choices = Account.current.ci_types.find_from_cache(:all)
      BusinessObjectBlueprint.render_as_json(choices, view: :ci_types)
    when :impact then
      Cmdb::CmdbHelper::BUSINESS_IMPACT_ID_VALUE
    when :location_id then
      location_tree(Account.current.cmdb_locations.arrange(order: :name))
    else
      []
    end
  end

  def get_bo_analytics_module_name(lego_entity_id)
    headers = Lego::LegoEntity.safe_send(:request_headers)
    headers['timeout'] = LEGO_CONFIG['connection_timeout']
    response = RestClient.get(LEGO_MODULE_NAME_URL % {lego_entity_id: lego_entity_id}, headers)
    JSON.parse(response.body)["analytics_module_name"]
  end

  def location_tree(locations)
    location_array = []
    locations.each do |key, val|
      this_node = {
          metadata: { id: key.id,
                         level: key.depth,
                         name: key.name },
          children: location_tree(val)
      }
      location_array << this_node
    end
    location_array
  end
end
