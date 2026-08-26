# frozen_string_literal: true
module Change
  class ChangeReviewBlueprint < ApplicationBlueprint
    view :private_api do
      field :id
      field :description_html, name: :description
      field :description, name: :description_text
      association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :private_api
      field :change_id do |change_review|
        change_review.change.display_id
      end
    end
  end
end
