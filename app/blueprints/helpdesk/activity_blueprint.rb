# frozen_string_literal: true
module Helpdesk
  class ActivityBlueprint < ApplicationBlueprint
    view :index do
      transform ActivityTransformer
    end
  end
end
