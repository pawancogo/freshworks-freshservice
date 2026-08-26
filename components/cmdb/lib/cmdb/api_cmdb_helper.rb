# frozen_string_literal: true
module Cmdb::ApiCmdbHelper
  private

  def add_additional_credits
    # For every 5, one extra credit is calculated.
    # 1 is subtracted since for every action 1 api credit is being used.
    request_size = bulk_request_size
    increment_api_credit_by(((request_size.to_f / 5).ceil) - 1) if request_size > 5
  end
end
