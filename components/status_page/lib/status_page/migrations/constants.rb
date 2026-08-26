# frozen_string_literal: true

module StatusPage
  module Migrations
    module Constants
      LOG_INFO = '[FST-migration INFO]'
      LOG_ERROR = '[FST-migration ERROR]'
      LOG_ID_MAP_INFO = '[FST-migration ID-MAP]'
      REDIS_EXPIRY = 1.week.seconds
      MAX_RETRIES = 3
    end
  end
end
