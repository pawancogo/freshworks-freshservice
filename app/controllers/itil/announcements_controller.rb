class Itil::AnnouncementsController < ApplicationController
  before_action { |c| c.requires_feature :forums }
  include Itil::ItemAccessMappingHelper
  around_replica_for(actions: %i[fetch_groups_and_depts fetch_groups_and_depts_autocomplete])
end
