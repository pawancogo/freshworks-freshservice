# frozen_string_literal: true
Rails.application.reloader.to_prepare do
module Helpdesk::Initializers::FeatureExtensions
  def self.included(base)

    base.class_eval do
      include ::UtilityConcerns::CentralService

      attr_accessor :central_operation
      central_publishable central_target: :feature, blueprint: FeatureBlueprint, on: [:create, :destroy]

      after_create_commit :create_feature_for_im_sandbox_accounts, if: -> { account.reverse_sync_for_im_sandbox_accounts? && !im_reverse_sync_exclude_list.include?(to_sym) }
      after_destroy_commit :delete_feature_for_im_sandbox_accounts, if: -> { account.reverse_sync_for_im_sandbox_accounts? && !im_reverse_sync_exclude_list.include?(to_sym) }

      def class_name
        'Features::Feature'.freeze
      end

      def central_v2_operation
        if central_operation
          central_operation
        else
          super()
        end
      end
    end
  end

  def im_reverse_sync(feature_action, feature_name, options = {})
    Account.current.features.safe_send(feature_name).safe_send(feature_action)
  end

  def create_feature_for_im_sandbox_accounts
    upsert_feature_im_cloned_accounts(:create)
  end

  def delete_feature_for_im_sandbox_accounts
    upsert_feature_im_cloned_accounts(:destroy)
  end

  def upsert_feature_im_cloned_accounts(feature_action)
    SidekiqWorker.enqueue(InstanceManagement::ReverseSyncWorker, {
      account_id: account_id,
      model_name: 'Features::Feature',
      entity_api_name: to_sym,
      operation: feature_action
    })
  end

  def im_reverse_sync_exclude_list
    %i(msp_plugin)
  end
end

Features::Feature.send :include, Helpdesk::Initializers::FeatureExtensions
end
