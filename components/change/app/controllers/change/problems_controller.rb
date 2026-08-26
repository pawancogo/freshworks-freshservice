# frozen_string_literal: true
module Change
  class ProblemsController < Change::ApplicationController
    include Itil::Permissions
    include Itil::LinkModulesConcern

    def api_search
      load_parent_meta
      load_parent_object
      super
    end

    private

    def scoper
      @parent.list_problems
    end

    def load_objects
      filter_list? ? load_problems : @items = load_associated_entities
      super(@items)
    end

    def load_problems
      @items = current_account.problems.permissible(api_current_user).latest.exclude(@parent.problems_mapping.pluck(:secondary_item_id)).includes(:itil_module_status)
    end

    def load_associated_entities(conditions: {})
      @items = scoper.visible.where(conditions).includes([:itil_module_status, :requester])
    end

    def delegator_class
      ProblemDelegator
    end

    def blueprint
      ::Problem::ProblemBlueprint
    end

    def esv2_agent_models
      {
        'problem' => { model: 'Itil::Problem', associations: [ :itil_module_status ] }
      }
    end

    def search_klasses
      Array('Itil::Problem')
    end

    def search_context
      :problems_for_change
    end

    def search_permit_params
      super | %w(change_id)
    end

    def construct_es_params
      super.tap do |es_params|
        es_params.merge!(get_itil_es_param_for_mod(cname))
        exclusion = "(-change_id:#{@parent.id})"
        current_query = es_params[:freshquery].presence
        es_params[:freshquery] = current_query.present? ? "#{current_query} AND #{exclusion}" : exclusion
      end
    end
  end
end
