module ServiceBot
  class ResponseBuilder
    def self.build(args)
      response_class =
          (
            case args[:type]
            when :card
              ServiceBot::Responses::CardResponse
            when :text
              ServiceBot::Responses::TextResponse
            end
          )
      response_class.new(args)
    end
  end
end
