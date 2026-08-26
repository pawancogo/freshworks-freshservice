# frozen_string_literal: true
module Itil::BusinessObjectImportHelper
  include ImportCsvUtil
  include Itil::BusinessObjectImportCsvEncoding
  include Itil::OthersRedis
  include Itil::BusinessObject::Helpers

  def current_account
    @account ||= Account.current
  end

  def set_current_user
    @current_user = current_account.users.find(@import_params[:current_user_id]).make_current
  end

  def current_workspace
    @current_workspace ||= begin
                             business_object = current_account.business_objects.find_by(id: @import_params[:business_object].to_i)
                             business_object.present? ? current_account.workspaces.find_by(display_id: business_object.workspace_id) : current_account
                           end
  end

  def current_user
    @current_user
  end

  def load_business_object(bo_id)
    @item = current_account.business_objects.find(bo_id)
    @lego_entity = load_entity(@item.lego_entity_id)
    return if @lego_entity
    raise 'Error :: Fetching data from Lego services'
  end

  def field_value_present?(lego_entity_field, record)
    @lego_field_name = lego_entity_field.name.to_sym
    section_field_type = lego_entity_field.type.to_sym.eql?(:SECTION)
    @field_value = (section_field_type ? record[lego_entity_field.fields.first.name.to_sym] : record[@lego_field_name])
    unless @field_value
      add_error(lego_entity_field.label, 'validation.required') if lego_entity_field.required || (section_field_type && lego_entity_field.fields.first.required)
      @lego_record[lego_entity_field.name] = nil
      return false
    end
    true
  end

  def asset_hash(source_id)
    @lookup_values[source_id].each_slice(100) { |asset_values| @lookup_source[source_id].merge!(Hash[current_account.config_items.active.where(name: asset_values).pluck(:name, :id)]) }
  end

  def requester_hash(source_id)
    @lookup_values[source_id].each_slice(100) { |req_emails| @lookup_source[source_id].merge!(Hash[current_account.user_emails.where(email: req_emails).pluck(:email, :user_id)]) }
  end

  def agent_hash(source_id)
    @lookup_values[source_id].each_slice(100) { |agent_emails| @lookup_source[source_id].merge!(Hash[current_account.technicians.where(email: agent_emails).pluck(:email, :id)]) }
  end

  def department_hash(source_id)
    @lookup_values[source_id].each_slice(100) { |dept_values| @lookup_source[source_id].merge!(Hash[current_account.departments.where(name: dept_values).pluck(:name, :id)]) }
  end

  def service_item_hash(source_id)
    @lookup_values[source_id].each_slice(100) { |catalog_item_values| @lookup_source[source_id].merge!(Hash[current_workspace.catalog_items.active.where(name: catalog_item_values).pluck(:name, :id)]) }
  end

  def group_hash(source_id)
    @lookup_values[source_id].each_slice(100) { |group_values| @lookup_source[source_id].merge!(Hash[current_account.groups.where(name: group_values).pluck(:name, :id)]) }
  end

  def location_hash(source_id)
    @lookup_values[source_id].each_slice(100) { |location_values| @lookup_source[source_id].merge!(Hash[current_account.cmdb_locations.where(name: location_values).pluck(:name, :id)]) }
  end

  def cab_hash(source_id)
    @lookup_values[source_id].each_slice(100) { |cab_values| @lookup_source[source_id].merge!(Hash[current_account.cabs.where(name: cab_values).pluck(:name, :id)]) }
  end

  # rubocop:disable Metrics/AbcSize
  def business_object_hash(source_id, field)
    business_object_id = fetch_target_co_id(field)
    business_object = Account.current.business_objects.find_by({id: business_object_id})
    return unless business_object
    # todo : what to do when bo is deleted ?
    lego_entity = load_entity(business_object.lego_entity_id)
    identity_field = fetch_entity_id_field(lego_entity)
    @lookup_values.dig(source_id, business_object_id).each_slice(50) do |business_object_values|
      condition = {}
      condition[identity_field] = business_object_values
      # todo : order by last_updated_at
      lego_records = fetch_paginated_lego_records(business_object.lego_entity_id, nil, condition)
      @lookup_source[source_id] ||= {}
      @lookup_source[source_id][business_object_id] ||= {}
      lego_records.data.each do |lego_record|
        @lookup_source[source_id][business_object_id][lego_record.data[identity_field.to_sym].downcase] = current_account.co_lookup_field_type? ? lego_record.id : lego_record.data[:bo_display_id]
      end
    end
  end
  # rubocop:enable Metrics/AbcSize

  def fetch_target_co_id(field)
    field.field_options['custom_object_id'].to_i
  end

  def update_redis_keys(total, created, updated, failed)
    set_others_hash_keys(@import_params[:redis_key], [:total, total, :created, created, :updated, updated, :failed, failed])
    @redis_last_updated = Time.now.to_i
  end

  def get_file_info(key)
    @import_params[:file_info][key]
  end

  def build_error_file
    max_error_fields = 1
    csv_string = CSVBridge.generate do |csv|
      @failure_records.each do |index, errors|
        max_error_fields = errors.length if errors.length > max_error_fields
        csv << [index, errors].flatten
      end
    end
    csv_header = "#{IMPORT_ERROR_HEADERS[0]}, #{(IMPORT_ERROR_HEADERS[1, 2] * (max_error_fields / 2)).join(', ')}\n"
    csv_string = csv_header + csv_string
    write_file(csv_string)
  end

  def write_file(file_string)
    File.open(failed_file_path , 'wb') do |f|
      f.write(file_string)
    end
  end

  def failed_file_path
    @failed_file_path ||= begin
      output_dir = "#{Rails.root}/tmp"
      FileUtils.mkdir_p output_dir
      file_path = "#{output_dir}/#{failed_file_name}"
      file_path
    end
  end

  def failed_file_name
    "failed_#{current_account.id}_#{@item.id}_#{get_file_info('file_name')}"
  end

  def failed_file_size
    File.size(failed_file_path)
  end

  def only_numeric?(value)
    Float(value)
    true
  rescue
    false
  end

  def cleanup_file
    FileUtils.rm_f(failed_file_path) unless @failure_records.present?
    CloudAdapter::Storage.delete(get_file_info('file_location'), S3_CONFIG[:bucket])
  end
end
