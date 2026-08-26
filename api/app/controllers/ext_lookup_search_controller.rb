# frozen_string_literal: true
class ExtLookupSearchController < ApiContactsController
  # skipping privilege to search requesters in requester portal.
  skip_before_action :check_privilege, :check_action_specific_privileges, only: :index
end
