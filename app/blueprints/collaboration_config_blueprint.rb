# frozen_string_literal: true
class CollaborationConfigBlueprint < ApplicationBlueprint
  view :summary do
    field :config do |settings|
      {}.tap do |hsh|
        hsh[:ms_teams] = settings.config[:ms_teams].merge!({ installation_status: Account.current.msteams_app.present? }) if settings.config[:ms_teams]
        hsh[:slack] = settings.config[:slack].merge!({ installation_status: Account.current.slack_app.present? }) if settings.config[:slack]
        hsh[:zoom] = settings.config[:zoom] if settings.config[:zoom]
      end
    end
  end
end
