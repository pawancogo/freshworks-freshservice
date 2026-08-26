# frozen_string_literal: true

module Integrations
  module Freshrelease
    class Client
      delegate :assign_multiple, to: :api

      def self.new
        return nil if Account.current.fr_app.blank?
        super
      end

      def suggest_users(query, scope)
        response = api.suggest_users(query, scope)
        response.parsed_response[:users]
      end

      def my_projects_members_ids(ids = nil)
        response = api.my_projects_members_ids(ids)
        response.parsed_response[:user_ids]
      end

      def filter_users(params)
        response = api.filter_users(params.to_query)
        { users: response.parsed_response[:users], meta: response.parsed_response[:meta] }
      end

      def workload_issues(params)
        api.workload_issues(params).parsed_response
      end

      def workload_issues_count(params)
        response = api.workload_issues_count(params)
        response.parsed_response[:count]
      end

      def suggest_priorities(params)
        response = api.suggest_priorities(params[:q])
        response.parsed_response
      end

      def suggest_statuses(params)
        response = api.suggest_statuses(params[:q], params[:scope])
      end

      def update_issue(params)
        response = api.update_issue(params)
        response.parsed_response
      end

      def list_project_templates(params)
        api.list_project_templates(params[:scope], params[:q], params[:page], params[:per_page])
      end

      def suggest_reporters(params)
        api.suggest_reporters(params[:scope], params[:q])
      end

      def export_planning_data
        response = api.export_planning_data
        response.parsed_response
      end

      def get_pm_analytics_export_data(id)
        response = api.get_pm_analytics_export_data(id)
        response.parsed_response
      end

      def event_callback(params)
        response = api.event_callback(params)
        response.parsed_response
      end

      private

      def api
        @api ||= Integrations::Freshrelease::Api.new
      end
    end
  end
end
