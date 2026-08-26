# frozen_string_literal: true
class ActorBlueprint < ApplicationBlueprint
  view :basic do
    fields :active
    field :actors, name: :actors
  end

  view :form_meta do
    fields :active
    field(:actor) { |obj, options| obj.actor_info(options[:actor_id]) }
  end
end
