# frozen_string_literal: true
module Release
  class AssetsController < Release::ApplicationController
    include Itil::AssetsConcern
  end
end
