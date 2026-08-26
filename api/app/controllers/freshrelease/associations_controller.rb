# frozen_string_literal: true

module Freshrelease
  class AssociationsController < ApiApplicationController
    include Freshrelease::BaseControllerMethods
    include FreshreleaseConfig
    include Itil::PermissibleMethods

    skip_before_action :load_object
    before_action :load_fs_entity, only: %i[link unlink]
    before_action :load_integrated_resources, only: :associated_items

    def link
      return render_request_error(:duplicate_link, :unprocessable_entity) if existing_link?
      add_fr_resource(fr_data, fs_data, fr_type)
      @response_data = @entity
      render '/response', status: :ok
    end

    def bulk_link
      @added_links = {}
      @resource_ids = params[:remote_resource_ids]
      validate_input_ids
      validate_existing_associations
      entities = @loaded_entities.group_by(&:display_id)
      @resource_ids.each do |entity_id|
        access_forbidden(entity_id) and next unless edit_access?(entities[entity_id].first)
        add_fr_resource(fr_data, fs_data.merge({'remote_resource_id' => entity_id}), fr_type)
        @added_links.merge!({ entity_id => {http_code: 201, entity: entities[entity_id] }})
      end
      @response_data = @added_links
      render '/response', status: :ok
    end

    def unlink
      return render_request_error :access_denied, 403 if public_api? && !edit_access?(@entity)

      integrated_resource = @installed_app.integrated_resources.find_by!(unlink_params)
      integrated_resource.destroy!

      # Push the dissociation activity to central
      log_activity(unlink_params[:local_integratable_type], unlink_params[:local_integratable_id], params[:fr_type], 'detached')
      @response_data = { status: :ok }
      render '/response', status: :ok
    end

    def associated_items
      entity_ids = @int_resources.pluck(:local_integratable_id)
      entities = scoper.where(display_id: entity_ids)
      @response_data = entities
      render '/response', status: :ok
    end

    private

    def public_api?
      request.headers['HTTP_X_PUBLIC_API'].present? && request.headers['HTTP_X_PUBLIC_API'] == 'true'
    end

    def access_forbidden(entity_id)
      @added_links.merge!({ entity_id => { http_code: 403, message: I18n.t('freshrelease.access_denied') }})
    end

    def load_fs_entity
      @entity = scoper.find_by!(display_id: params[:id])
    end

    def load_integrated_resources
      @int_resources = @installed_app.integrated_resources.where(local_integratable_type: params[:fs_type], remote_integratable_id: params[:id])
    end

    def unlink_params
      {
        local_integratable_type: fs_integratable_type,
        local_integratable_id: params[:id],
        remote_integratable_id: params[:fr_entity_id]
      }
    end

    def existing_link?
      remote_integratable_id = fr_data[fr_type]['key']
      local_integratable_id = fs_data['remote_resource_id']
      local_integratable_type = fs_data['remote_resource_type']
      @installed_app.integrated_resources.find_by(local_integratable_id: local_integratable_id, local_integratable_type: local_integratable_type, remote_integratable_id: remote_integratable_id)
    end

    def check_existing_associations
      @installed_app.integrated_resources.where(local_integratable_id: @resource_ids, local_integratable_type: fs_data['remote_resource_type'], remote_integratable_id: fr_data[fr_type]['key']).pluck(:local_integratable_id)
    end

    def fs_data
      {
        remote_resource_type: fs_integratable_type,
        remote_resource_id: params[:id]
      }.as_json
    end

    def fr_data
      { fr_type => { 'key' => params[:resource_id] } }
    end

    def fr_type
      params[:fr_type]
    end

    def validate_input_ids
      @loaded_entities = scoper.where(display_id: @resource_ids)
      valid_entity_ids = @loaded_entities.pluck(:display_id)
      invalid_entity_ids = @resource_ids - valid_entity_ids || []
      invalid_entity_ids.each { |entity_id| @added_links.merge!({ entity_id => { http_code: 400, message: I18n.t('freshrelease.invalid_id', id: entity_id) }}) }
      @resource_ids = valid_entity_ids
    end

    def validate_existing_associations
      associated_entity_ids = check_existing_associations || []
      associated_entity_ids.each { |entity_id| @added_links.merge!({ entity_id => { http_code: 400, message: I18n.t('freshrelease.association_exists') }}) }
      @resource_ids -= associated_entity_ids
    end
  end
end
