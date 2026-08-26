module Va::Config

  BUSINESS_RULE = 1
  SCENARIO_AUTOMATION = 2
  SUPERVISOR_RULE = 3
  OBSERVER_RULE = 4
  PROBLEM_OBSERVER_RULE = 5
  CHANGE_OBSERVER_RULE = 6
  RELEASE_OBSERVER_RULE = 7
  CHANGE_VA_RULE = 8
  APP_BUSINESS_RULE = 11
  INSTALLED_APP_BUSINESS_RULE = 12
  API_WEBHOOK_RULE = 13
  TICKET_WORKFLOW = 14
  PROBLEM_WORKFLOW = 15
  CHANGE_WORKFLOW = 16
  RELEASE_WORKFLOW = 17
  TASK_WORKFLOW = 18
  ASSET_WORKFLOW = 19
  ALERT_WORKFLOW = 20
  APPLICATION_USER_WORKFLOW = 21

  CREATED_DURING_VALUES = [
    [ :business_hours, I18n.t('ticket.created_during.business_hours'), "business_hours"],
    [ :non_business_hours, I18n.t('ticket.created_during.non_business_hours'), "non_business_hours"],
    [ :holidays, I18n.t('ticket.created_during.holidays'), "holidays"]
  ]

  CHANGE_MODULE_TYPE = 'change'.freeze

  CREATED_DURING_NAMES_BY_KEY = Hash[CREATED_DURING_VALUES.map { |i| [i[2], i[1]] }]

  def self.created_during_names_by_key
    Hash[CREATED_DURING_VALUES.map { |i| [i[2], I18n.t("ticket.created_during.#{i[0]}")] }].sort
  end
end
