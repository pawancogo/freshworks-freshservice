# frozen_string_literal: true

module Ticket
  class ApplicationController < ApiApplicationController
    include Ticket::Engine.routes.url_helpers
    include Rails.application.routes.url_helpers
  	private

    def render_201_with_location(template_name: "#{controller_path}/#{action_name}", location_url: "ticket_#{nscname}_url", item_id: @item.id)
      super(template_name: template_name, location_url: location_url, item_id: item_id)
    end

    def render_view(blueprint, data, status = 200, options = {}, send_location = false, additional_hash = nil)
      @response_data = blueprint.render_as_hash(data, options)
      @response_data.merge!(additional_hash) if additional_hash.present?
      if send_location
        render '/response', location: send("ticket_#{nscname}_url", @item.id), status: status
      else
        render_data(@response_data, status: status)
      end
    end

    def engine_url_for
      ticket_engine.url_for(only_path: false)
    end
  end
end
