# frozen_string_literal: true

module Freddy
  module Central
    class PushToCentral
      DEFAULT_PAYLOAD_VERSION = '1.0.0'

      def initialize(account: nil, user: nil)
        @account = account || Account.current
        @user = user || User.current
      end

      # Callers (e.g. copilot feature handlers) use #dispatch_feature_event with action: :create | :update | :destroy.
      def dispatch_feature_event(action:, feature_name:, enabled: nil, meta: {}, model: CopilotConstants::FEATURE_MODEL)
        action = action.to_sym
        meta = (meta || {}).with_indifferent_access
        model_properties = build_model_properties(feature_name, enabled, meta)
        inner = build_inner_payload(action: action, model: model, model_properties: model_properties, meta: meta)
        enqueue_payload(
          payload_type: CopilotConstants::FEATURE_PAYLOAD_TYPES[action],
          inner_payload: inner,
          payload_version: DEFAULT_PAYLOAD_VERSION
        )
      end

      def dispatch_tfs_field_event(action:, model_properties:)
        action = action.to_sym
        return unless tfs_dispatch_allowed?(action)

        inner_payload = build_inner_payload(
          action: action,
          model_properties: model_properties.to_h.with_indifferent_access,
          meta: {},
          model: CopilotConstants::TFS_MODEL
        )
        enqueue_payload(
          payload_type: CopilotConstants::TFS_FIELD_PAYLOAD_TYPES[action],
          inner_payload: inner_payload,
          payload_version: DEFAULT_PAYLOAD_VERSION
        )
      end

      private

      def build_model_properties(feature_name, enabled, meta)
        extra = (meta[:model_properties] || {}).with_indifferent_access
        mp = { name: feature_name }.merge(extra.except(:name))
        mp[:enabled] = enabled unless enabled.nil?
        mp
      end

      def build_inner_payload(action:, model:, model_properties:, meta:)
        now = Time.current.utc
        uuid = SecureRandom.uuid.delete('-')
        {
          model: model,
          action: action.to_s,
          action_epoch: now.to_f,
          account_full_domain: @account.full_domain.to_s,
          sub_domain: @account.domain.to_s,
          uuid: uuid,
          actor: actor_payload,
          event_timestamp: now.iso8601(3),
          product_push_timestamp: now.iso8601(3),
          model_properties: model_properties
        }.tap do |h|
          # optional fields aligned with Central feature payloads
          h[:associations] = meta[:associations] if meta.key?(:associations)
          h[:changes] = meta[:changes] if meta.key?(:changes)
          h[:event_info] = meta[:event_info] if meta.key?(:event_info)
          h[:accept] = meta[:accept] if meta.key?(:accept)
          h[:mkp_accept] = meta[:mkp_accept] if meta.key?(:mkp_accept)
        end
      end

      def enqueue_payload(payload_type:, inner_payload:, payload_version:)
        params = {
          account_id: @account.id.to_s,
          freshid_account_id: @account.freshid_account_id.to_s,
          organisation_id: @account.organisation&.org_uid.to_s,
          sub_domain: @account.domain.to_s,
          payload: inner_payload,
          payload_type: payload_type,
          payload_version: payload_version,
          pod: PodConfig['CURRENT_POD'].to_s,
          region: PodConfig['CURRENT_REGION'].to_s,
          service: CopilotConstants::FRESHSERVICE
        }
        params[:skip_payload_building] = true
        LoadBalancedSidekiqWorker.enqueue(FreshPipe, { params: params, version: 2 })
      end

      # Moving forward add a seperate handler for field events and move this business logic to it along with that
      def tfs_dispatch_allowed?(action)
        action == :destroy || @account.freddy_copilot_addon? || @account.freddy_migration_enterprise_addon?
      end

      def actor_payload
        return { id: @user.id, name: @user.name, type: 'agent' } if @user.present?

        {}
      end
    end
  end
end
