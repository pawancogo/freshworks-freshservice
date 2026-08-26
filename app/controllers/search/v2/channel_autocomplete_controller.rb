# frozen_string_literal: true
class Search::V2::ChannelAutocompleteController < Search::V2::AutocompleteController
  skip_before_action :check_anonymous_user, :check_privilege
  before_action :authenticate_service_token

  include DefaultLocaleConcern
  include Freshdesk::IncidentHelperMethods
end
