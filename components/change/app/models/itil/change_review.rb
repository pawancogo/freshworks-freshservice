class Itil::ChangeReview < ApplicationRecord
  self.table_name = "itil_change_reviews"

  REVIEW_NOTES = 'Review Notes'

  include Itil::ChangePlanning
  
  def name
    :change_review
  end

  # skip V1 activities for this model
  skip_callback :commit, :after, :activity_on_create
  skip_callback :commit, :after, :activity_on_update
  skip_callback :destroy, :before, :activity_on_destroy
end
