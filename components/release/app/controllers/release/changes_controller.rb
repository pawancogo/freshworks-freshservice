# frozen_string_literal: true
module Release
  class ChangesController < Release::ApplicationController
    include Itil::Permissions
    include Itil::LinkModulesConcern

    private

    def scoper
      @parent.list_changes
    end

    def load_objects
      filter_list? ? load_changes : @items = load_associated_entities
      super(@items)
    end

    def load_changes
      @items = current_account.itil_changes.permissible(api_current_user).visible.changes_for_release.includes(:itil_module_status)
    end

    def load_associated_entities(conditions: {})
      @items = scoper.visible.where(conditions).includes([:itil_module_status, :requester])
    end

    def delegator_class
      ChangeDelegator
    end

    def blueprint
      ::Change::ChangeBlueprint
    end

    def esv2_agent_models
      {
        'change' => { model: 'Itil::Change', associations: [ :itil_module_status ] }
      }
    end

    def search_klasses
      Array('Itil::Change')
    end

    def search_context
      :changes_for_release
    end

    def construct_es_params
      super.merge(get_itil_es_param_for_mod(cname))
    end
  end
end
