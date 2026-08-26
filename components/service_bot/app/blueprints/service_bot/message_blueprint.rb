class ServiceBot::MessageBlueprint < Blueprinter::Base
  view :base do
    field :channel_id, name: :channelId
    field :channel_type, name: :channelType
    field :email, name: :to
  end

  view :text_response do
    include_view :base
    field :message do |obj|
      {content:
         {type: obj.reply_type, text: obj.reply}
      }
    end
  end

  view :adaptive_card_response do
    include_view :base
    field :message do |obj|
      {content:
         {type: obj.reply_type}
      }
    end
    field :override do |obj|
      {
        MS_TEAMS: {
          version: obj.version,
          type: 'ADAPTIVE CARD',
          template: obj.template,
          values: {
              "query_info": obj.query_info,
              "message": obj.title,
              "account_domain": "https://#{Portal.current.host}",
              "translations": obj.translations
          }.merge(obj.data),
          replyToId: obj.reply_to_id
        }
      }
    end
  end
end
