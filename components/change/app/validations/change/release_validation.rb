# frozen_string_literal: true
module Change
  class ReleaseValidation < ::ApiValidation
    attr_reader :type

    validates :type, required: true, inclusion: { in: [Itil::ApiItilConstants::LINK, Itil::ApiItilConstants::UNLINK],
                                  message: '%{value} is not a valid type' }
  end
end
