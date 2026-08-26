# frozen_string_literal: true
module Ember
  module PathConstants
    DASHBOARD_PATH = '/a/dashboard'
    QUEST_PATH = '/a/quest'
    LEADERBOARD_PATH = '/a/leaderboard'
    GROUPS_LEADERBOARD_PATH = "#{LEADERBOARD_PATH}/groups"
    ANNOUNCEMENT_PATH = "#{DASHBOARD_PATH}/announcements"
    TICKETS_LIST_PATH = '/a/tickets'
    FREDDY_PATH = '/a/freddy'
    AI_AGENTS_PATH = '/b/ai-studio'
    NEW_TICKET_PATH = "#{TICKETS_LIST_PATH}/new"
    NEW_TICKET_MAJOR_INCIDENT_PATH = "#{TICKETS_LIST_PATH}/major-incident/new"
    DKIM_PATH = '/a/admin/email_configs/dkim'
    CATALOG_REQUEST_ITEM_PATH = '/a/catalog/request-items'
    PROBLEMS_LIST_PATH = '/a/problems'
    NEW_PROBLEM_PATH = "#{PROBLEMS_LIST_PATH}/new"
    CHANGES_LIST_PATH = '/a/changes'
    NEW_CHANGE_PATH = "#{CHANGES_LIST_PATH}/new"
    ONBOARDING_REQUEST_LIST_PATH = '/a/employees/onboarding-requests'
    OFFBOARDING_REQUEST_LIST_PATH = '/a/employees/offboarding-requests'
    JOURNEYS_REQUEST_LIST_PATH = '/a/journeys/requests'
    JOURNEYS_REQUEST_ACTIVITY_LIST_PATH = '/a/journeys/activities'
    RELEASES_LIST_PATH = '/a/releases'
    NEW_RELEASE_PATH = "#{RELEASES_LIST_PATH}/new"
    ONBOARDING_GUIDE_PATH = '/a/onboarding'
    DAY_PASS_PATH = '/a/admin/day-passes'
    DASHBOARD_OPEN_MODAL_QUERY = 'openModal=true'
    DASHBOARD_REASSIGN_QUERY = 'reassign=true'
  end
end
