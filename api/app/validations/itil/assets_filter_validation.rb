# frozen_string_literal: true
module Itil
  class AssetsFilterValidation < ::ApiValidation
    attr_accessor :filter

    validates :filter, custom_inclusion: { in: Array(Itil::ApiChildObjectConstants::Assets::IMPACTED_SERVICES) }
  end
end
