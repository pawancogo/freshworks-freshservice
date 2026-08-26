# frozen_string_literal: true

module Support
  module V2
    class UserAssetsController < BaseController
      before_action :check_agent

      # GET /support/v2/user-assets
      def index
        render_response(payload: {
          assets: user_assets.as_blueprint(view: :support_v2),
          meta: page_meta(user_assets)
        })
      end

      # GET /support/v2/user-assets/softwares
      def softwares
        render_response(payload: {
          softwares: Software::ApplicationBlueprint.render_as_json(user_softwares, view: :support_v2),
          meta: page_meta(user_softwares)
        })
      end

      # GET /support/v2/user-assets/documents
      def documents
        render_response(payload: {
          documents: RequestedDocumentBlueprint.render_as_json(user_documents, view: :requested_documents),
          meta: page_meta(user_documents)
        })
      end

      private

      def assets_scoper
        current_user.config_items.active
      end

      def user_assets
        @_assets ||= assets_scoper.paginate(page_params)
      end

      def softwares_scoper
        current_user.application_users
      end

      def user_softwares
        @_softwares ||= softwares_scoper.paginate(page_params)
      end

      def documents_scoper
        current_user.catalog_requested_documents.active.with_ticket_documents_context.order(created_at: :desc)
      end

      def user_documents
        @_documents ||= documents_scoper.paginate(page_params)
      end
    end
  end
end
