# encoding: utf-8
module Asset::CiAttributeFetcher

  def dept_vs_user(department_id = nil)
    department_users = @account.departments.includes(:department_users)
    department_users = department_users.where(id: department_id) if department_id.present?
    department_users.each do |dept|
      @dept_vs_user[dept.id] = dept.department_users.map(&:user_id)
    end
  end

  def get_assigned_on(field_value, ci)
    if !field_value.blank?
    	get_formatted_date(field_value, 'default_assigned_on')
    else
      ci ? ci.assigned_on : nil
    end
  end

  def get_end_of_life(field_value, config_item)
    if field_value.present?
      get_formatted_date(field_value, 'default_end_of_life')
    else
      config_item ? config_item.end_of_life : nil
    end
  end

  def get_impact(field_value, ci)
    if !field_value.blank?
      field_value = field_value.downcase
      @format.nil? ? (@impact_constants.key(field_value).nil? ? @impact_constants.key('low') : @impact_constants.key(field_value)) : 
      (@impact_constants[field_value.to_i].nil? ? @impact_constants.key('low') : field_value)
    else
      ci ? ci.impact : @impact_constants.key('low')
    end
  end

  def get_usage_type(field_value, ci)
    unless field_value.blank?
      field_value = field_value.downcase
      @usage_type_constants.key(field_value) ||  @usage_type_constants.key('permanent')
    else
      ci ? ci.usage_type : @usage_type_constants.key('permanent')
    end
  end

  def get_location_id(entry)
    return nil if entry.blank?
 	  location = Sharding.run_on_replica { @account.cmdb_locations.find_by(name: entry) }
    location ? location.id : (@format.nil? ? (raise Asset::Error::ImportError.new("invalid_location")) : nil)
  end  

  def get_group_id(entry)
    return nil if entry.blank?
    if @format.nil? #Handling import
      @group_name_vs_id ||= @account.groups_from_cache.each_with_object({}){ |d,r| r[d[:name].downcase] = d[:id] }
      return (@group_name_vs_id[entry.downcase] || (raise Asset::Error::ImportError.new("invalid_group")))
    else #Handling mobile
      @account.groups.find_by(id: entry.to_i).try(:id)
    end
  end

  def get_workspace_id(entry)
    return nil if entry.blank?
    if @format.nil? # Handling import
      entry.strip!
      @workspace_name_vs_id ||= @account.workspaces.visible.each_with_object({}) { |d, r| r[d[:name].downcase] = d[:display_id] }
      return (@workspace_name_vs_id[entry.downcase] || (raise Asset::Error::ImportError.new("invalid_workspace")))
    else # Handling mobile
      @account.workspaces.visible.find_by(display_id: entry.to_i).try(:display_id)
    end
  end

  def get_department_id(entry)
    return nil if entry.blank?
    dept = @format.nil? ? @account.departments.find_by(name: entry) : @account.departments.find_by(id: entry)
    dept.nil? ? ( @format.nil? ? create_department({:name => entry}) : nil) : dept.id

  end

  def get_user(entry, is_agent = false)
    return nil if entry.blank?
    if @format.nil? && !(entry =~ /(\A[-A-Z0-9.'’_&%=+]+@(?:[A-Z0-9\-]+\.)+(?:[A-Z]{2,10})\z)/i)
      raise Asset::Error::ImportError.new(is_agent ? "invalid_managed_by" : "invalid_used_by")
    end
    user = @format.nil? ? @account.user_emails.user_for_email(entry) : @account.all_users.find_by(id: entry)
    if is_agent
      if user && user.is_agent
        return user.id
      elsif user
        @format.nil? ? (raise Asset::Error::ImportError.new("user_is_not_an_agent")) : nil
      else
        return @account.reached_agent_limit? ? nil : create_user(@import_user, {:user => {:name => entry.split("@")[0], :email => entry} } , true) if @format.nil?
      end
    else
      if user
        return user.id
      else
        return create_user(@import_user, {:user => {:name => entry.split("@")[0], :email => entry} }) if @format.nil? 
      end
    end
  end

  def get_salvage(entry)    
    return nil if entry.blank?  
    entry.match(/[^0-9.]/) || (entry.match(/\d{9}\.|\.\d{3}/) ? (raise Asset::Error::ImportError.new(@format.nil? ? "invalid_salvage" : I18n.t("cmdb.items.new.invalid_salvage"))) : entry.to_f)
  end

   def get_depreciation_id(entry)
    return nil if entry.blank?     
    depreciation = Sharding.run_on_replica do
      @format.nil? ? @account.cmdb_depreciations.find_by(name: entry) : @account.cmdb_depreciations.find_by(id: entry)
    end
    depreciation ? depreciation.id : (raise Asset::Error::ImportError.new(@format.nil? ? "invalid_depreciation" : I18n.t("cmdb.items.new.invalid_depreciation")))
  end 

  def create_department(params)
    begin
      dept = @account.departments.build(params)
      dept.save!
      @dept_vs_user[dept.id] = []
      dept.id
    rescue => err
      NewRelic::Agent.notice_error(err)
      raise err.message
    end
  end

  def create_user(import_user, params, is_agent = false)
    is_agent ? (raise Asset::Error::ImportError.new("no_add_agent_priv") unless @manage_user) : (raise Asset::Error::ImportError.new("no_add_user_priv") unless @manage_contact)
    begin
      user = UserCreateService.new({user_params: params[:user]}).call
      user.make_agent if is_agent
      user.id
    rescue => err
      NewRelic::Agent.notice_error(err)
      raise err.message
    end
  end

  def set_dept_user_attributes
    return if @format && @data_hash[:department_id].blank? && @data_hash[:user_id].blank?
    dept_id = @item_args[:department_id]
    user_id = @item_args[:user_id]
    if !dept_id.blank? && !user_id.blank?
      unless dept_user_association_present?
        create_dept_user_association({:department_id => dept_id, :user_id => user_id}) 
      end
    end
  end

  #salvage & depreciation are added/Updated Only Via mobile app for now
  def set_cost_attributes    
    cost_field_name = @validate_fields["default_cost"]
    cost = @item_args[:level_field_attributes][cost_field_name]
    salvage = @item_args[:salvage]
    depreciation_id = @item_args[:depreciation_id]

    unless ( ( !salvage && !depreciation_id) || (salvage && depreciation_id && cost) )  
      raise Asset::Error::ImportError.new(@format.nil? ? "cost_sal_dep_required" : I18n.t("cmdb.items.new.cost_sal_dep_required"))
    end

    if( cost && salvage && cost < salvage)
      raise Asset::Error::ImportError.new(@format.nil? ? "cost_greater_salvage" : I18n.t("cmdb.depreciation.cost_greater_than_salvage"))
    end

  end
   
  private

  def create_dept_user_association(params)
    begin
      dept_user = @account.department_users.build(params)
      dept_id = params[:department_id]
      user_id = params[:user_id]
      dept_user.save!
      @dept_vs_user[dept_id] << user_id
    rescue => err
      NewRelic::Agent.notice_error(err)
      nil
    end
  end

  def dept_user_association_present?
    if @format.present?
      @account.department_users.exists?(department_id: @item_args[:department_id], user_id: @item_args[:user_id])
    else
      @dept_vs_user[@item_args[:department_id]].include?(@item_args[:user_id])
    end
  end

end
