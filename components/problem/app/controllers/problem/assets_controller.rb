# frozen_string_literal: true
module Problem
  class AssetsController < Problem::ApplicationController
    include Itil::AssetsConcern
  end
end
