# frozen_string_literal: true
module Problem
  class ProblemFiltersController < Problem::ApplicationController
    include Itil::ItilFilterConcern
    include Itil::ItilFilterControllerMethods
    include Itil::RedisKeys
    include Redis::TicketsRedis

    # Skip before action inherited from Itil::ItilFilterControllerMethods for :index action
    skip_before_action :cache_selected_filter, :load_cached_filters, :load_filter

    private

    def itil_mod_name
      'Problem'
    end

    def scoper
      current_account.problem_filters
    end

    def root_key
      :problem_filter
    end

    def redis_key
      session_id = session[:session_id]
      ITIL_PROBLEM_FILTERS % { account_id: current_account.id, user_id: current_user.id, session_id: session_id }
    end

    def filter_class
      Itil::Filters::CustomProblemFilter
    end

    def query_hash_class
      Problem::ProblemFilterQueryHash
    end

    def fetch_default_filter
      Problem::Filter.default_views.detect { |f| f[:id] == params[:id] }
    end

    def blueprint
      Problem::ProblemFilterBlueprint
    end

    def feature_name
      :itil_modules
    end

    def spam_or_deleted_filter?
      ::Problem::ProblemFilterConstants.excluded_conditions.include?(@item[:id])
    end

    def filter_name
      'problem_filters'
    end
  end
end
