# frozen_string_literal: true

module Integrations
  module Freshrelease
    class Api
      include HTTParty
      include FreshreleaseConfig

      def initialize
        @httparty_params ||= {
          base_uri: fr_account_domain,
          headers: headers_options,
          parser: ApiResponseParser
        }
      end

      def suggest_users(query, scope)
        url = "/fw_api/users/suggest?q=#{query}&scope=#{scope}"
        Rails.logger.info "Suggest reporters request url => #{url}"
        HTTParty.get(url, @httparty_params)
      end

      def my_projects_members_ids(ids = nil)
        url = '/fw_api/users/fs_users_ids_of_owned_projects_members'
        url += "?ids=#{ids}" if ids.present?
        Rails.logger.info "FS users ids of owned projects members url => #{url}"
        HTTParty.get(url, @httparty_params)
      end

      def filter_users(query)
        url = "/fw_api/users?#{query}"
        Rails.logger.info "FR users => #{url}"
        HTTParty.get(url, @httparty_params)
      end

      def suggest_priorities(query)
        url = "/fw_api/priorities/suggest?q=#{query}"
        HTTParty.get(url, @httparty_params)
      end

      def suggest_statuses(query, scope)
        url = "/fw_api/statuses/suggest?q=#{query}&scope=#{scope}"
        HTTParty.get(url, @httparty_params)
      end

      def list_project_templates(scope, query, page, per_page)
        url = "/fw_api/projects?bucket=#{scope}&q=#{query}&page=#{page}&per_page=#{per_page}"
        HTTParty.get(url, @httparty_params)
      end

      def suggest_reporters(scope, query)
        url = "/fw_api/users/suggest?scope=#{scope}&q=#{query}"
        HTTParty.get(url, @httparty_params)
      end

      def workload_issues(params)
        user_ids, period, scope, has_next, offset, query_hash, due_by = params[:user_ids], params[:period], params[:scope], params[:has_next], params[:offset], params[:query_hash], params[:due_by]
        fr_params = {
          period: period,
          sort: 'start_date',
          sort_type: 'asc'
        }
        fr_params[:due_by] = due_by if due_by.present?
        owner_query = { condition: 'owner.fs_user_id', operator: 'is_in', value: user_ids }
        fr_params[:query_hash] = nil
        if query_hash.present?
          fr_params[:query_hash] = query_hash
          fr_params[:query_hash][(query_hash.keys.max.to_i + 1).to_s] = owner_query
        else
          fr_params[:query_hash] = [owner_query]
        end
        # if user_ids.split(',').map(&:to_i).first == 0
        #   fr_params[:query_hash] << { condition: 'owner_id', operator: 'is_in', value: -999 }
        # else
        #   fr_params[:query_hash] << { condition: 'owner.fs_user_id', operator: 'is_in', value: user_ids }
        # end
        fr_params[:bucket] = scope if scope.present?
        fr_params[:has_next] = has_next if has_next.present?
        fr_params[:offset] = offset if offset.present?
        url = "/fw_api/issues/workload_issues?#{fr_params.to_query}"
        Rails.logger.info "FR worload issues => #{url}"
        HTTParty.get(url, @httparty_params)
      end

      def workload_issues_count(params)
        user_ids, period, query_hash = params[:user_ids], params[:period], params[:query_hash]
        fr_params = {
          period: period
        }
        owner_query = { condition: 'owner.fs_user_id', operator: 'is_in', value: user_ids }
        if query_hash.present?
          fr_params[:query_hash] = query_hash
          fr_params[:query_hash][(query_hash.keys.max.to_i + 1).to_s] = owner_query
        else
          fr_params[:query_hash] = [owner_query]
        end
        url = "/fw_api/issues/workload_issues_count?#{fr_params.to_query}"
        Rails.logger.info "FR worload issues count => #{url}"
        HTTParty.get(url, @httparty_params)
      end

      def update_issue(params)
        url = "/#{params[:project_key]}/fw_api/issues/#{params[:issue_id]}"
        Rails.logger.info "FR issue update => #{url}"
        @httparty_params[:body] = params.to_json
        HTTParty.put(url, @httparty_params)
      end

      def export_planning_data
        url = "/fw_api/accounts/export_planning_data"
        Rails.logger.info "FR export planning data => #{url}"
        HTTParty.post(url, @httparty_params)
      end

      def assign_multiple(args)
        url = "/fw_api/issues/assign_multiple"
        @httparty_params[:body] = args.to_json
        Rails.logger.info "FR issue assign multiple => #{url}"
        HTTParty.put(url, @httparty_params)
      end

      def get_pm_analytics_export_data(id)
        url = "/fw_api/reports/export?id=#{id}"
        Rails.logger.info "FR analytics export => #{url}"
        HTTParty.get(url, @httparty_params)
      end

      def event_callback(args)
        url = '/fw_api/accounts/event_callback'
        @httparty_params[:body] = args.to_json
        Rails.logger.info "FR event callback => #{url}"
        HTTParty.post(url, @httparty_params)
      end

      private

      def headers_options
        {
          'Authorization': "freshservice_bundle token=#{generate_jwt_token({ 'user_email': User.current&.email })}",
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'X-FRONTEND-APP': 'true'
        }
      end

      def fr_account_domain
        protocol = Rails.env.development? ? 'http' : 'https'
        "#{protocol}://#{Account.current.freshrelease_domain}"
      end
    end

    class APIError < StandardError
    end

    class ApiResponseParser < HTTParty::Parser
      def parse
        result = body.present? ? JSON.parse(body, symbolize_names: true) : {}
        raise APIError, "API raised (#{result[:errors]})" if result.is_a?(Hash) && result.key?(:errors) && !(result.key?(:success) && result[:success] == true)
        Rails.logger.info "#{result.is_a?(Array) ? result.length : 1} result(s)"
        result
      end
    end
  end
end
