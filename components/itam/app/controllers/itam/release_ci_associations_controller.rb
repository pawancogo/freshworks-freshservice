# frozen_string_literal: true

module Itam
  class ReleaseCiAssociationsController < Itam::ApplicationController
    include ::Itam::ItilCiAssociationsControllerConcern
  end
end
