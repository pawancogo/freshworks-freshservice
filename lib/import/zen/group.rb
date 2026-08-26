module Import::Zen::Group
  class GroupProp < Import::FdSax
    element :name
    element :id, as: :import_id
  end

  def save_group(group_xml)
    group_prop = GroupProp.parse(group_xml)
    BaseRedis::SpamWatcher.incr_value_of_hash_key(Import::Constants.import_status_hash, 'total_groups')
    group = @current_account.groups.find_by("import_id = #{group_prop.import_id.to_i} OR name = '#{group_prop.name}'")
    if group
      group.update(group_prop.to_hash)
    else
      @current_account.groups.create(group_prop.to_hash)
      BaseRedis::SpamWatcher.incr_value_of_hash_key(Import::Constants.import_status_hash, 'completed_groups')
    end
  end
end
