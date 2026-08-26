module Support::EmployeeOnboarding::RequestHelper
  include FormService::EmpOnboardingConstants
  # actor_details_hash = {"1"=>{"value"=>1, "internal"=>true}, "2"=>{"value"=>2, "internal"=>true}, "3"=>{"value"=>"bhooshi2@gmail.com", "internal"=>false}}
  def get_actors_info
    if request_data.key?(:actors)
      populate_actor_values(actors_details_hash)
    else # handled for old data with new code
      older_version_of_actors
    end
  end

  def get_actor_field_value(actor_id) # UI exposed method
    if request_data.key?(:actors)
      request_data[:actors].fetch("#{actor_id}", {}).try('[]', 'value')
    else  # handled for old data with new code
      case actor_id
        when INITIATOR
          initiator
        when ACTORS_BY_TOKEN[:reporting_manager]
          request_data[:reporting_manager].to_i
        when ACTORS_BY_TOKEN[:employee]
          request_data[:employee_email_address]
      end
    end
  end

  def check_internal?(actor_id) # UI exposed method
    internal_actor_ids.include?(actor_id)
  end

  private

  def populate_actor_values(actor_details_hash)
    internal_user_ids = []
    actor_details_hash.each do |_actor_id, field_details|
      field_details['internal'] ? (internal_user_ids << field_details['value'].to_i) : (field_details[:email] = field_details['value'])
    end

    internal_id_value_hash = get_user_details(internal_user_ids) # query the value
    actor_details_hash.each_with_object({}) do |(actor_id, field_details), result_hash|
      result_hash[Integer(actor_id)] = field_details['internal'] ? field_details.merge!(internal_id_value_hash[field_details['value'].to_i]) : field_details
      result_hash
    end
  end

  def older_version_of_actors # for older version of actors
    actor_emails = account.all_users.where(id: [initiator, reporting_manager]).select('id,email,name').index_by(&:id)
    ACTORS_BY_TOKEN.each_with_object({}) do |(actor, actor_id), actor_details|
      case actor
      when :initiator, :reporting_manager
        user_id = actor.eql?(:initiator) ? initiator : request_data[:reporting_manager].to_i
        actor_details[actor_id] = { email: actor_emails[user_id].try(:email), name: actor_emails[user_id].try(:name)}
      when :employee
        actor_details[actor_id] = { email:  request_data[:employee_email_address], name: request_data[:employee_name] || ''}
      end
    end
  end

  def internal_actor_ids # here the internal ids come from the request data and else case handled for old data with new code
    request_data.key?(:actors) ? (request_data[:actors].select { |_k, v| v['internal'] }.keys.map(&:to_i)) : PREV_ACTORS.keys - [ACTORS_BY_TOKEN[:employee]]
  end

  def get_user_details(internal_user_ids) # always give details with initiator in a single query
    result_hash = {}
    return result_hash if internal_user_ids.blank?
    users_info = account.all_users.where(id: internal_user_ids).select('id, email, name').group_by(&:id)
    users_info.keys.each { |user_id| result_hash[user_id] = {name: users_info[user_id].first.name, email: users_info[user_id].first.email} }
    result_hash
  end
end
