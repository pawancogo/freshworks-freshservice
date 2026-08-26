module Itil::CustomReports::PropertiesHelper

  def get_department_list limit=nil
  	query = "select id,name from itil_departments where account_id = #{Account.current.id} "
  	query.concat("LIMIT #{limit}") if limit.present?
    ActiveRecord::Base.connection.execute(query) .collect{|item| item}
  end

  def get_location_list limit=nil
  	if limit.present?
  		query = "select id,name from cmdb_locations where account_id = #{Account.current.id} LIMIT #{limit} "
	 	locations = ActiveRecord::Base.execute(query) .collect{|item| item}
	 else
	    locations = Cmdb::Location.get_locations(Account.current)
	    locations.delete_at(0)
	 end
	 locations
  end

end