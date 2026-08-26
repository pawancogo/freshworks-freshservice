# frozen_string_literal: true
module Workato
  class ConnectionsController < Workato::ApplicationController
    skip_before_action :load_object, :build_object

    def index
      connections = client.fetch_connections({folder_id: params[:folder_id]})
      if client.error.present?
        render_errors(connections: client.error)
      else
        render_data(connections)
      end
    end

    def update
      response = client.update_connection({
          id: params[:id],
          body: (params[:provider] =~ /freshservice/) ? fs_connector_params : params[:body]
      })
      if response[:exception] || client.error.present?
        render_errors(connection: client.error)
      else
        render_data response
      end
    end

    private

    def validate_filter_params
      super [:folder_id, :provider, :body]
    end

    def private_api?
      false
    end

    def full_domain
      Account.current.full_domain if Account.current.present?
    end

    def fs_connector_params
      { input: { helpdesk: full_domain, is_api_key: 'true', api_key: current_user.single_access_token } }
    end

    def client
      @client ||= Workato::Client.new
    end
  end
end
