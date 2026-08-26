# frozen_string_literal: true

class Support::MobileV2Requests
  def matches?(request)
    request.params.key?('mobile_v2')
  end
end