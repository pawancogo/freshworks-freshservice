class ParamsHelper
  class << self
    include Itil::LookupMultiselectCommonMethods
    include Itil::BusinessObject::LegoUtil

    # In rails 5 deep munge, in the params that are sent empty array of nil - [nil]
    # is being converted to nil, but empty array is not handled, this is to handle
    # that case, for our existing validations

    def handle_deep_munge(params, keys = [])
      params.each do |k, v|
        keys << k
        case v
        when Array
          v.grep(Hash) { |x| handle_deep_munge(x, keys) }
          v.compact!
          if v.empty?
            params[k] = nil
          end
        when Hash, ActionController::Parameters
          handle_deep_munge(v, keys)
        end
        keys.pop
      end
      params
    end

    def assign_and_clean_params(params_hash, controller_params)
      # Assign original fields with api params
      params_hash.each_pair do |api_field, attr_field|
        controller_params[attr_field] = controller_params[api_field] if controller_params.key? api_field
      end
      clean_params(params_hash.keys, controller_params)
    end

    def clean_params(params_to_be_deleted, controller_params)
      # Delete the fields from params before calling build or save or update
      params_to_be_deleted.each do |field|
        controller_params.delete(field)
      end
    end

    def hash_like?(param)
      param.is_a?(Hash) || param.is_a?(ActionController::Parameters)
    end

    # ParamsHelper.mark_unsafe(params: params[cname], deep: true, keys: [:translations])
    def mark_unsafe(params:, deep: false, keys: [])
      unless keys.blank?
        keys.each do |k|
          params[k] = params[k].to_unsafe_h.with_indifferent_access if params[k].respond_to?(:to_unsafe_h)
          if deep && (params[k].is_a?(Hash) || params[k].is_a?(Array))
            params[k].each do |ikey|
              if params[k][ikey].is_a?(Hash)
                params[k][ikey] = mark_unsafe(params: params[k], deep: true, keys: ikey)
              end
            end
          end
        end
      else
        # Reassigning to local hash to return, wont reflect in actual params
        params = params.to_unsafe_h.with_indifferent_access if params.respond_to?(:to_unsafe_h)
      end
      params
    end

    # {nested_field: {id: 1, type: "value"}} => {nested_id: 1, nested_type: "value"}
    def assign_nested_params_to_params(params_hash, controller_params, nested_field)
      params_hash.each_pair do |api_field, attr_field|
        controller_params[attr_field] = controller_params[nested_field][api_field] if controller_params[nested_field].key? api_field
      end
      clean_params([nested_field], controller_params)
    end

    # If false given, nil is getting saved in db as there is nil assignment if blank in flexifield. Hence assign 0
    def assign_checkbox_value(custom_fields, check_box_names, convert_zero_as_str = false)
      custom_fields.each_pair do |key, value|
        next unless check_box_names.include?(key.to_s)
        if value.is_a?(FalseClass)
          custom_fields[key] = convert_zero_as_str ? "0" : 0
        end
      end
    end

    def modify_custom_fields(params, name_mapping)
      return unless hash_like?(params)
      # -> {:text => :test} => {:text_1 => :test}
      params.keys.each { |field| params[name_mapping[field]] = params.delete(field) }
    end

    def field_choices(type, field)
      if type.eql?("Helpdesk::Ticket".freeze)
        field.ticket_picklist_value_from_cache.each_with_object({}) { |x, hash| hash[x[:value]] = x[:display_id] }
      elsif type.eql?("Catalog::Item".freeze)
        field.admin_choices.each_with_object({}) { |x, hash| hash[x[:value]] = x[:id] }
      elsif type.eql?("Itil::Change".freeze)
        field.change_picklist_value_from_cache.each_with_object({}) { |x, hash| hash[x[:value]] = x[:display_id] }
      end
    end

    # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
    def convert_values_to_ids(item, custom_fields, ids_to_val = false)
      # currently id to value needed only for multiselect fields
      return unless item.is_a?(Itil::Change) || item.is_a?(Helpdesk::Ticket) || item.is_a?(Catalog::Item)
      ms_lookup_fields = {}
      if item.is_a?(Helpdesk::Ticket)
        ms_fields = item.workspace.ticket_multi_select_fields_from_cache
        ms_lookup_fields = item.workspace.memoized_ticket_multi_lookup_fields
      elsif item.is_a?(Catalog::Item)
        ms_fields = item.multi_select_fields_for_api
        ms_lookup_fields = item.multi_lookup_fields_for_api
      elsif item.is_a?(Itil::Change)
        ms_lookup_fields = item.workspace.memoized_change_multi_lookup_fields
        ms_fields = item.workspace.change_multi_select_fields_from_cache
      end
      custom_fields.each do |field, value|
        custom_fields[field] = [] if ms_lookup_fields.dig(field) && !(value.present?)
        ms_field = ms_fields[field]
        next unless ms_field.present?
        choices = ids_to_val ? field_choices(item.class.name, ms_field).invert : field_choices(item.class.name, ms_field)
        choices_list = []
        value ||= []
        value = value.split(",").collect(&:strip) if value.is_a?(String) && value.present?
        next unless value.is_a?(Array)
        value.each { |val| choices_list << (choices[val] || -1) }
        custom_fields[field] = choices_list
      end
      custom_fields
    end
    # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity

    def convert_lookup_values_to_ids(item, custom_fields)
      return unless item.is_a?(Helpdesk::Ticket) || item.is_a?(Itil::Change)
      mod = item.is_a?(Helpdesk::Ticket) ? 'ticket' : 'change'
      lookup_fields = all_lookup_fields(mod)
      custom_fields.each do |field_name, value|
        lf_field = lookup_fields[field_name]
        next if lf_field.blank?
        datasource = LookupFields::Constants::ACCOUNT_ASSOCIATIONS_BY_KEY[lf_field.data_source].to_s unless lf_field.bo_lookup?
        value = value.split(",").collect(&:strip) if value.present? && value.is_a?(String) && field_name.starts_with?('msf_')
        choices_list = lf_field.bo_lookup? ? bo_choice_list(lf_field.bo_id, value) : datasource_choice_list(datasource, value)
        is_multi_lookup = item.workspace.safe_send("memoized_#{mod}_multi_lookup_fields")[field_name]
        custom_fields[field_name] = is_multi_lookup ? choices_list : choices_list.first
      end
      custom_fields
    end

    def datasource_choice_list(datasource, value)
      Account.current.safe_send(datasource).select { |x| x.name.in?(value) }.collect { |u| u.id }
    end

    def bo_choice_list(bo_id, values)
      lego_entity = load_bo(bo_id)
      values = [values] unless values.is_a?(Array)
      values.each_with_object([]) do |value, bo_display_ids|
        lego_record = search_lego_records_by_cond(lego_entity.id, {}, value, lego_entity).data
        bo_display_ids << lego_record[0].data[:bo_display_id] if lego_record.present?
      end
    end

    # This method makes sure to process the network params to be in same shape as of corresponding
    # values present in backend db in escaped format
    #
    # Params:
    # +params_hash+:: The parameter hash supplied in network call
    # +values_in_array_to_be_sanitized+:: An array containing keys present in parameter hash to be processed
    def unescape_html_keys_in_request_params_for(values_in_array_to_be_sanitized, params_hash)
      values_in_array_to_be_sanitized.each do |key|
        params_hash[key] = unescape_params_value(params_hash[key]) if params_hash[key]
      end
    end

    def unescape_params_value(value)
      if value.is_a?(String)
         CGI.unescapeHTML(value).gsub(/[&<>](?!nbsp;)/, CGI::Util::TABLE_FOR_ESCAPE_HTML__)
      elsif value.is_a?(Array)
        value.map { |val| unescape_params_value(val) }
      else
        value
      end
    end

    def normalize_order_by(controller_params)
      # Check if order_by is 'id' and change it to 'display_id'
      controller_params[:wf_order] = 'display_id' if controller_params[:wf_order] == 'id'
    end
  end
end
