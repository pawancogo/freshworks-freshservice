class Sandbox::Decorator::GroupTemplate

  def decorate_data(diff)
    move_groups_to_cab_bucket(diff)
    add_user_id_to_agent_group(diff) if diff.dig(:group, :modified).present? || (Account.current.v2_prod? && diff.dig(:group, :conflict).present?)
  end

  def move_groups_to_cab_bucket(diff)
    diff_map = {}
    diff[:group].each{|k,v| v.keys.each{|a| diff_map[a.to_s.split(".")[0].to_i] = k }}
    cab_list = Account.current.cabs.pluck(:id)
    cab_list.each do |cab_id|
      type = diff_map[cab_id]
      next unless type
      key = "#{cab_id}.txt".to_sym
      diff[:"itil/cab"][type] ||= {}
      diff[:"itil/cab"][type][key] = diff[:group][type].delete(key)
    end
  end

  def add_user_id_to_agent_group(diff)
    group_ids = []
    diff_data = (Account.current.v2_prod? ? diff.dig(:group, :conflict) : diff.dig(:group, :modified))
    return diff if diff_data.blank?
    diff_data.keys.each { |a| group_ids << a.to_s.split(".")[0].to_i }
    group_agent_group_mapping = Account.current.agent_groups.where(group_id: group_ids).group_by(&:group_id)
    group_agent_group_mapping.each do |group_id, agent_groups|
      agent_group_modified_diff = (Account.current.v2_prod? ? diff_data[:"#{group_id}.txt"].dig(:agent_group, :conflict) : diff_data[:"#{group_id}.txt"].dig(:agent_group, :modified))
      next unless agent_group_modified_diff.present?
      agent_groups.each do |agent_group|
        ag_info = agent_group_modified_diff[:"#{agent_group.id}.txt"]
        if ag_info.present?
          user_id = agent_group.user_id
          ag_info.merge!(user_id: user_id)
          @mapper_data[:user][user_id] = Account.current.users.find_by(id: user_id).name unless @mapper_data[:user][user_id].present?
        end
      end
    end
  end
end