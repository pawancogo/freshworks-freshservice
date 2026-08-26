# frozen_string_literal: true

module InstanceManagement
  module Modules
    class ServiceAssetConfiguration < InstanceManagement::Modules::AssetConfiguration
      def scoper # Conditional copy of referred service assets
        Account.current.copyable_im_service_asset_list.where(deleted: 0).includes(EAGER_LOAD_ASSET_ASSOCIATIONS)
      end

      def import(asset, api_name, model_hash, import_options = {})
        validate_workspace_id
        super(asset, api_name, model_hash, import_options)
      end

      def validate_workspace_id
        raise InstanceManagement::Exceptions::ImportValidationException.new(I18n.t('errors.messages.inactive_workspace_id', module_name: 'Service')) if Workspace.current.state != Workspace::WORKSPACE_STATE[:active]
      end
    end
  end
end
