module Admin::BusinessCalendarsHelper
  include ActionView::Helpers::JavaScriptHelper

	config = YAML.load_file("#{Rails.root}/config/google_calendar_configs.yml").symbolize_keys!
	CALENDAR_HOLIDAY_CONFIG = config[:google_holiday_calendar]

	def get_calendar_source_list
	  CALENDAR_HOLIDAY_CONFIG.transform_keys { |k| I18n.t("integrations.google_holiday_calendar.#{k.parameterize('_')}") }
	end

  # currently all users are loaded in the users dropdown , have to change that to suggest API
  def selected_agents(business_calendar_id)
    load_agents_list(business_calendar_id)[:selected_users]
  end

  def non_selected_agents(business_calendar_id)
    load_agents_list(business_calendar_id)[:non_selected_users]
  end

  def selected_pm_users(business_calendar_id)
    pm_users_list(business_calendar_id)[:selected_users]
  end

  def non_selected_pm_users(business_calendar_id)
    pm_users_list(business_calendar_id)[:non_selected_users]
  end

  private

  def load_agents_list(business_calendar_id)
    @users_list ||= begin
      users = Account.current.technicians.select("users.id, users.email, coalesce(concat(users.name,' ',users.string_uc02), users.name) as name, users.business_calendar_id")
      compose_users_hash(users, business_calendar_id)
    end
  end

  def pm_users_list(business_calendar_id)
    @pm_users ||= begin
      non_selected_pm_users_ids = BaseRedis.smembers(Itil::RedisKeys::REQUESTER_FR_PM_LICENSE_USERS % { account_id: Account.current.id })
      return { selected_users: [], non_selected_users: [] } if non_selected_pm_users_ids.blank?
      users = current_account.users.where(id: non_selected_pm_users_ids).select("users.id, users.email, coalesce(concat(users.name,' ',users.string_uc02), users.name) as name, users.business_calendar_id")
      compose_users_hash(users, business_calendar_id)
    end
  end

  def compose_users_hash(users, business_calendar_id)
    select_users = []
    non_selected_users = []
    users.each do |user|
      escaped_name, escaped_email = escape_javascript(user.name), escape_javascript(user.email)
      temp_agent = { id: user.id.to_s, value: escaped_name, text: "#{escaped_name} (#{escaped_email})" }
      next select_users << temp_agent if user.business_calendar_id == business_calendar_id
      non_selected_users << temp_agent
    end
    { selected_users: select_users, non_selected_users: non_selected_users }
  end
end
