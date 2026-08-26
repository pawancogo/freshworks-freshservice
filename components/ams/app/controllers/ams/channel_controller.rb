# frozen_string_literal: true

require_relative './application_controller'

module Ams
  class ChannelController < ApplicationController
    include Ams::ChannelConcern
  end
end
