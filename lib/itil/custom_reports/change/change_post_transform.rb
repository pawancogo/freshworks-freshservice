module Itil::CustomReports::Change::ChangePostTransform
	private
	include Itil::CustomReports::Constants::ChangeConstants
	
	 def fetch_equivalents key,value,item_obj=nil
 		case key
				when :requester
					 return item_obj.nil? ? (@requester_map ? @requester_map[value.to_i] : Account.current.users.find_by(id: value).try(:name)) : item_obj.requester.try(:name)
				when :agent
					return @agent_map ?  @agent_map[value.to_i] : Account.current.agents_from_cache.find{|i| i[:user_id] == value.to_i}.try(:name)
				when :group
					return @group_map ?  @group_map[value.to_i] : Account.current.groups_from_cache.find{|i| i[:id] == value.to_i}.try(:name)
				when :priority
					return Itil::ChangeConstants::PRIORITY_NAMES_BY_KEY[value.to_i].try(:capitalize) 
				when :impact
					return I18n.t(Itil::ChangeConstants::IMPACT_NAMES_BY_KEY[value.to_i])
				when :status
					return @status_map ? @status_map.key(value.to_i) : Hash[*Itil::Status.itil_status_names_from_cache(Account.current, "change").flatten].key(value.to_i)
				when :risk
					return I18n.t(Itil::ChangeConstants::RISK_NAMES_BY_KEY[value.to_i])
				when :change_type
					return Itil::ChangeTypeUtils.change_type_name(value.to_i)
				when :approval_status
					return Itil::Approval::translate_approval_name(Itil::Approval::APPROVAL_NAMES_BY_KEY[value.to_i]) 	
				when :time_to_close_in_chrs		
					return value.present? ? sprintf("%g",(value.to_f/(3600)).round(2)) : value 
				when :subject,:description,:closed_at
					item_obj.try(key.to_sym)
				when :assigned_at				
					return item_obj.nil? ? value : item_obj.change_state.assigned_at 
				when :release_id
					item_obj.release.try(:display_id)
				else 
					return value
 		end
 	end

 	def fetch_color attribute,key
		case attribute
			when :priority
				return Itil::ChangeConstants::PRIORITY_COLOR_BY_KEY[key]
			when :impact
				return Itil::ChangeConstants::IMPACT_COLORS_BY_SYMBOL[key]
			when :risk
				return Itil::ChangeConstants::RISK_COLOR_BY_KEY[key]
			when :change_type
				return Itil::ChangeTypeUtils.type_color_code(key)
			when :approval_status
				return Itil::Approval::APPROVALS_STATUS_COLOR_BY_KEY[key]
			else 
				return nil	
		end
	end	

end