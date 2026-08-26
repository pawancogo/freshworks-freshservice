# frozen_string_literal: true

class Language
  class DetectAsync
    def initialize(params:)
      @params = params.as_json.with_indifferent_access
      @current_account = Account.current
    end

    def call
      Freddy::AiClient.new(payload: payload, url: url).call
    end

    private

    def url
      "#{MlServiceConfig[:freddy_advice][:base_path]}#{MlServiceConfig[:freddy_advice][:lang_detect_path]}"
    end

    def payload
      @params.deep_merge(context: local_context).slice(:context, :messages)
    end

    def local_context
      {
        user_id: User.current&.id,
        account_domain: @current_account.full_domain
      }
    end
  end
end
