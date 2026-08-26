class Sandbox::Decorator::StateFlowTemplate

    include Sandbox::Constants
    include Sandbox::Utils
 
    def decorate_data(diff)
      @added_state_flow = {}
      added_data = diff[STATE_FLOW_SYMBOL].delete(OPERATION_ADDED)
      handle_added_data(added_data,diff[STATE_FLOW_SYMBOL]) if added_data
      modified_data = diff[STATE_FLOW_SYMBOL][OPERATION_MODIFIED]
      modified_data = diff[STATE_FLOW_SYMBOL][OPERATION_CONFLICT] if Account.current.v2_prod?
      handle_modified_data(modified_data) if modified_data
    end

    private

    def handle_modified_data(data)
      data.each do |k,v|
        if !v[:status].nil? && v[:status].last.eql?(StateMachine::StateFlow::STATES[:archive])
          data.delete(k)
        else
          handle_state_trans(v)
        end
      end
      data
    end

    def handle_state_trans(data)
      state_trans_key = data.select { |key,value| key.eql?(STATE_TRANS_SYMBOL) }
      unless state_trans_key.empty?
        state_trans_data = state_trans_key[STATE_TRANS_SYMBOL]
        if state_trans_data.key?(OPERATION_MODIFIED) || (state_trans_data.key?(OPERATION_CONFLICT) && Account.current.v2_prod?)
          state_trans_data = Account.current.v2_prod? ? state_trans_data[OPERATION_CONFLICT] : state_trans_data[OPERATION_MODIFIED]
          state_trans_data.each do |key,value|
            id = get_parent_id_from_file(key.to_s)
            next if value.key?(:from_state)
            trans =StateMachine::StateTransition.find(id)
            state_trans_data[key] = {from_state: trans.from_state,to_state: trans.to_state}
          end
        end
      end
    end

    def handle_added_data(data,stateflow_data)
      parent_id_mapping_added = {}
      column =  JSON_MODEL_LIST[STATE_FLOW_MODEL] + [:status]
      data.each do |k,v|
        id = get_parent_id_from_file(k.to_s)
        parent_id = v[:parent_id]
        parent_id_mapping_added[id] = (parent_id && parent_id_mapping_added.key?(parent_id) ? parent_id_mapping_added[parent_id] : parent_id)
        unless v[:status].eql?(StateMachine::StateFlow::STATES[:archive])
          if parent_id.nil?
            stateflow_data[OPERATION_ADDED] ||= {}
            stateflow_data[OPERATION_ADDED][k] = v
          else
              parent_id = parent_id_mapping_added[parent_id] unless parent_id_mapping_added[parent_id].nil?
              if parent_id
                v_m = get_diff_data(parent_id,v,column)
                if v_m.present?
                  stateflow_data[OPERATION_MODIFIED] ||= {}
                  stateflow_data[OPERATION_MODIFIED][k] = v_m
                else
                  #handling case when lifecycle is added in sandbox only
                  stateflow_data[OPERATION_ADDED] ||= {}
                  stateflow_data[OPERATION_ADDED][k] = v
                end
              end
          end
        end
        data.delete(k)
      end
      stateflow_data
    end

    def get_diff_data(parent_id,data,column)
      diff = {}
      account = Account.current
      prod_account_id  = account.is_prod?  ? account.id : account.prod_account_id
      Sharding.select_shard_of(prod_account_id) do
        Account.fetch_by_id(prod_account_id).make_current
        ActsAsTenant.current_tenant = Account.current
        parent_state_flow = Account.current.stateflows.where(id: parent_id).first
        return unless parent_state_flow.present?
        diff = parent_state_flow.attributes.deep_symbolize_keys!.slice(*column)
        diff.each do |key,value|
          unless value.nil?
            value = JSON.parse(value) if value.is_a?(String)
            value.deep_symbolize_keys! if value.is_a?(Hash)
            value.each {|k| k.symbolize_keys!} if key.eql?(:condition_data)
            unless value.eql?(data[key])
                diff[key] = [value,data[key]] 
            else
                diff.delete(key)
            end
          else
            diff[key] = [nil,data[key]] unless data[key].nil?
          end
        end
        diff[STATE_TRANS_SYMBOL] = get_trans_diff(parent_state_flow,data[STATE_TRANS_SYMBOL])
      end
      diff
    ensure
      Account.reset_current
      account.make_current
      ActsAsTenant.current_tenant = Account.current
    end

    def get_trans_diff(parent_state_flow,existing_trans)
      state_trans = {OPERATION_MODIFIED => {},OPERATION_ADDED => {},OPERATION_DELETED => {}}
      temp_state_map = {}
      existing_trans[:added].each do |k,v| 
        key = "#{v[:from_state]}#{v[:to_state]}".freeze
        temp_state_map[key] = k
      end
      parent_state_trans = parent_state_flow.state_transitions.all.to_a.map(&:serializable_hash)
      parent_state_trans.each do |state_tran|
        state_tran.deep_symbolize_keys!
        key = "#{state_tran[:from_state]}#{state_tran[:to_state]}".freeze
        if temp_state_map.key?(key)
            existing_entry_criteria = existing_trans[OPERATION_ADDED][temp_state_map[key]][:entry_criteria]
          unless state_tran[:entry_criteria].eql?(existing_entry_criteria)
            state_trans[OPERATION_MODIFIED][temp_state_map[key]] = {from_state: state_tran[:from_state],to_state: state_tran[:to_state]}
          end
          temp_state_map.delete(key)
        else
          state_trans[OPERATION_DELETED][:"#{state_tran[:id]}.txt"] = state_tran
        end
      end
      temp_state_map.each do |k,v|
        state_trans[OPERATION_ADDED][v] = existing_trans[OPERATION_ADDED][v]
      end
      state_trans
    end
   
end