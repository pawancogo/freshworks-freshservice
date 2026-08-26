# frozen_string_literal: true
module Sandbox::SandboxMapperHelper
  include Sandbox::SandboxMapperUtil

  FIELD_MAPPER = [:field_transform_mapper, :service_catalog_field_name_mapper]
  SKIP_COLUMN_MAPPER = [:cat_item_flds_with_bo_lookup, :available_ci_field_columns, :ci_type_map, :tpcr_fields_bo_lookup_mapping, :bo_record_display_id_mapper, :bo_custom_object_lookup_fields]
  IMPORT_MAPPER_KEY = 'import_mapper_info'
  IMPORT_COLUMN_MAPPER = 'import_column_mapper'
  CMDB_CI_LEVEL_FIELDS = %w(cmdb_ci_level_0_fields cmdb_ci_level_1_fields cmdb_ci_level_2_fields cmdb_ci_level_3_fields cmdb_ci_level_4_fields)

  def sandbox_mapperdata(sb_jobs = nil, workspace_display_id = Workspace.current.display_id)
    return sb_jobs if sb_jobs.present?
    execute_on_sandbox_mapper(:find_list, mapper_args({ account_id: Account.current.id, workspace_id: workspace_display_id }, @sandbox_job.id), { prod_record_id: nil } )
  end

  def build_import_mapper(sb_jobs = nil)
    sb_mapper_record = sandbox_mapperdata(sb_jobs)
    return {} if sb_mapper_record.blank?
    sb_mapper_record.group_by(&:mapper_key).each do |mapper_type, mapper_data|
      next if mapper_type.blank?
      mapper_data.each do |data|
        sb_record_id = data.sb_record_id
        sb_record_id = data.sb_record_id.to_i if data.sb_record_id.to_i != 0 && !data.module_name.in?(CMDB_CI_LEVEL_FIELDS)
        prod_record_id = data.prod_record_id
        prod_record_id = data.prod_record_id.to_i if data.prod_record_id.to_i != 0 && !data.module_name.in?(CMDB_CI_LEVEL_FIELDS)
        prod_record_id ||= {}
        if mapper_type.to_sym.in?(FIELD_MAPPER) || mapper_type.to_sym == :ci_type_map
          mapper_type = mapper_type.to_sym if mapper_type.to_sym == :ci_type_map
          @import_mapper[mapper_type][sb_record_id] = prod_record_id
        elsif mapper_type.eql?(IMPORT_COLUMN_MAPPER)
          @import_mapper[mapper_type][data.module_name][sb_record_id.to_sym] = prod_record_id.to_sym
        else
          @import_mapper[mapper_type][data.module_name.to_sym][sb_record_id] = prod_record_id
        end
      end
    end
    @import_mapper
  end

  def build_dependency_mapper(sb_jobs = nil)
    return {} if sb_jobs.blank?
    ticket_field_ids = []
    itil_custom_field_ids = []
    contact_field_ids = []
    ticket_source = []
    user_ids = []
    helpdesk_nested_field_ids = []
    nested_field_ids = []
    @import_mapper =  Hash.new { |h , k| h[k] = Hash.new(&h.default_proc) }
    sb_jobs.group_by(&:mapper_key).each do |mapper_type, mapper_data|
      mapper_type = IMPORT_MAPPER_KEY
      mapper_data.each do |data|
        mod_name = data.module_name.to_sym
        sb_record_id = data.sb_record_id
        sb_record_id = data.sb_record_id.to_i if data.sb_record_id.to_i != 0
        ticket_field_ids << sb_record_id if mod_name == :'Helpdesk::TicketField'
        itil_custom_field_ids << sb_record_id if mod_name == :'Itil::CustomFormField'
        contact_field_ids << sb_record_id if mod_name == :'ContactField'
        ticket_source << sb_record_id if mod_name == :'Helpdesk::TicketSource'
        user_ids << sb_record_id if mod_name == :'User'
        helpdesk_nested_field_ids << sb_record_id if mod_name == :'Helpdesk::NestedTicketField'
        nested_field_ids << sb_record_id if mod_name == :'Itil::NestedField'
        @import_mapper[mapper_type][data.module_name.to_sym][sb_record_id] = Sandbox::Constants::GLOBAL_DEPENDENCY
      end
    end
    user_mapper(user_ids)
    ticket_source_choice_id(ticket_source)
    @import_mapper['field_transform_mapper'].merge!(build_field_transform_mapper(ticket_field_ids, itil_custom_field_ids, contact_field_ids, helpdesk_nested_field_ids, nested_field_ids))
    @import_mapper
  end

  def ticket_source_choice_id(ticket_source)
   source_mapper =  Account.current.ticket_sources.where(id: ticket_source).map {|c| [c.choice_id, Sandbox::Constants::GLOBAL_DEPENDENCY]}.to_h
   @import_mapper[IMPORT_MAPPER_KEY][:'Helpdesk::TicketSource'].merge!(source_mapper)
  end

  # dummy code to test the flow
  def build_field_transform_mapper(ticket_field_ids, itil_custom_field_ids, contact_field_ids, helpdesk_nested_field_ids, nested_field_ids)
    field_transform_mapper = {}
    ticket_fields = field_mapper(:ticket_fields, ticket_field_ids)
    field_transform_mapper.merge!(ticket_fields)
    itil_fields = field_mapper(:itil_fields, itil_custom_field_ids)
    field_transform_mapper.merge!(itil_fields)
    contact_fields = field_mapper(:contact_fields, contact_field_ids)
    field_transform_mapper.merge!(contact_fields)
    helpdesk_nested_fields = field_mapper(:nested_ticket_fields, helpdesk_nested_field_ids)
    field_transform_mapper.merge!(helpdesk_nested_fields)
    nested_fields = field_mapper(:itil_nested_fields, nested_field_ids)
    field_transform_mapper.merge!(nested_fields)
    field_transform_mapper
  end

  def user_mapper(user_ids)
    user_hash = {}
    user_list = Account.current.users.where(id: user_ids)
    user_list.each do |user|
      user_hash[user.email] = Sandbox::Constants::GLOBAL_DEPENDENCY
    end
    @import_mapper[IMPORT_MAPPER_KEY][:'User'].merge!(user_hash)
  end

  def field_mapper(field_type, field_ids)
    field_hash = {}
    sandbox_account = Account.current
    fields = sandbox_account.safe_send(field_type).where(id: field_ids)
    fields.each do |field|
      mod_name = field.class.name.to_sym
      @import_mapper['import_mapper_info'][mod_name].delete(field.id) if field.deleted?
      next if field.deleted?
      field_name = (field.is_default_field?) ? field.name : get_name(field.name, sandbox_account.prod_account_id)
      field_hash[field_name] = Sandbox::Constants::GLOBAL_DEPENDENCY
      field_hash[field.prefered_ff_col] = Sandbox::Constants::GLOBAL_DEPENDENCY if field_type == :ticket_fields && field.prefered_ff_col.present?
      field_hash[field.column_name] = Sandbox::Constants::GLOBAL_DEPENDENCY if field_type == :itil_fields && field.column_name.present?
    end
    field_hash
  end

  def build_import_mapper_prod_to_sb(sb_jobs = nil)
    sb_mapper_record = sandbox_mapperdata(sb_jobs)
    return {} if sb_mapper_record.blank?
    sb_mapper_record.group_by(&:mapper_key).each do |mapper_type, mapper_data|
      next if mapper_type.blank?
      mapper_data.each do |data|
        sb_record_id = data.sb_record_id
        sb_record_id = data.sb_record_id.to_i if data.sb_record_id.to_i != 0 && !data.module_name.in?(CMDB_CI_LEVEL_FIELDS)
        prod_record_id = data.prod_record_id
        prod_record_id = data.prod_record_id.to_i if data.prod_record_id.to_i != 0 && !data.module_name.in?(CMDB_CI_LEVEL_FIELDS)
        sb_record_id ||= {}
        if mapper_type.to_sym.in?(FIELD_MAPPER) || mapper_type.to_sym == :ci_type_map
          mapper_type = mapper_type.to_sym if mapper_type.to_sym == :ci_type_map
          @import_mapper[mapper_type][prod_record_id] = sb_record_id
        elsif mapper_type.eql?(IMPORT_COLUMN_MAPPER)
          @import_mapper[mapper_type][data.module_name][sb_record_id.to_sym] = prod_record_id.to_sym
        else
          @import_mapper[mapper_type][data.module_name.to_sym][prod_record_id] = sb_record_id
        end
      end
    end
    @import_mapper
  end

  def populate_sandbox_mapper
    current_account = Account.current
    Sharding.select_sandbox_shard do
      @import_mapper.each do |mapper_type, data_hash|
        next if mapper_type.to_sym.in?(SKIP_COLUMN_MAPPER)
        create_sandbox_import_mapper(mapper_type, data_hash) and next if mapper_type.to_sym.in?(FIELD_MAPPER)
        data_hash.each do |module_name, module_mapper|
          create_sandbox_import_mapper(mapper_type, module_mapper, module_name)
        end
      end
      # input @sandbox_job.additional_data[:ci_type_map]
      create_sandbox_import_mapper(:ci_type_map, @ci_type_map) if @ci_type_map.present?
    end
    current_account.make_current
  end

  def create_sandbox_import_mapper(mapper_type, module_mapper, module_name = nil)
    module_mapper.each do |key, value|
      next if key.blank? || value.blank?
      mapper_exist = mapper_exist?(mapper_type, module_name, key)
      if mapper_exist.present?
        next if value.to_s == mapper_exist.prod_record_id
        mapper_exist.update({prod_record_id: value}) if value.present?
      else
        create_args = mapper_args({ module_name: module_name, mapper_key: mapper_type, sb_record_id: key, prod_record_id: value, workspace_id: Workspace.current.display_id }, @sandbox_job.id)
        execute_on_sandbox_mapper(:create, create_args)
      end
    end
  end

  def populate_mapper?
    !Thread.current[:account_clone] && Workspace.multi_workspace_mode? && (Workspace.current.display_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
  end

  def mapper_exist?(mapper_key, module_name, sb_record_id)
    find_args = mapper_args({ module_name: module_name, mapper_key: mapper_key, sb_record_id: sb_record_id, workspace_id: Workspace.current.display_id }, @sandbox_job.id)
    execute_on_sandbox_mapper(:find_list, find_args).last
  end

  def initialize_mapper_constant
    @import_mapper ||=  Hash.new { |h , k| h[k] = Hash.new(&h.default_proc) }
    @import_mapper_info = @import_mapper[IMPORT_MAPPER_KEY]
    @import_mapper_info.merge!({'sync_deleted_fields': {}})
    @import_column_mapper = @import_mapper["import_column_mapper"]
    @field_transform_mapper = @import_mapper["field_transform_mapper"]
    @field_ff_transform_mapper = @import_mapper["field_ff_transform_mapper"]
    @service_catalog_field_name_mapper = @import_mapper["service_catalog_field_name_mapper"]
    @pl_display_id_mapper = @import_mapper['pl_display_id_mapper']
    @bo_record_mod_mapper = @import_mapper['bo_record_mod_mapper']
    @cat_item_flds_with_bo_lookup = @import_mapper['cat_item_flds_with_bo_lookup']
    @tpcr_fields_bo_lookup_mapping = Hash.new { |h , k| h[k] = Array.new }
    @bo_record_display_id_mapper = @import_mapper['bo_record_display_id_mapper']
    @bo_custom_object_lookup_fields = Hash.new { |h , k| h[k] = Array.new }
  end

  def get_name(name, prod_account_id)
    data_split = name.split("_")
    last_comp =  data_split.last
    name = data_split[0..-2].push(prod_account_id).join('_')
    name
  end

  def mapper_args(args, sb_job_id)
    return args if Account.current.sandbox_v3?
    args[:sb_job_id] = sb_job_id
    args
  end
end
