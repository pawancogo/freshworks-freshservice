class Sandbox::Transformer::StateFlowTransformer
    include Sandbox::Constants
    include Sandbox::Utils

  	def transform_pre_creation_data(hash_data)
      # Since file was written with prod account id replacing it sandbox account id , so that it fields are in sync
      transform_diff_calculation_data(hash_data)
      Thread.current[:account_clone] ? hash_data : hash_data.deep_symbolize_keys!
    end
    
    def transform_diff_calculation_data(model_data)
      # Since file was written with prod account id replacing it, so that it will not be shown as diff
      model_data.deep_symbolize_keys!
      transform_custom_fields(model_data)
    end

    def transform_data(hash_data, import_mapper_info)
      Rails.logger.info("===========change_fields_import_mapper_info: #{import_mapper_info[ITIL_FIELD_MODEL.to_sym].inspect} ====================")
      Rails.logger.info("===========status_import_mapper_info: #{import_mapper_info[STATUS_TYPE_MAP[ITIL_CHANGE_MODEL]].inspect} ====================")
      hash_data.deep_symbolize_keys!
      handle_sync_transform(hash_data,import_mapper_info)
      return hash_data if hash_data.empty?
      transform_pk_for_status_and_custom_field(hash_data,import_mapper_info)
      transform_json_column(hash_data) unless Thread.current[:sandbox_data_migration]
      hash_data
    end

    # this transformation is used to removed archive case and conflict cases as conflict case is unsolvable in this case
    def transform_diff_creation_data(diff_hash,model_class)
      state_flow = diff_hash[model_class.underscore]
      return diff_hash if state_flow.nil?
      discard_state_flow = []
      conflict_case = {}
      parent_id_mapping_added = {}
      existing_conflict_case = []
      conflict_data = state_flow[OPERATION_CONFLICT]
      state_flow[OPERATION_SYNC_ERROR] ||= {}
      existing_conflict_case = conflict_data.keys unless conflict_data.nil?
      deleted_status_list, prod_active_state_flow_ids = state_flow.key?(OPERATION_ADDED) ? get_deleted_itil_status_list(diff_hash) : []
      state_flow.each do |operation,data|
        data.each do |key,value|
          id = get_parent_id_from_file(key.to_s)
          is_conflict = false
          parent_id = nil
          case operation
            when OPERATION_MODIFIED
              if value[:status].nil?
                  discard_state_flow << id
                  data.delete(key)
              else
                next if value[:status].last.eql?(StateMachine::StateFlow::STATES[:archive])
                parent_id = Account.current.stateflows.where(id: id).select(:parent_id).first.parent_id
                is_conflict = filter_conflict_state_flows(operation,existing_conflict_case,conflict_data,value,parent_id) unless parent_id.nil?
              end
            when OPERATION_ADDED
              parent_id = value[:parent_id]
              parent_id_mapping_added[id] = (parent_id_mapping_added.key?(parent_id) ? parent_id_mapping_added[parent_id] : parent_id)
              next if  value[:status].eql?(StateMachine::StateFlow::STATES[:archive])
              if value[:status].eql?(StateMachine::StateFlow::STATES[:draft])
                discard_state_flow << id
                data.delete(key)
              else
                parent_id = parent_id_mapping_added[parent_id] unless parent_id_mapping_added[parent_id].nil?
                is_conflict = filter_conflict_state_flows(operation,existing_conflict_case,conflict_data,value,parent_id,deleted_status_list) unless Thread.current[:account_clone]
              end
            when OPERATION_CONFLICT
              data.delete(key) if value.keys.length == 1 && value.keys.first.eql?(:name)
              if (Account.current.v2_prod?) && value.key?(:status) && value[:status][0] == StateMachine::StateFlow::STATES[:draft] && (value[:status][1] == StateMachine::StateFlow::STATES[:active] || value[:status][1] == StateMachine::StateFlow::STATES[:inactive])
                state_flow[OPERATION_SYNC_ERROR][key] = {sync_error: I18n.t('js_translations.sandbox.state_machine/state_flow.sync_error1'), valid_sync_error: false, data: {model_class.underscore => value}}
                data.delete(key)
              end
          end
          if is_conflict
            value.delete(:sync_error) if value.key?(:sync_error)
            value[:parent_id] = parent_id_mapping_added[value[:id]] if parent_id_mapping_added[value[:id]].present? && Account.current.v2_prod?
            # In case of esm enabled we need to rely on prod_active_state_flow_ids to know if lifecycle in edited in prod also, hence we are checking for status in that list
            valid_sync_error = ((!(Account.current.v2_prod?)) ? true : (value[:parent_id].in?(prod_active_state_flow_ids) ? false : true))
            state_flow[OPERATION_SYNC_ERROR][key] = {sync_error: I18n.t('js_translations.sandbox.state_machine/state_flow.sync_error1'), valid_sync_error: valid_sync_error, data: {model_class.underscore => value}}
            discard_state_flow << id
            discard_state_flow << parent_id unless parent_id.nil?
            data.delete(key)
          end
        end
        state_flow[operation] = data.sort_by {|k,v| get_parent_id_from_file(k.to_s)}.to_h
      end
      conflict_map = parent_id_mapping_added.select {|k,v| v.in?(discard_state_flow)}
      conflict_map.each do |k,v|
        added_id = "#{k}.txt".freeze
        modified_id = "#{v}.txt".freeze
        if state_flow[OPERATION_ADDED].key?(added_id)
          state_flow[OPERATION_ADDED].delete(added_id)
          discard_state_flow << k
        end 
        if !state_flow[OPERATION_MODIFIED].nil? && state_flow[OPERATION_MODIFIED].key?(modified_id)
          parent_id = Account.current.stateflows.where(id: v).select(:parent_id).first.parent_id
          parent_id = "#{parent_id}.txt".freeze unless parent_id.nil?
          state_flow[OPERATION_MODIFIED].delete(modified_id)
            if !parent_id.nil? && state_flow[OPERATION_MODIFIED].key?(parent_id)
              state_flow[OPERATION_MODIFIED].delete(parent_id)
              discard_state_flow << parent_id
            end
        end
      end
      state_flow[OPERATION_CONFLICT] ||= {}
      state_flow[OPERATION_CONFLICT].each do |k,v| 
        v = v.except(:last_updated_user_id)
        state_flow[OPERATION_CONFLICT].delete(k) if v.empty?
      end
      state_flow[OPERATION_CONFLICT].merge!(conflict_case)
      diff_hash[model_class.underscore] = state_flow
      state_trans = diff_hash[STATE_TRANS_SYMBOL.to_s]
      return diff_hash if state_trans.nil?
      diff_hash[STATE_TRANS_SYMBOL.to_s] = filter_state_trans(diff_hash, discard_state_flow)
      diff_hash
    end

    private

    def handle_sync_transform(hash_data,import_mapper_info) 
      return hash_data unless @mod.eql?(STATE_FLOW_MODEL) && @operation.eql?(OPERATION_ADDED)
      parent_id = import_mapper_info[STATE_FLOW_MODEL.to_sym][hash_data[:parent_id]]
      hash_data[:parent_id] = parent_id if parent_id.present?
      hash_data
    end

    def transform_custom_fields(hash_data)
      return hash_data unless @mod.eql?(STATE_TRANSITION_MODEL)
      entry_criteria = hash_data[:entry_criteria]
      return hash_data if entry_criteria.nil?
      index_for_fields = entry_criteria.index { |x| x.key?(:fields) }
      fields_list = entry_criteria[index_for_fields][:fields] unless index_for_fields.nil?
      (fields_list || []).each do |field_id, value|
        value[:name] = transform_field_name(value[:name])
        fields_list[field_id] = value
      end

      # transform custom change planning fields
      hash_data[:entry_criteria].each do |criteria|
        custom_planning_field_criteria = !criteria.key?(:fields) && criteria[:name].present? && criteria[:name].starts_with?('cfp_')
        criteria[:name] = transform_field_name(criteria[:name]) if custom_planning_field_criteria
      end

      hash_data
    end

    def transform_field_name(field_name)
      return @field_transform_mapper[field_name] if @field_transform_mapper[field_name].present?
      name_split = field_name.split('_')
      account_id = account_id_to_replace(Account.current, name_split.last)
      account_id ? replace_account_id(account_id, name_split) : field_name
    end

    def account_id_to_replace(account, field_account_id)
      return unless account.is_sandbox?
      if Thread.current[:sandbox_pk_transform] && field_account_id == account.prod_account_id.to_s
        account.id
      elsif field_account_id == account.id.to_s
        account.prod_account_id
      end
    end

    def replace_account_id(account_id, name_split)
      name_split[0..-2].push(account_id).join('_')
    end

    def transform_pk_for_status_and_custom_field(hash_data,import_mapper_info)
      handle_transform_state_flow(hash_data,import_mapper_info)
      handle_transform_state_trans(hash_data,import_mapper_info)
    end

    def handle_transform_state_flow(hash_data,import_mapper_info)
      return hash_data unless @mod.eql?(STATE_FLOW_MODEL)
      hash_data[:state_properties] = transform_state_properties(hash_data[:state_properties],import_mapper_info) unless hash_data[:state_properties].nil?
      hash_data[:state_list] = transform_state_list(hash_data[:state_list],import_mapper_info) unless hash_data[:state_list].nil?
      hash_data
    end

    def transform_state_properties(state_properties,import_mapper_info)
      state_properties = JSON.parse(state_properties) if state_properties.instance_of?(String)
      field_lock_config = state_properties[:field_lock_config]
      unless field_lock_config.nil?
        field_lock_config.keys.each do |status|
          Rails.logger.info("===========status_import_mapper_info for status:#{status} ====================")
          new_pk = import_mapper_info[STATUS_TYPE_MAP[ITIL_CHANGE_MODEL]][status.to_s.to_i] if import_mapper_info[STATUS_TYPE_MAP[ITIL_CHANGE_MODEL]].present?
          field_lock_config[new_pk] = field_lock_config.delete(status) if new_pk.present?
          status = new_pk if new_pk.present?
          fields = field_lock_config[status]
          next if fields.length.eql?(0)
          for i in 0..fields.length
            Rails.logger.info("===========fields_import_mapper_info for fields:#{fields[i]} ====================")
            new_pk = import_mapper_info[ITIL_FIELD_MODEL.to_sym][fields[i]] if import_mapper_info[ITIL_FIELD_MODEL.to_sym].present?
            fields[i] = new_pk if new_pk.present?
          end
          field_lock_config[status] = fields
        end
      end
      state_properties
    end

    def transform_state_list(state_list,import_mapper_info)
      state_list = JSON.parse(state_list) if state_list.instance_of?(String)
      unless state_list.nil?
         for i in 0..state_list.length
          new_pk = import_mapper_info[STATUS_TYPE_MAP[ITIL_CHANGE_MODEL]][state_list[i]] if import_mapper_info[STATUS_TYPE_MAP[ITIL_CHANGE_MODEL]].present?
          state_list[i] = new_pk if new_pk.present?
         end
      end
      state_list
    end

    def handle_transform_state_trans(hash_data,import_mapper_info)
      Rails.logger.info "handle_transform_state_trans ::: hash_data ::: #{hash_data.inspect}"
      return hash_data unless @mod.eql?(STATE_TRANSITION_MODEL)
      itil_status_mapper = import_mapper_info[STATUS_TYPE_MAP[ITIL_CHANGE_MODEL]]
      new_to_state_pk = itil_status_mapper[hash_data[:to_state]] if itil_status_mapper.present?
      hash_data[:to_state] = new_to_state_pk if new_to_state_pk.present?
      new_from_state_pk = itil_status_mapper[hash_data[:from_state]] if itil_status_mapper.present?
      hash_data[:from_state] = new_from_state_pk if new_from_state_pk.present?
      entry_criteria = hash_data[:entry_criteria]
      return hash_data  if entry_criteria.nil?
      if Thread.current[:sandbox_data_migration] && (entry_criteria.class.eql?(String) || entry_criteria == 'null')
        entry_criteria = JSON.parse(entry_criteria)
        entry_criteria.map { |x| x.deep_symbolize_keys! }
      end
      index_for_fields = entry_criteria.index { |x| x.keys.include?(:fields)}
      fields_list = {}
      fields_list = entry_criteria[index_for_fields][:fields] unless index_for_fields.nil?
      unless fields_list.empty?
        fields_list.keys.each do |k|
          new_pk = import_mapper_info[ITIL_FIELD_MODEL.to_sym][k.to_s.to_i]
          fields_list[new_pk.to_s] = fields_list.delete(k) if new_pk.present?
          # add field data.
        end
        entry_criteria[index_for_fields][:fields] = fields_list
      end
      hash_data
    end

    def transform_json_column(hash_data)
      hash_data.deep_symbolize_keys!
      column_list = JSON_MODEL_LIST[@mod.to_s]
      column_list.each do |name|
        hash_data[name] = hash_data[name].to_json unless hash_data[name].nil? || hash_data[name].instance_of?(String)
      end
      hash_data
    end

    def get_deleted_itil_status_list(diff_hash)
      sandbox_status_list = []
      itil_status_list_prod = []
      current_account = Account.current
      prod_active_state_flow_ids = []
      itil_status = diff_hash[ITIL_STATUS_MODEL.underscore]
      added_itil_status = itil_status[OPERATION_ADDED] unless itil_status.nil?
      is_prod = current_account.is_prod?
      if is_prod
        itil_status_list_prod = get_itil_status_name.keys
        prod_active_state_flow_ids = current_account.stateflows.where.not(status: StateMachine::StateFlow::STATES[:archive]).ids
        Sharding.select_sandbox_shard do
          Account.fetch_by_id(current_account.sandbox_account_id).make_current
          sandbox_status_list = get_itil_status_name.keys
        end
      else
        sandbox_status_list = get_itil_status_name.keys
        Sharding.select_shard_of(current_account.prod_account_id) do
          sb_account = Account.fetch_by_id(current_account.prod_account_id).make_current
          ActsAsTenant.current_tenant = sb_account
          itil_status_list_prod = get_itil_status_name.keys
          prod_active_state_flow_ids = sb_account.stateflows.where.not(status: StateMachine::StateFlow::STATES[:archive]).ids
        end
      end
      added_itil_status.each {|k,v| sandbox_status_list.delete(v[:status_id]) if v[:status_id].in?(sandbox_status_list)}
      sandbox_status_list = sandbox_status_list - itil_status_list_prod
      current_account.make_current
      ActsAsTenant.current_tenant = current_account
      return sandbox_status_list, prod_active_state_flow_ids
    end

    def filter_conflict_state_flows(operation,existing_conflict_case,conflict,value,parent_id,deleted_status_list=nil)
      is_conflict = false
      conflict_id = "#{parent_id}.txt"
      if !parent_id.nil? && conflict_id.in?(existing_conflict_case)
          value[:sync_error] = I18n.t('js_translations.sandbox.state_machine/state_flow.sync_error1')
          conflict.delete(conflict_id)
      elsif operation.eql?(:added)
        deleted_status = value[:state_list] & deleted_status_list
        value[:sync_error]= deleted_status unless deleted_status.empty?
      end
      is_conflict = true if value.key?(:sync_error)
      is_conflict
    end

    def filter_state_trans(diff_hash, discard_state_flow)
      state_trans = diff_hash[STATE_TRANS_SYMBOL.to_s]
      state_trans.each do |operation,data|
        data.each do |key,value|
          parent_id = get_parent_id_from_file(key.to_s)
          if "#{parent_id}.txt".in?(diff_hash[STATE_FLOW_MODEL.underscore][OPERATION_SYNC_ERROR].keys)
            diff_hash[STATE_FLOW_MODEL.underscore][OPERATION_SYNC_ERROR]["#{parent_id}.txt"][:data][STATE_TRANS_SYMBOL.to_s] ||= []
            diff_hash[STATE_FLOW_MODEL.underscore][OPERATION_SYNC_ERROR]["#{parent_id}.txt"][:data][STATE_TRANS_SYMBOL.to_s] << data.delete(key)
          elsif parent_id.in?(discard_state_flow)
            data.delete(key)
          end
        end
      end
      state_trans
    end

end
