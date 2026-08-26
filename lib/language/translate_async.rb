# frozen_string_literal: true

class Language
  class TranslateAsync
    def initialize(params:)
      @params = params.as_json.with_indifferent_access
      @current_account = Account.current
    end

    def call
      Freddy::AiClient.new(payload: payload, url: url).call
    end

    private

    def url
      "#{MlServiceConfig[:freddy_advice][:base_path]}#{MlServiceConfig[:freddy_advice][:translate_path]}"
    end

    def payload
      parsed_params.deep_merge(context: local_context)
    end

    def parsed_params
      @_parsed_params ||= {
        context: @params[:context],
        messages: @params[:messages].map do |message|
          {
            ref: message[:ref],
            to: Language::CASE_INSENSITIVE_MAP[message[:to].downcase] || message[:to],
            texts: message[:texts]
          }
        end
      }.with_indifferent_access
    end

    def local_context
      {
        user_id: User.current&.id,
        account_domain: @current_account.full_domain
      }
    end
  end
end
