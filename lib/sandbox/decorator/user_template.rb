class Sandbox::Decorator::UserTemplate

    include Sandbox::Handler::DiffDecorator

    def decorate_data(diff)
      handle_custom_field_data(diff)
      decorate_agent_file_names(diff[:agent])
      move_agents_to_agent_bucket(diff)
      workspace_p(diff)
      diff
    end

    private

    def handle_custom_field_data(diff)
      current_account = Account.current
      manager = current_account.contact_form.fields.detect { |f| f.name == "reporting_manager" }
      manager_column = ContactFieldData.reporting_manager
      manager.column_name = manager_column
      fields = current_account.contact_form.fields.select { |cf| cf.custom_field? }
      fields << manager
      diff[:user].each do |operation_type, user_info|
        user_info.each do |file, data|
          data[:language] = resolve_language(data[:language]) if data[:language]
        end
      end
    end

    def resolve_language(language_changes)
      language_map = Language::AVAILABLE_LOCALES_WITH_ID
      language_key = language_map.keys
      if language_changes.is_a?(Array) && (language_changes-language_key).empty?
        [language_map[language_changes[0]][1], language_map[language_changes[1]][1]]
      else
        language_changes.in?(language_key) ? language_map[language_changes][1] : language_changes 
      end
    end

    def move_agents_to_agent_bucket(diff)
      diff_map = {}
      diff[:user].each{|k,v| v.keys.each{|a| diff_map[a.to_s.split(".")[0].to_i] = k }}
      agent_list = Agent.where(user_id: diff_map.keys).pluck(:user_id, :id).to_h
      agent_list.each do |user_id, agent_id|
        type = diff_map[user_id]
        key = "#{user_id}.txt".to_sym
        agent_key = "#{agent_id}.txt".to_sym
        agent_info = search_user_in_agent(diff[:agent], agent_key) if diff[:agent]
        if agent_info.present?
          agent_info.merge!(diff[:user][type].delete(key))
          agent_info[:user_id] = user_id
        else
          diff[:agent][type] ||= {}
          diff[:agent][type][agent_key] = diff[:user][type].delete(key)
          diff[:agent][type][agent_key][:user_id] = user_id
        end
      end
    end

    def search_user_in_agent(agent_diff, agent_key)
      agent_diff.select do |operation, file_info|
        file_info.select do |file_name, content|
          return content if file_name.eql?(agent_key)
        end
      end
      {}
    end

    def decorate_agent_file_names(agent_diff)
      agent_diff.each do |operation, details|
        details.keys.each do |file_name|
          agent_id = get_id_from_file(file_name.to_s)
          details["#{agent_id}.txt".to_sym] = details.delete(file_name)
        end
      end
    end

    def workspace_p(diff)
      diff[:agent] ||= {}
      agent_id_map = {}
      workspace_name_map = Account.current.workspaces.pluck(:display_id, :name).to_h
      diff[:workspace_privilege].each do |operation_type, wp_info|
        next if operation_type == :conflict
        diff[:agent][:modified] ||= {}
        wp_info.each do |_wp_id, data|
          user_id = data[:user_id]
          agent_id = agent_id_map[user_id] || Account.current.agents.find_by(user_id: data[:user_id])&.id
          next if agent_id.blank?
          agent_id_map[user_id] = agent_id if agent_id_map[user_id].blank?
          agent_id = "#{agent_id}.txt"
          diff[:agent][:modified][agent_id] ||= {user_id: user_id}
          diff[:agent][:modified][agent_id][:workspace_privilege] ||= {}
          diff[:agent][:modified][agent_id][:workspace_privilege][operation_type] ||= [[], []]
          diff[:agent][:modified][agent_id][:workspace_privilege][operation_type][1] << workspace_name_map[data[:workspace_id]] if operation_type == :added
          diff[:agent][:modified][agent_id][:workspace_privilege][operation_type][0] << workspace_name_map[data[:workspace_id]] if operation_type == :deleted
       end
      end
      diff
    end
end

