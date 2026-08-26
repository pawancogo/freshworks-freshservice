# frozen_string_literal: true
module Helpdesk
  class ApiQuestsController < ApiApplicationController
    include Helpdesk::ApiQuestsConstants
    include ReadsToSlave

    def index
      super
      render_view(Helpdesk::QuestBlueprint, @items, 200, view: :private_api_index, root: :quests, meta: ListMetaBuilder.new(@items))
    end

    private

    def load_objects(items = scoper)
      @items = items.paginate(page: page, per_page: per_page)
    end

    def scoper
      Workspace.current.quests.public_send(params[:filter] || 'all_quests')
    end

    def feature_name
      Gamification::GamificationUtil::GAMIFICATION_FEATURES
    end

    def validate_filter_params
      params.permit(*INDEX_FIELDS)
      quest_validation = Helpdesk::ApiQuestsValidation.new(params, nil, true)
      render_errors(quest_validation.errors, quest_validation.error_options) unless quest_validation.valid?
    end

    def admin_module
      true
    end
  end
end
