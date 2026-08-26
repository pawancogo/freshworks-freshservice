# frozen_string_literal: true

# This class is responsible for determining whether an agent is available or not.
#
#  Availability is based on two conditions:
#   1. The agent must not be in a time-off period (to be retrieved from a time-off service).
#   2. The agent must be within their configured working hours,
#       which are validated based on the agent's business calendar configuration.
#
class AgentAvailabilityChecker
  attr_reader :agent, :user, :account, :validator_class, :time_off_finder_class

  def initialize(agent:, validator_class: ::BusinessHour::WorkingHoursValidator, account: ::Account.current, time_off_finder_class: TimeOff::Services::TimeOffAgentsFinder)
    @agent = agent
    @user = agent.user
    @account = account
    @validator_class = validator_class
    @time_off_finder_class = time_off_finder_class
  end

  def call
    return false if users_in_time_off.include?(user.id)

    curr_time_within_agent_working_hours?
  end

  private

  def users_in_time_off
    time_off_finder_class.call
  end

  def curr_time_within_agent_working_hours?
    validator_class.new(business_calendar_id: calendar.id).valid?
  end

  def calendar
    user.business_calendar || account.default_business_calendar
  end
end
