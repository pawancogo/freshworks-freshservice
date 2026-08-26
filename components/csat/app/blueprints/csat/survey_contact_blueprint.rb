# frozen_string_literal: true

module Csat
  class SurveyContactBlueprint < ApplicationBlueprint
    view :basic_details do
      fields :first_name, :last_name
      field(:contact_id) { |contact| contact.id.to_s }
      field(:email_info) { |contact| { email_id: contact.email } }
      field(:language) do |contact|
        language = contact.language
        Constants::SURVEY_SERV_LANAGUAGE_MAP.fetch(language, language)
      end
    end

    view :channel_contact do
      include_view :basic_details
      field :transaction_id, if: -> (_obj, options) { options[:transaction_id] } do |_obj, options|
        options[:transaction_id]
      end
      transform SurveyPlaceholdersTransformer
    end
  end
end
