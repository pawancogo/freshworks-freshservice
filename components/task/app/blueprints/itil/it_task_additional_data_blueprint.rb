# frozen_string_literal: true
module Itil
  class ItTaskAdditionalDataBlueprint < ApplicationBlueprint
    view :associate_skeleton do
      fields :id, :task_id
      field :activity_display_id
    end
  end
end
