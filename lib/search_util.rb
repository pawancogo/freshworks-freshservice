# encoding: utf-8
module SearchUtil

	DEFAULT_SEARCH_VALUE = "1"
	
	RESTRICTED_CLASSES = [ User ]

  def solution_visibility
  	if current_user
  		if current_user.agent?
  			Solution::Constants.visibility_names_by_key.keys
  		else
  			contact_solution_visibility
  		end
  	else
  		[ Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone] ]
  	end
  end

  def self.es_filter_key(query, wildcard=true)
    query.strip!
    query.gsub!(/([\(\)\[\]\{\}\?\\\"!\^\+\-\*\/:~])/,'\\\\\1')
    query = "#{query}*" if wildcard
    query
  end

  def self.es_exact_match?(query)
    !query.blank? and ( query.start_with?('<', '"') && query.end_with?('>', '"') )
  end

  def self.es_filter_exact(query)
    query = "#{query.gsub(/^<|>$/,'').strip}" unless query.blank?
    query
  end

  def self.construct_freshquery_with_workspace_id(search_string, workspace_id)
    freshquery = ""
    if search_string.present? && workspace_id.present?
      freshquery += "~@all:'#{search_string}' and workspace_id: #{workspace_id}"
    elsif search_string.present?
      freshquery += "~@all:'#{search_string}'"
    elsif workspace_id.present?
      freshquery += "workspace_id: #{workspace_id}"
    end
    freshquery.strip
  end

  private

  	def contact_solution_visibility
  	  [ Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone], 
        Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:logged_users] ]
  	end

end