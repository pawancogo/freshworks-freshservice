# frozen_string_literal: true

class Sandbox::ReverseSync::Synchronizer

  include Sandbox::ReverseSync::Helper

  def initialize(_options = {})
    @position_config_mapper = {}
    populate_import_mapper(true)
  end

  def perform(args)
    reverse_sync(args[:data], TABLE_ASSOCIATIONS.dig(args[:table_name], :preloader))
    destroy_records(args[:deleted_record_ids], args[:module_name])
    reverse_sync(args[:copyable_user_list], TABLE_ASSOCIATIONS.dig('User', :preloader))
    reverse_sync(args[:copyable_requestergroup_list], TABLE_ASSOCIATIONS.dig('Itil::RequesterGroup', :preloader))
  end

  def reverse_sync(records, associations)
    records = [records] unless records.respond_to?(:count)
    klass = records.present? && records.first.class
    return unless klass

    pre_process_records(records)

    records.each do |record|
      next unless valid_record?(record)
      Sandbox::ReverseSync::Converge.new(record, @position_config_mapper[uniq_key(record)], @import_mapper).perform
      associations.each do |association|
        if association.is_a?(Symbol)
          reverse_sync(record.safe_send(association), [])
        elsif association.is_a?(Hash)
          association.each do |k, v|
            reverse_sync(record.safe_send(k), v)
          end
        end
      end
    end

    post_process_records(records)
  end

  private

  def pre_process_records(records)
    delete_sb_choices(records)
    prepare_position_data(records)
  end

  def post_process_records(records)
    klass = records.first.class
    clear_cache(klass.name) if RS_MODEL_CONFIG.dig(klass.name, :clear_cache)
    clear_cache_version(klass.name) if RS_MODEL_CONFIG.dig(klass.name, :clear_cache_version)
  end

  def destroy_records(deleted_record_ids, klass_name)
    return if klass_name.blank? || deleted_record_ids.blank?

    query_hsh = {
      id: deleted_record_ids,
      account_id: Account.current.id
    }
    records = Object.const_get(klass_name).where(query_hsh)

    RS_MODEL_CONFIG.dig(klass_name, :sneaky_save) ? records.delete_all : records.destroy_all
  end

  def delete_sb_choices(prod_records)
    prod_record = prod_records.first
    klass = prod_record.class
    return unless choice_model?(klass.name)

    filter_value = transform_record_value(prod_record, RS_MODEL_CONFIG.dig(klass.name, :choice_filter_attr))
    query_hsh = { account_id: Account.current.id }
    query_hsh[RS_MODEL_CONFIG.dig(klass.name, :choice_filter_attr)] = filter_value

    sb_records = Object.const_get(klass.name).where(query_hsh)
    delete_non_intersecting_records(prod_records, sb_records)
  end

  def delete_non_intersecting_records(prod_records, sb_records)
    klass = prod_records.first.class
    prod_record_ids = bulk_tranform_value(klass.name, prod_records.collect(&:id))
    sb_record_ids = sb_records.collect(&:id)

    non_intersecting_ids = sb_record_ids - prod_record_ids
    sb_records.where(id: non_intersecting_ids).destroy_all
  end

  def clear_cache(klass_name)
    cache_keys = RS_MODEL_CONFIG.dig(klass_name, :clear_cache)
    case klass_name
    when 'ContactField'
      clear_all_caches(Account.current.contact_form, cache_keys)
    else
      clear_all_caches(Account.current, cache_keys)
    end
  end

  def clear_all_caches(entity, cache_keys)
    cache_keys.each do |key|
      entity.safe_send("clear_#{key}")
    end
  end

  def clear_cache_version(klass_name)
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: RS_MODEL_CONFIG.dig(klass_name, :clear_cache_version), workspace_id: Workspace.current.display_id)
  end

  def choice_model?(klass_name)
    RS_MODEL_CONFIG.dig(klass_name, :choice_filter_attr).present?
  end

  def prepare_position_data(records)
    klass = records.first.class
    position_config = RS_MODEL_CONFIG.dig(klass.name, :position_config)
    return if position_config.blank? || position_config[:avoid_prepare_data]

    modified_ids = fetch_modified_ids(klass.name)

    if position_config.key?(:association)
      prepare_tpcr_position_data(records, modified_ids)
    else
      sample_record = records.first
      @position_config_mapper[uniq_key(sample_record)] = prepare_compute_position_instance(records, nil, modified_ids, nil)
    end
  end

  def prepare_tpcr_position_data(prod_records, modified_ids)
    klass = prod_records.first.class
    prod_record_hsh = form_record_hsh(prod_records)
    sb_record_hsh = form_record_hsh(fetch_tpcr_sb_records(klass.name))

    prod_record_hsh.each do |workspace_id, prod_records|
      sample_record = prod_records.first
      @position_config_mapper[uniq_key(sample_record)] = prepare_compute_position_instance(prod_records, sb_record_hsh[workspace_id], modified_ids, sample_record.class.name)
    end
  end

  def prepare_compute_position_instance(prod_records, sandbox_records, modified_ids, klass_name)
    position_mapper = Sandbox::ReverseSync::PreparePositionMapper.new(prod_records, sandbox_records, klass_name)
    position_mapper.perform
    position_computer = Sandbox::ReverseSync::ComputePositions.new(position_mapper.prod_pos_map, position_mapper.sb_pos_map, modified_ids)
    position_computer.perform
    position_computer
  end

  def fetch_tpcr_sb_records(klass_name)
    records = Account.current.safe_send(MODULE_ASSOCIATORS[klass_name])
    records.where(field_type: 'default_workspace') + records.where(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
  end

  def form_record_hsh(records)
    record_hsh = {}
    records.select do |record|
      record.workspace_field_mappings.each do |ws_field_map|
        next unless valid_record?(record)
        record_hsh[ws_field_map.workspace_id] ||= []
        record_hsh[ws_field_map.workspace_id].push(ws_field_map)
      end
    end
    record_hsh
  end

  def valid_record?(record)
    return false if record.nil?
    return false if business_agent_limit_exceeded?(record)
    return false if uniqueness_validation?(record)
    return false if record.instance_of?(User) && user_mismatch_in_sb?(record)
    return true unless record.has_attribute?(:workspace_id)
    record.workspace_id.nil? || record.workspace_id.in?(sandbox_workspace_ids)
  end

  def user_mismatch_in_sb?(record)
    user = Account.current.all_users.find_by(email: record.email)
    record_id = record.id
    record_id = @import_mapper_info[:User][record.id] if @import_mapper_info[:User][record.id].present?
    user.present? && user.id != record_id
  end

  def uniqueness_validation?(record)
    klass_name = record.class.name
    return false if RS_MODEL_CONFIG.dig(klass_name, :uniqueness_validator).blank?
    query_hsh = {}
    RS_MODEL_CONFIG.dig(klass_name, :uniqueness_validator).each do |attribute|
      query_hsh[attribute] = record.read_attribute(attribute)
    end
    query_hsh[:account_id] = Account.current.id
    Object.const_get(klass_name).where(query_hsh).where.not(id: transform_record_value(record, :id)).present?
  end

  def sandbox_workspace_ids
    @sandbox_workspace_ids ||= Account.current.workspaces_from_cache.map(&:display_id)
  end
end
