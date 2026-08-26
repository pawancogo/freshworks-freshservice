# encoding: utf-8
#Module for common utility API methods (DRY...)
module ApiHelperMethods

  def convert_query_to_conditions(query_str)
    query =[]
    conditions = query_str.split(/\s/)
    return query if conditions.nil? || conditions.size < 3
    if ALLOWED_QUERY_COLUMNS.include?(conditions[0]) && conditions[1].match(/(like|is)/)
      value = validate(conditions[2],conditions[0])
      # Need to bring in when contact merge UI is enabled for all to check all emails of a user
      # fix_for_multiple_emails(conditions) if conditions.include?("email") 
      query[0] = "#{conditions[0]} #{OPERATORS[conditions[1]]} ?"
      query[1] = (conditions[1] == "like") ? "%#{value}%" : "#{value}"
      query
    else
      render body: "Error: Unsupported key passed. Supported keys are #{ALLOWED_QUERY_COLUMNS.join(',')}", status: :bad_request and return
    end
  end

  def validate(value,column)
    if value.match(COLUMNS_REGEX[column]).nil?
      render body: "Error : Invalid value passed for #{column}", status: :bad_request and return
    else 
      value.match(COLUMNS_REGEX[column])[0]
    end
  end

  #white listed colums.
  ALLOWED_QUERY_COLUMNS = %w[email phone mobile customer_id external_id company_id]

  #operator conversion
  OPERATORS = { "is" => "=", "like" => "like" }

  #add the appropriate regex here.
  COLUMNS_REGEX = { "email" => ::AccountConstants::EMAIL_VALIDATOR, "phone" => /\d+/, "mobile" => /\d+/, "customer_id" => /\d+/, "external_id" => /[\w\-\.]+/ }


end