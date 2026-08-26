# frozen_string_literal: true

module Itam
  class ProblemCiAssociationsController < Itam::ApplicationController
    include ::Itam::ItilCiAssociationsControllerConcern
  end
end
