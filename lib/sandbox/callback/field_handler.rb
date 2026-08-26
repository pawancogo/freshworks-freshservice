# frozen_string_literal: true
class Sandbox::Callback::FieldHandler
  include Sandbox::Helper::TicketFieldsHelper
  include Sandbox::FieldMapperHelper

  def perform_pre_sync_callbacks(data, import_mapper_info)
    @import_mapper_info = import_mapper_info
    if @mod.eql?(TICKET_SOURCE_MODEL)
      @option_data = data[TICKET_SOURCE_MODEL]
    elsif @mod.eql?(TICKET_FIELD_MODEL)
      @option_data = data[TICKET_STATUS_MODEL]
      @ff_data = get_callback_array(data, FLEXI_FIELD_DEF_MODEL)
      @nested_data = data[TICKET_NESTED_MODEL]
      @mod = TICKET_NESTED_MODEL if @nested_data.present? && data[TICKET_FIELD_MODEL].blank?
      @id, @operation, @field_data = get_callback_hash(data, @mod)
    else
      @option_data = data[ITIL_STATUS_MODEL]
      @nested_data = data[ITIL_NESTED_MODEL]
      @id, @operation, @field_data = get_callback_hash(data, ITIL_FIELD_MODEL)
    end
    if data[HELPDESK_PL_MODEL].present?
      @picklist_data = data[HELPDESK_PL_MODEL]
      prepare_picklist_post_update_callbacks(data, HELPDESK_PL_MODEL)
    elsif data[ITIL_PL_MODEL].present?
      @picklist_data = data[ITIL_PL_MODEL]
      prepare_picklist_post_update_callbacks(data, ITIL_PL_MODEL)
    end
    safe_send("execute_pre_#{@operation}") if @operation
    load_data if @option_data.present?
  end

  def perform_post_sync_callbacks
    if @operation
      safe_send("execute_post_#{@operation}")
    elsif @child_operation
      @modified_field.reload
      safe_send("execute_post_#{@child_operation}")
    end
    handle_callback if @option_data.present? && @object_type.present?
    clear_field_caches
  end

  private

    def current_account
      Account.current
    end

    def get_flexi_field(flexi_field_def_entry_id, field_name)
      flexi_field_def_entry = current_account.flexifield_def_entries.new
      ff_hash = @ff_data.detect { |data| data.symbolize_keys[:flexifield_alias].eql?(field_name) }
      ff_hash&.each { |column, value| flexi_field_def_entry.send(:write_attribute, column, value) }
      flexi_field_def_entry.send(:write_attribute, :id, flexi_field_def_entry_id)
      flexi_field_def_entry
    end

    def assign_nested_fields(field)
      nest_attr = @mod.eql?(TICKET_FIELD_MODEL) ? "nested_ticket_fields" : "nested_fields"
      acc_nest_attr = @mod.eql?(TICKET_FIELD_MODEL) ? "nested_ticket_fields" : "itil_nested_fields"
      @nested_data.each do |id, info|
        info.each do |operation, nest|
          if operation.eql?(OPERATION_MODIFIED)
            nested_field = current_account.send(acc_nest_attr).where(id: id).first
            nest.each {|column, value| nested_field.send(:write_attribute, column, value[1]) }
          else
            nest_with_stringified_keys = nest.stringify_keys
            nested_field = field.send(nest_attr).build(nest_with_stringified_keys)
          end
          nested_field.flexifield_def_entry = get_flexi_field(nested_field.flexifield_def_entry_id, nest[:name]) if @ff_data.present?
          update_nested_col_name(nested_field, nest, id) if Account.current.sandbox_v3? && post_added?
        end
      end
    end

    def get_ticket_field
      acc_attr = get_field_assoc
      if @operation.eql?(OPERATION_MODIFIED)
        field = load_field(acc_attr, @id)
        unless field.nil?
          @field_data.each { |column, value|  field.send(:write_attribute, column, value[1]) }
          field.instance_variable_set(:@model_changes, field.changes)
        end
      else
        field = current_account.public_send(acc_attr).new
        @field_data.each { |column, value|  field.send(:write_attribute, column, value) }
        field = field.becomes(ActiveRecord::Base.const_get(field.type)) if acc_attr.eql?('itil_fields')
      end
      field.instance_variable_set(:@previously_changed, field.changes)
      assign_column(field) if (@mod.eql?(TICKET_FIELD_MODEL) || @mod.eql?(TICKET_NESTED_MODEL)) && @ff_data.present?
      assign_nested_fields(field) if @nested_data.present? && !@mod.eql?(TICKET_NESTED_MODEL)
      field
    end

    def assign_column(field)
      def_entry_record = get_flexi_field(field.flexifield_def_entry_id, field.name)
      col_name = def_entry_record['flexifield_name']
      field.flexifield_def_entry = def_entry_record unless @mod.eql?(TICKET_NESTED_MODEL) || field.non_filterable_field?
    end

    def load_field(model_type, id)
      current_account.public_send(model_type).find_by(id: id)
    end

    def prepare_picklist_post_update_callbacks(data, child_mod)
      _id, ch_operation, _choice_data = get_callback_hash(data, child_mod)
      choice_data = get_callback_array(data, child_mod)
      return unless [OPERATION_DELETED, OPERATION_MODIFIED].include?(ch_operation) && @parent_id.present? && @operation.nil?
      parent_mod_type = get_field_assoc
      @modified_field = load_field(parent_mod_type, @parent_id)
      @deleted_choices = choice_data.map { |v| v[:display_id] }.compact if OPERATION_DELETED.eql?(ch_operation)
      @child_operation = OPERATION_MODIFIED
    end

    def execute_pre_added
    end

    def execute_post_added
      return execute_post_added_v2 if Account.current.sandbox_v3? && !Thread.current[:account_clone]
      field = get_ticket_field
      field.send(:write_attribute, :id, @import_mapper_info[@mod.to_sym][@id])
      field.trigger_sb_post_create
      # can be removed after all accounts are migrated to the non_filterable fields approach.
      return unless field.non_filterable_field? && field.saved_change_to_prefered_ff_col?
      update_hash = { prefered_ff_col: field.prefered_ff_col }
      update_hash.merge!(flexifield_def_entry_id: nil) if @operation.eql?(OPERATION_ADDED) && field.non_filterable_field?
      update_record(TICKET_FIELD_MODEL, field.id, update_hash)
    end

    def execute_post_added_v2
      @post_added = true
      field = get_ticket_field
      field.check_field_limit if (@mod.eql?(TICKET_FIELD_MODEL) || @mod.eql?(TICKET_NESTED_MODEL)) && !field.is_default_field?
      field.set_column_name if @mod.eql?(ITIL_FIELD_MODEL) && !field.is_default_field?
      field.set_nested_column_name if @mod.eql?(ITIL_NESTED_MODEL) && !field.is_default_field?
      field.send(:write_attribute, :id, @import_mapper_info[@mod.to_sym][@id])
      create_field_mapping(field) if Workspace.current.display_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID && @operation.eql?(OPERATION_ADDED) && (@mod.eql?(TICKET_FIELD_MODEL) || @mod.eql?(ITIL_FIELD_MODEL) || @mod.eql?(ITIL_CHANGE_PLANNING))
      field.trigger_sb_post_create
      update_hash = {}
      update_hash = { column_name: field.column_name } if (@mod.eql?(ITIL_FIELD_MODEL) || @mod.eql?(ITIL_NESTED_MODEL)) && field.saved_change_to_column_name?
      update_hash = { prefered_ff_col: field.prefered_ff_col } if (@mod.eql?(TICKET_FIELD_MODEL) || @mod.eql?(TICKET_NESTED_MODEL)) && field.saved_change_to_prefered_ff_col?
      update_col_name(field) if Account.current.sandbox_v3?
      update_hash.merge!(flexifield_def_entry_id: nil) if @operation.eql?(OPERATION_ADDED) && @mod.eql?(TICKET_FIELD_MODEL) && field.non_filterable_field?
      update_record(@mod, field.id, update_hash) if update_hash.present?
      @post_added = nil
    end

    def post_added?
      @post_added
    end

    def execute_pre_modified
      @modified_field = get_ticket_field
    end

    def execute_post_modified
      return if @modified_field.blank?
      @mod.eql?(TICKET_NESTED_MODEL) ? @modified_field.trigger_sb_post_update : @modified_field.trigger_sb_post_update(@deleted_choices)
      # can be removed after all accounts are migrated to the non_filterable fields approach.
      update_record(TICKET_FIELD_MODEL, @modified_field.id, { prefered_ff_col: @modified_field.column_name.gsub(Import::CustomField::NON_FF_OLD_COL_PREFIX[@modified_field.dom_type.to_sym], Import::CustomField::NON_FF_VIR_COL_PREFIX[@modified_field.dom_type.to_sym]) }) if @modified_field.non_filterable_field? && @modified_field.column_name.present?
    end

    def execute_pre_deleted
      @deleted_field = get_ticket_field
      @deleted_field.trigger_sb_pre_delete
    end

    def execute_post_deleted
      @deleted_field.trigger_sb_post_delete if @deleted_field
    end

    # memoized klass and attr to reduce operations for multiple options with same class name.
    def assign_primary_key(options_obj, id)
      @klass ||= options_obj.class.name
      @attr ||= STATUS_MODEL.include?(@klass) ? :status_id : :choice_id # for source and status
      p_id, pk_value = @import_mapper_info.dig(@klass.to_sym, :pk_by_id, "#{id}")
      { id: p_id, @attr => pk_value }.each { |k, v| options_obj.safe_send(:write_attribute, k, v) }
    end

    def get_data(operation, id, data)
      if operation.eql?(OPERATION_ADDED)
        options_obj = current_account.safe_send(@object_type).new
        data.each { |column, value| options_obj.safe_send(:write_attribute, column, value) }
        assign_primary_key(options_obj, id) # primary key (status_id, choice_id) is needed for analytics for new data.
      else
        options_obj = @existing_list.detect { |existing_options_obj| existing_options_obj.id == id }
        data.each { |column, value| options_obj.safe_send(:write_attribute, column, value[1]) } if operation.eql?(OPERATION_MODIFIED)
      end
      # TODO: RAILS7: Verify during upgrade
      # Fields cache must be cleared after sandbox sync
      options_obj.instance_variable_set(:@mutations_before_last_save, options_obj.send(:mutations_from_database))
      options_obj
    end

    def load_data
      @object_type = case @mod
                      when TICKET_FIELD_MODEL
                          "ticket_statuses"
                      when TICKET_SOURCE_MODEL
                          "ticket_sources"
                      else
                          "itil_statuses"
                     end
      @existing_list = current_account.safe_send(@object_type).where(id: @option_data.keys.map(&:to_i)).to_a
    end

    def handle_callback
      @option_data.each do |id, data_list|
        data_list.each do |operation, data|
          options_obj = get_data(operation, id.to_i, data)
          options_obj.safe_send("trigger_sb_post_#{operation}")
        end
      end
    end

    def create_field_mapping(field)
      ws_field_mapping = sandbox_ws_mapping
      Account.current.workspaces.all_workspaces.each do |workspace|
        next if workspace.display_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        mapping_class_name = @mod.eql?(TICKET_FIELD_MODEL) ? TICKET_FIELD_WS_MAPPING : ITIL_FILED_WS_MAPPING
        mapping_cls = ActiveRecord::Base.const_get(mapping_class_name)
        max_position = mapping_cls.where(account_id: Account.current.id, workspace_id: workspace.display_id).maximum(:position).to_i
        new_pk = mapping_cls.create(position: (max_position + 1), field_id: field.id, account_id: Account.current.id, workspace_id: workspace.display_id)
        sandbox_pk = ws_field_mapping[workspace.display_id]
        @import_mapper_info[mapping_class_name][sandbox_pk] = new_pk.id if sandbox_pk.present? && new_pk.present?
      end
    end

    def sandbox_ws_mapping
      ws_field_mapping = {}
      current_account = Account.current
      begin
        Sharding.select_sandbox_shard do
          account = Account.fetch_by_id(current_account.sandbox_account_id).make_current
          Account.current.workspaces.all_workspaces.each do |workspace|
            mapping_class_name = @mod.eql?(TICKET_FIELD_MODEL) ? TICKET_FIELD_WS_MAPPING : ITIL_FILED_WS_MAPPING
            mapping_cls = ActiveRecord::Base.const_get(mapping_class_name)
            mapping_id = mapping_cls.find_by(account_id: account.id, field_id: @id, workspace_id: workspace.display_id)&.id
            ws_field_mapping[workspace.display_id] = mapping_id
          end
        end
      ensure
        current_account.make_current
      end
      ws_field_mapping
    end

    def get_field_assoc
      if @mod.eql?(TICKET_FIELD_MODEL)
        'ticket_fields'
      elsif @mod.eql?(TICKET_NESTED_MODEL)
        'nested_ticket_fields'
      else
        'itil_fields'
      end
    end
end
