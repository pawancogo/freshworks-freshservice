# frozen_string_literal: true

class Itil::DelegationBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    fields :user_id, :delegatee_id, :start_date, :end_date
    field :has_end_date do |obj|
      obj.end_date ? 'true' : 'false'
    end
  end

  view :central_skeleton do
    include_view :associated_skeleton
    field :user_name do |obj|
      obj.user&.name
    end
    field :delegatee_name do |obj|
      obj.delegatee&.name
    end
  end

  view :central_associations do
    association :user, blueprint: UserBlueprint, view: :associated_skeleton
  end

  view :support do
    fields :start_date, :end_date, :notes
    association :delegatee, blueprint: UserBlueprint, view: :summary
  end
end
