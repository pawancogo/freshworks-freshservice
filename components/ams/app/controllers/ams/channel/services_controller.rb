# frozen_string_literal: true

module Ams
  module Channel
    class ServicesController < Ams::ServicesController
      include Ams::ChannelConcern
    end
  end
end
