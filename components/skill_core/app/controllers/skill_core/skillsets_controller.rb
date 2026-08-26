# frozen_string_literal: true

module SkillCore
  class SkillsetsController < SkillCore::ApplicationController
    include SkillCore::Skillsets::ErrorHandler

    skip_before_action :build_object
    skip_before_action :load_object, only: [:index, :presets, :create, :discard, :publish, :changes]
    before_action { |c| c.requires_temp_feature(:freddy_skillsets) }
    around_replica_for(actions: %i[index presets changes])

    def index
      skillsets = filtered_skillsets
      load_objects(skillsets)
      render_response(true, :ok, item: @items, view: :private_api_index, options: options(skillsets))
    end

    def presets
      presets_data = SkillCore::Skillsets::Presets.presets_for(current_workspace)
      render_response(true, :ok, item: presets_data, view: :presets, options: { root: :presets })
    end

    def changes
      render_view(blueprint, scoper.draft.includes(:parent), :ok, { view: :draft_changes, root: :skillsets })
    end

    def create
      service = SkillCore::Skillsets::CreateService.new(params: params[cname], options: { workspace: current_workspace, override: !!params[:override] })
      render_response(service.call, 201, item: service.response, service: service)
    end

    def update
      update_skillset(params[cname], override: !!params[:override])
    end

    def archive
      update_skillset(state_change_params(:archived), action: :archive)
    end

    def restore
      update_skillset(state_change_params(:active), action: :restore)
    end

    def show
      render_response(true, :ok, item: @item, view: :private_api_show, options: { root: :skillset })
    end

    def destroy
      service = SkillCore::Skillsets::DeleteService.new(skillset: @item, options: { workspace: current_workspace })
      service.call ? head(:no_content) : render_skillset_errors(service.response)
    end

    def discard
      service = SkillCore::Skillsets::DiscardService.new(workspace: current_workspace)
      service.call ? head(:ok) : render_request_error(service.error, :bad_request)
    end

    def publish
      service = SkillCore::Skillsets::PublishService.new(options: { workspace: current_workspace })
      service.call ? head(:ok) : render_custom_errors(service.response, true)
    end

    private

    def update_skillset(params, override: false, action: :update)
      options = { workspace: current_workspace, override: override, action: action }

      service = SkillCore::Skillsets::UpdateService.new(params: params, skillset: @item, options: options)
      render_response(service.call, :ok, item: service.response, service: service)
    end

    def state_change_params(state)
      { state: state, version: params[cname][:version]}
    end

    def render_response(success, status = 200, view: :private_api_index, item: nil, service: nil, options: {})
      if success
        render_view(blueprint, item, status, { view: view }.merge!(options))
      else
        render_skillset_errors(service.response)
      end
    end

    def filtered_skillsets
      latest = params[:latest].eql?('true')
      scope = latest ? scoper.latest.exclude_published_deleted.preload(:parent) : scoper.published
      scope = scope.archived if params[:archived].eql?('true')
      scope = scope.search_by_name(params[:search_term]) if params[:search_term].present?
      scope.order(:position, :id)
    end

    def sanitize_params
      skillset_params = params[cname]
      skillset_params[:meta] ||= {}
      move_param_to_meta(skillset_params, :keywords)
      move_param_to_meta(skillset_params, :sample_ticket_ids)
    end

    def move_param_to_meta(skillset_params, key)
      return unless skillset_params.key?(key)

      skillset_params[:meta][key] = skillset_params.delete(key)
    end

    def accessible_permit_keys
      ::SkillCore::Skillsets::Constants::PERMITTED_PARAMS
    end

    def validate_filter_params
      params.permit(SkillCore::Skillsets::Constants::INDEX_PERMITTED_PARAMS)
      filter_validation = SkillCore::Skillsets::FilterValidation.new(params, nil, true)
      render_errors(filter_validation.errors, filter_validation.error_options) unless filter_validation.valid?
    end

    def load_object
      @item = scoper.non_deleted.find_by(id: params[:id])
      render_request_error(:invalid_id, :not_found, id: params[:id]) unless @item
    end

    def options(skillsets)
      options = { root: :skillsets }
      options[:meta] = { total: skillsets.size, deleted: skillsets.deleted.size, archived: skillsets.archived.size }
      options[:include_options] = [:state_changes] if params[:latest].eql?('true')
      options
    end

    def blueprint
      SkillCore::SkillsetBlueprint
    end

    def scoper
      ::Workspace.current.skillsets
    end

    def admin_module
      true
    end

    def feature_name
      :freddy_skillsets
    end
  end
end
