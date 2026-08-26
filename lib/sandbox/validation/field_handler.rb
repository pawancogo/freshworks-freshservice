class Sandbox::Validation::FieldHandler

  include Sandbox::Constants
  include Sandbox::Utils
  include Sandbox::Helper::TicketFieldsHelper

  def perform_validation(model_data, mod, nest_data)
    @module = mod
    @nest_data = nest_data
    @added_data = model_data[OPERATION_ADDED]
    @deleted_data = model_data[OPERATION_DELETED]
    @validation_message = {}

    validation_field_limit if @added_data
  end

  private
    def validation_field_limit
      mod_field_count_map = find_fields_usage_count
      error_message = {}
      @added_data.each_value do |field|
        field_class = field[:type].present? ? ActiveRecord::Base.const_get("#{field[:type]}") : Helpdesk::TicketField
        dom_type = field_class::FIELD_CLASS[field[:field_type].to_sym][:dom_type]
        field_count_map = mod_field_count_map[field_class.to_s]
        master_dom_type = get_master_dom_type(dom_type)
        master_dom_type = dom_type = "change_analysis" if field[:type].eql?(ITIL_CHANGE_PLANNING)
        master_dom_type = dom_type = 'multi_select' if field[:field_type] == 'custom_multi_select_dropdown' || field[:field_type] == 'custom_multi_lookup'
        master_dom_type = dom_type = 'lookup' if field[:field_type] == 'custom_lookup'
        used_count = field_count_map[master_dom_type].to_i
        field_count_map[master_dom_type] = used_count += 1
        mod = field_class.to_s.underscore.to_sym
        if used_count > @field_map[dom_type]
          error_message[mod] ||= {}
          error_message[mod][:count_error] ||= []
          error_message[mod][:count_error] << field[:id]
        end
      end
      @validation_error ||= true; @validation_message.merge!(error_message) if error_message.present?
    end

    def find_fields_usage_count
      usage_map = {}
      current_account = Account.current
      if @module.eql?(TICKET_FIELD_MODEL)
        mod_fields = Workspace.current.ticket_fields_from_cache
        nested_fields = current_account.nested_ticket_fields
        count_map = get_count_map(mod_fields, nested_fields)
        usage_map[TICKET_FIELD_MODEL] = count_map
      else
        %i(problem change release change_analysis).each do |_module|
          mod_fields = Workspace.current.public_send("#{_module}_fields_from_cache")
          if _module == :change_analysis
            count_map = planning_count_map(mod_fields, _module.to_s)
          else
            nested_fields = current_account.public_send("#{_module}_nested_fields")
            count_map = get_count_map(mod_fields, nested_fields)
          end
          usage_map[ITIL_MOD_FIELD_MAP[_module]] = count_map
        end
      end
      usage_map
      end

      def get_count_map(fields, nested_fields)
        count_map = {}
        @removed_field_ids = @deleted_data.present? ? @deleted_data.keys.map{|x| get_id_from_file(x.to_s)} : []
        removed_nested_fields = @nest_data[OPERATION_DELETED] if @nest_data
        @removed_nested_field_ids = removed_nested_fields ? removed_nested_fields.keys.map{|x| get_id_from_file(x.to_s)} : []
        if @module.eql?(TICKET_FIELD_MODEL)
          @field_map = get_new_ticket_field_limits
        else
          @field_map = ITIL_FIELD_COLUMN_MAPPING
          @field_map["change_analysis"] = Itil::ChangeAnalysisField::FIELD_LIMIT
        end
        @field_map.keys.each do |type|
          if type == 'multi_select' # Field limit for multiselect fields are different from dropdown fields. Hence added check here.
            count_map['multi_select'] = count_map['multi_select'].to_i + fields.select { |f| f.all_multi_select_field? && !@removed_field_ids.include?(f.id) }.count
          elsif type == 'lookup' # check for lookup field limit.
            count_map['lookup'] = count_map['lookup'].to_i + fields.select { |f| f.lookup_field? && !@removed_field_ids.include?(f.id) }.count
          else
            master_type = get_master_dom_type(type)
            count_map[master_type] = count_map[master_type].to_i + fields.select { |f| (!f.is_default_field? && f.dom_type == type) && !@removed_field_ids.include?(f.id) }.count
          end
        end
        nested_fields.each do |field|
          count_map['dropdown'] += 1 unless @removed_nested_field_ids.include?(field.id) && field.is_default_field?
        end
        count_map
      end

      def planning_count_map(fields, mod_type)
        count_map = {}
        count_map[mod_type] = fields.select{|f| !f.is_default_field? && !@removed_field_ids.include?(f.id)}.count
        count_map
      end
end
