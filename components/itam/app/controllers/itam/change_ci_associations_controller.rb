# frozen_string_literal: true

module Itam
  class ChangeCiAssociationsController < Itam::ApplicationController
    include ::Itam::ItilCiAssociationsControllerConcern
  end
end
