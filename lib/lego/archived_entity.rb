# frozen_string_literal: true
module Lego
  class ArchivedEntity
    extend Inherits:: Entity
    inherits_entity_properties field_class: 'Lego::LegoEntityField'
    extend Lego::ArchivedAuth
  end
end
