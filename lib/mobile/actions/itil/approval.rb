module Mobile::Actions::Itil::Approval

  def to_mob_json(options = {})
    options[:include] = {               
                :member => {:only => [:id,:name,:email], :methods => [:avatar_url]},
                :delegatee => {:only => [:id,:name] } 
              }  if options[:include].nil?
    options[:methods] = [:remark_delegatees, :approval_jwt_token, :approvable_ws_info]
    self.approval_type = Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone) if approval_type.nil? || approval_type.zero?
    as_json(options)
  end 
   

  def to_mob_json_update(options = {})      	
  	options[:only] = [:id,:approval_status,:updated_at] if options[:only].nil?
  	options[:methods] = [:last_remark]
    as_json(options)
  end 

  def to_mob_json_public(options = {})    
    options[:methods] = [:remark_delegatees]    
    options[:include] = public_approvable_json
    options[:tailored_json] = true
    as_json(options)
  end

  def to_mob_public_approval_json(options = {})
    options[:tailored_json] = true
    options[:methods] = [:remark_delegatees]
    options[:include] = public_approvable_mob_json
    as_json(options)
  end
  #shouldn't be used here after, use to_mob_json_index instead
  def to_mob_json_list(options = {})        
    options[:only]    = [:id,:approvable_type,:approvable_id,:delegatee_id, :created_at, :updated_at]
    options[:methods] = [:approval_jwt_token, :approvable_ws_info]
    options[:include] = public_approvable_list_json
    options[:tailored_json] = true
    as_json(options)
  end   

  def to_mob_json_index(options = {})        
    options[:only]    = [:id,:approvable_type,:approvable_id,:delegatee_id, :created_at, :updated_at]
    options[:methods] = [:approval_jwt_token]
    options[:include] = {:member =>  {:only => [:id,:name] } }
    options[:tailored_json] = true
    as_json(options)
  end   

  def last_remark
  	self.remark.last
  end

  def approvable_ws_info
    WorkspaceBlueprint.render_as_hash(approvable.workspace, view: :workspace_association)
  end

  def remark_delegatees    
    delegatees_array = []
    delegatee_ids = self.remark.select {|remark| remark[3]}.map{|remark| remark[3][:delegatee_id]}.uniq   if self.remark  
    delegatees  =  account.users.select("id,name,email").where(id: delegatee_ids) if delegatee_ids && delegatee_ids.count > 0
    delegatees_array = delegatees.collect { |delegatee| { :id => delegatee.id, :name => delegatee.name, :email => delegatee.email }} if delegatees
    delegatees_array
  end

  def approval_jwt_token
      if approval_requested? && User.current
        if (User.current.id == member_id)
            return generate_jwt_token
        elsif (User.current.id == delegatee_id)
            return generate_jwt_token(true)
        end
      end
     
      return nil
  end

  def public_approvable_mob_json
    approvable = self.approvable
    if approvable.is_a?(Helpdesk::Ticket)
      { approvable: Mobile::Actions::Ticket:: PUBLIC_APPROVABLE_MOB_JSON }
    else
      { approvable: Mobile::Actions::Change:: PUBLIC_APPROVABLE_MOB_JSON }
    end
  end

  def public_approvable_json    
    approvable_json = {}
    if self.approvable.is_a?(Helpdesk::Ticket)       
      approvable_json = { :approvable => Mobile::Actions::Ticket::PUBLIC_APPROVABLE_DETAIL }
    elsif self.approvable.is_a?(Itil::Change)
      approvable_json = { :approvable => Mobile::Actions::Change::PUBLIC_APPROVABLE_DETAIL }
      approvable_json[:approvable][:planning_details] = Mobile::Actions::Change::PLANNING_DETAILS_JSON
      approvable_json
    end
  end
  
  #not used except "to_mob_json_list",and soon to be deprecated [Dont-use]
  def public_approvable_list_json    
    approvable_json = {}
    approvable_json[:member] = {:only => [:id,:name] } 
    if self.approvable.is_a?(Helpdesk::Ticket) 
      approvable_json[:approvable] = {
                                        :only    => [ :id, :display_id],
                                        :methods => [ :human_display_id,:first_requested_item_name,:requested_items_count],
                                        :include => {
                                            :requester => {
                                              :only => [ :name, :id],
                                              :methods => [ :avatar_url] }
                                            },                                  
                                      }                        
    end
    
    approvable_json
  end

end
