# frozen_string_literal: true
module Helpdesk
  class ApiActivitiesController < ApiApplicationController
    include Helpdesk::ApiActivitiesConstants
    include ReadsToSlave
    include Helpdesk::Utils::LocaleMethods

    before_action :set_locale, only: :index, if: :private_api?

    def index
      @items = load_items.limit(DEFAULT_PAGE_LIMIT)
      render_data({ activities: Helpdesk::ActivityBlueprint.render_as_hash(@items, view: :index, translation_cache: {}).reject(&:empty?) })
    end

    private

    def scoper
      current_account.activities.newest_first.permissible(current_user).includes(user: :avatar)
    end

    def load_items
      since_id = params[:since_id]
      before_id = params[:before_id]
      return scoper if since_id.blank? && before_id.blank?
      (before_id.to_i > 0) ? scoper.activity_before(before_id) : scoper.activity_since(since_id)
    end

    def validate_filter_params
      params.permit(*INDEX_FIELDS)
      activities = Helpdesk::ApiActivitiesValidation.new(params, nil, true)
      render_custom_errors(activities, true) unless activities.valid?(action)
    end
  end
end
