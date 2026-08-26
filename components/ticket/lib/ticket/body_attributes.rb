# frozen_string_literal: true
module Ticket
  module BodyAttributes
    def self.construct(params)
      body_params = {}
      if (params[:description] || params[:description_html]) && !params[:ticket_body_attributes]
        body_params[:ticket_body_attributes] = if params[:description] && params[:description_html]
          {
            description:   params[:description], description_html: params[:description_html]
          }
        else
          {
           description_html: params[:description] || params[:description_html]
          }
        end
      end
      body_params
    end
  end
end
