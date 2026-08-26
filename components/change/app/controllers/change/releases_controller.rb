# frozen_string_literal: true
module Change
  class ReleasesController < Change::ApplicationController
    include Itil::Permissions
    include Itil::LinkModulesConcern
    before_action :load_release, :validate_params, :delegator_validation, only: [:update]

    def update
      if type.eql?(Itil::ApiItilConstants::LINK)
        link_release
        load_associated_entities
        render_associated_response
      else
        unlink_release
        head :no_content
      end
    end

    private

    def scoper
      @parent.release&.from_non_archived_ws
    end

    def load_objects
      filter_list? ? load_releases : load_associated_entities
      super(@items)
    end

    def load_releases
      @items = current_account.releases.permissible(api_current_user).latest.includes(:itil_module_status)
    end

    def load_associated_entities
      @items = Array(scoper)
    end

    def blueprint
      ::Release::ReleaseBlueprint
    end

    def esv2_agent_models
      {
        'release' => { model: 'Itil::Release', associations: [ :itil_module_status ] }
      }
    end

    def search_klasses
      Array('Itil::Release')
    end

    def search_context
      :releases_for_changes
    end

    def construct_es_params
      super.merge(get_itil_es_param_for_mod(cname))
    end

    def load_release
      @item = current_account.releases.exclude_archived_ws.permissible(api_current_user).find_by(display_id: params[:id])
      render_errors({ release_display_id: I18n.t('api_error_messages.change_association.release.not_exist') }) unless @item
    end

    def association_validation_class
      ReleaseValidation
    end

    def delegator_params
      { release_id: @item.id, type: type }
    end

    def delegator_class
      ReleaseDelegator
    end

    def link_release
      @parent.link_release(@item.id)
    end

    def unlink_release
      @parent.unlink_release
    end

    def type
      params[cname][:type]
    end
  end
end
