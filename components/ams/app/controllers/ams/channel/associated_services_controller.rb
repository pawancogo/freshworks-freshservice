# frozen_string_literal: true

module Ams
  module Channel
    class AssociatedServicesController < Ams::ChannelController
      include Ams::Channel::AssociatedServiceConcern
      include Itil::ApiChildObjectHelper

      before_action :set_module_id_from_param, :load_parent_meta, :load_parent_object

      # GET /api/channel/alert-management/tickets/:id/associated-services
      # GET /api/channel/alert-management/changes/:id/associated-services
      def index
        result = Ams::AssociatedServicesFetcher.new(
          parent: @parent,
          page: params[:page],
          per_page: params[:per_page]
        ).call
        render_associated_services_result(result)
      end

      private

      # load_parent_object expects :ticket_id or :change_id per PARENT_MAPPING. Set from :id based on :type.
      def set_module_id_from_param
        return log_and_render_404 unless Itil::ApiChildObjectConstants::PARENT_MAPPING.key?(params[:type])

        case params[:type]
        when 'helpdesk_tickets'
          params[:ticket_id] = params[:id]
        when 'itil_changes'
          params[:change_id] = params[:id]
        else
          log_and_render_404
        end
      end

      def load_archive_supported_actions
        [:index]
      end
    end
  end
end
