# frozen_string_literal: true

module ServiceBot
  module AiAgent
    module Services
      class UserSearchService
        DEFAULT_LIMIT = 20
        MAX_LIMIT = 50

        def initialize(search_term:, limit: DEFAULT_LIMIT)
          @account = Account.current
          @search_term = search_term.to_s.strip
          @limit = [[limit.to_i, 1].max, MAX_LIMIT].min
        end

        def call
          return empty_response if @search_term.blank?

          autocomplete_results = fetch_autocomplete_results
          transform_results(autocomplete_results)
        end

        private

        def fetch_autocomplete_results
          Search::UsersFromEsV2.new(
            search_term: @search_term,
            department: false,
            per_page: @limit,
            freshquery_params: 'deleted:false',
            search_context: :requester_autocomplete
          ).call
        end

        def transform_results(users)
          users.first(@limit).map { |user| build_user_response(user) }
        end

        def build_user_response(user)
          {
            id: user.id,
            name: user.name,
            email: user.email,
            profile_url: build_profile_url(user)
          }
        end

        def build_profile_url(user)
          user.avatar_url_with_expiry(:thumb)
        rescue StandardError
          nil
        end

        def empty_response
          []
        end
      end
    end
  end
end
