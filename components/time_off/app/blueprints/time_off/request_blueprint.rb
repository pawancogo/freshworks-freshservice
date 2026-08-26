# frozen_string_literal: true
module TimeOff
  class RequestBlueprint < ApplicationBlueprint
    view :skeleton do
      fields :start_date, :end_date, :requested_by_id, :user_id
    end

    view :private_api do
      fields :id, :start_date, :end_date
      association :requested_by, blueprint: UserBlueprint, view: :summary_with_suffix_name, if: -> (_, obj, _) do
        obj.user_id != obj.requested_by_id
      end
    end
  end
end
