module Freshid::CallbackMethodsExtensions
  def reset_tokens! user
    ###### Overridden ######
    user.reset_tokens!
  end
  
  def user_active? user
    ###### Overridden ######
    user.active? && user.primary_email.verified?
  end
  
  def company_field_update_required?
    ###### Overridden ######
    false
  end

  def lang_timezone_field_update_required?
    ###### Overridden ######
    true
  end

  def fetch_user_by_uuid account, uuid
     ###### Overridden ######
     account.technicians.find_by_freshid_uuid(uuid)
  end

  def process_events_later(args)
    ###### Overridden ######
    Freshid::ProcessEvents.perform_async args
  end

   def password_updated_event_callback(user, params)
    ###### Overridden ######
    activate_user(user, params)
    reset_tokens! user
    user.clear_password_field
  end

  def reset_password_event_callback(user, params)
    ###### Overridden ######
    password_updated_event_callback(user, params)
  end

  def profile_updated_event_callback(user, params)
    user_hash = user_info_hash(user, params)
    user_hash[:user][:freshid] = true
    UserUpdateService.new({ user_params: user_hash[:user].deep_stringify_keys, user_id: user.id }).call
  end

  def user_info_hash(user, params = nil)
    ###### Overridden ######
    freshid_user_hash = super(user, params)
    freshid_user_hash[:user].delete(:name)
    if params.present?
      freshid_user_hash[:user][:first_name] = params[:first_name]
      freshid_user_hash[:user][:last_name] = params[:last_name]
      if Account.current.freshid_org_v2_enabled?
        freshid_user_hash[:user][:locale] = User::FRESHID_LANGUAGE_MAPPING[freshid_user_hash[:user][:locale].to_sym]
        freshid_user_hash[:user][:secondary_emails] = params[:alias].map { |val| val["alias_value"] unless val["label_name"] == "email" }.compact! if Account.current.login_with_alias? && (!user.agent?)
      end
    else
      freshid_user_hash[:user][:first_name] = user.first_name
      freshid_user_hash[:user][:last_name] = user.last_name
    end
    freshid_user_hash[:user].except!(:locale, :time_zone) unless Account.current.freshid_org_v2_enabled?
    freshid_user_hash
  end
end
