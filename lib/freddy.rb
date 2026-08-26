# frozen_string_literal: true
module Freddy
  FREDDY_AI_PLATFORM_APP_JS = "https://d3el5jsqgryo0a.cloudfront.net/platform-application/dist/platform-application/platform-application.esm.js"

  def self.jwt_token
    JWT.encode({iss: AppConfig[:app_name].downcase, exp: 20.minutes.from_now.to_i },
        MlServiceConfig[:freddy_advice][:secret],
            'HS256')
  end

  def self.domain
    MlServiceConfig[:kbase_insights][:freddy_ai_platform][:domain]
  end

  def self.ai_platform_registry_url
    MlServiceConfig[:kbase_insights][:freddy_ai_platform][:registry_url]
  end
end
