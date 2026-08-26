# frozen_string_literal: true

class NullifyLookupFields < BaseWorker # to nullify user details from multi lookup and normal lookup of change and ticket.
  include Itil::MultiselectMethods
  include LookupFields::Constants
  sidekiq_options queue: :nullify_lookup_fields

  def perform(args)
    args.symbolize_keys!
    nullify_user_fields_by_module(args, 'ticket')
    @users_multi_fields = nil
    nullify_user_fields_by_module(args, 'change')
  end

  def nullify_user_fields_by_module(args, module_type)
    @user_id = args[:user_id]
    @user_datasources = DATA_SOURCES.map { |i| i[1] if i[0].in?(USER_LOOKUP_DATASOURCES) }.compact
    # To map table names and class names of change and ticket.
    @module_type = module_type
    @entity_class = @module_type.eql?('ticket') ? Helpdesk::Ticket : Itil::Change
    remove_values_from_multilookup
    remove_values_from_lookup
  end

  private

  # Below are methods to remove forgotten user in user multi lookup fields.
  def remove_values_from_multilookup
    return if multi_user_fields.blank?
    multiselect_class = @module_type.eql?('ticket') ? 'Helpdesk::TicketMsValue' : 'Itil::ChangeMsValue'
    ActiveRecord::Base.const_get(multiselect_class).where(ms_column_query(multi_user_fields))
    .find_in_batches(batch_size: 300) do |all_ms_values|
      remove_values_from_all_entity(all_ms_values)
    end
  end

  def remove_values_from_all_entity(all_ms_values)
    all_ms_values.each do |ms_value|
      remove_values_by_each_ms_value(ms_value)
      next unless @ms_value_modified
      ms_value.multi_dropdown_data = @multi_values
      @entity = ms_value.safe_send(@module_type)
      multiselect_changes = ms_value.model_changes
      entity_model_changes = @entity.instance_variable_get(:@model_changes) || {}
      entity_model_changes[:multi_select_changes] = multiselect_changes
      entity_model_changes.merge!(multiselect_changes)
      @entity.instance_variable_set(:@model_changes, entity_model_changes)
      ms_value.save!
      safe_send("push_to_#{@module_type}_central", entity_model_changes)
      @entity.update_es_index(true)
    end
  end

  def push_to_ticket_central(_model_changes)
    @entity.just_push_to_central
  end

  def push_to_change_central(model_changes)
    @entity.push_association_to_central(model_changes)
  end

  def remove_values_by_each_ms_value(ms_value)
    @ms_value_modified = false
    @multi_values = {}
    ms_value.multi_dropdown_data.each do |col_name, arr_val|
      remove_values_from_msuser_field(col_name, arr_val)
    end
  end

  def remove_values_from_msuser_field(col_name, arr_val)
    return unless multiselect_fields[col_name]
    @multi_values[col_name] = arr_val if arr_val.present?
    @ms_value_modified = true if ms_deleted_value(arr_val, col_name) && !@ms_value_modified
  end

  def ms_deleted_value(arr_val, col_name)
    arr_val.delete(@user_id) if col_name.in?(multi_user_fields) && @user_id.in?(arr_val)
  end

  def multi_user_fields
    @users_multi_fields ||= begin
      users_multi_fields = []
      Account.current.safe_send("memoized_#{@module_type}_multi_lookup_fields").each do |_name, field|
        users_multi_fields << field.prefered_ff_col if user_field?(field)
      end
      users_multi_fields
    end
  end

  def entity_table
    PARENT_MAPPING[@module_type]
  end
  # Above are methods to remove forgotten user in user multi lookup fields.

  # Below are methods to remove forgotten user in user single lookup fields.
  def remove_values_from_lookup
    @conditions, @update_criteria = [], []
    Account.current.safe_send("memoized_#{@module_type}_lookup_fields").each do |_name, field|
      remove_query_for_lookup(field) if user_field?(field)
    end
    remove_values_from_lkuser_field
  end

  def lookup_class
    LOOKUP_CLASS[@module_type]
  end

  def remove_query_for_lookup(field)
    return unless LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source].in?(@user_datasources)
    col_name = field.prefered_ff_col
    @update_criteria << "#{col_name} = NULL"
    @conditions << "#{col_name} = #{@user_id}"
  end

  def remove_values_from_lkuser_field
    options_hash = { exec_method_name: 'send_to_esv2', args: [true], exec_method_relation: @module_type.to_sym, exec_method_class: @entity_class, select: ['id', "#{@module_type}_id"] }
    lookup_class.constantize.update_all_in_batches(@update_criteria.join(','), @conditions.join(' OR '), options_hash) if @update_criteria.present?
  end
  # Above are methods to remove forgotten user in user single lookup fields.

  def module_type
    @module_type
  end

  def multiselect_fields
    Account.current.safe_send("memoized_all_#{module_type}_multi_select_fields")
  end

  def user_field?(field)
    LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source].in?(@user_datasources)
  end
end
