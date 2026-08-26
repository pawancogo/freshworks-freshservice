# frozen_string_literal: true

module SkillCore
  class AgentSkillsController < SkillCore::ApplicationController
    skip_before_action :load_object, only: %i[index associate dissociate disable enable update]
    before_action :validate_params, only: %i[index associate dissociate disable enable update]
    before_action :sanitize_params, only: :associate

    def index
      handle_service(AgentSkills::Index.new(params: filter_params))
    end

    def associate
      handle_service(AgentSkills::Associate.new(params: skill_params))
    end

    def dissociate
      handle_service(AgentSkills::Dissociate.new(params: skill_params))
    end

    def disable
      handle_service(AgentSkills::Disable.new(params: skill_params))
    end

    def enable
      handle_service(AgentSkills::Enable.new(params: skill_params))
    end

    def update
      handle_service(AgentSkills::Update.new(params: skill_params))
    end

    private

    def handle_service(service)
      service.call

      if service.success?
        render_data(service.response || {}, status: :ok)
      else
        render_data(service.error || {}, status: service.status_code)
      end
    end

    def filter_params
      params.slice(:page, :per_page, :filter, :search, :agent_id).to_unsafe_h.compact
    end

    def validate_filter_params
      super(SkillCore::Constants::FILTERABLE_FIELDS)
    end

    def validate_params
      params_validation = AgentSkills::AgentSkillValidation.new(params)
      render_errors(params_validation.errors, params_validation.error_options) unless params_validation.valid?(action_name.to_sym)
    end

    def sanitize_params
      params[cname] = AgentSkills::Sanitizer.new(params: params[cname]).sanitize!
    end

    def skill_params
      params[cname].to_unsafe_h
    end
  end
end
