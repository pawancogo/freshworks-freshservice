# frozen_string_literal: true
Rails.application.reloader.to_prepare do
Freshid.user_class                          = 'User'
Freshid.account_class                       = 'Account'
Freshid.authorization_class                 = 'Authorization'
Freshid.domain_mapping_class                = 'DomainMapping'
Freshid.organisation_class                  = 'Organisation'
Freshid.organisation_account_mapping_class  = 'OrgAccount'
Freshid.events_to_track     = %w[PROFILE_UPDATED USER_ACTIVATED PASSWORD_UPDATED RESET_PASSWORD]
Freshid.v2_events_to_track  = %w[PASSWORD_RESET PASSWORD_CHANGED USER_UPDATED USER_ACTIVATED USER_ID_UPDATED
                                  ORGANISATION_UPDATED ORGANISATION_ACCOUNT_TRANSFERRED ACCOUNT_ORGANISATION_MAPPED
                                  USER_META_INFO ENTRYPOINT_CREATED ENTRYPOINT_UPDATED ENTRYPOINT_DELETED AUTHENTICATION_MODULE_UPDATED
                                  AUTHENTICATION_MODULE_DELETED PORTAL_CREATED PORTAL_UPDATED ACCOUNT_ORG_REASSIGNED]
Freshid.methods_configured_for_retry 		= [:create_account, :delete_account, :update_account, :create_organisation_account_user, :create_activation_hash]
Freshid.redis_client_wrapper = BaseRedis
Freshid.grpc_retry_key = Redis::RedisKeys::FRESHID_GRPC_RETRY_ENABLED
Freshid.methods_configured_for_grpc_retry 		= [
  :create_account,
  :update_account,
  :delete_account,
  :create_user,
  :update_user,
  :delete_user,
  :create_portal,
  :update_portal,
  :delete_portal,
  :create_organisation_account_user,
  :create_entry_point,
  :update_entry_point,
  :delete_entry_point,
  :create_user_alias_label,
  :update_user_alias_label,
  :delete_user_alias_label,
  :create_activation_hash,
  :is_user_account_mapping_exists,
  :list_user_alias_label,
  :create_bundle,
  :get_user,
  :get_organisation,
  :create_product_group,
  :update_product_group,
  :delete_product_group,
  :get_product_group,
  :create_workspace,
  :update_workspace,
  :delete_workspace,
  :get_workspace,
  :update_user_portals,
  :create_user_portal_mapping_batch,
  :update_user_portal_mapping_batch
]
Freshid.prometheus_client = $prom_client unless EnvHelper.skip_prometheus?

Freshid::CallbackMethods.send(:prepend, Freshid::CallbackMethodsExtensions)
Freshid::ApiCalls.send(:prepend, Freshid::ApiCallsExtensions)
Freshid::UserConcern.safe_send(:prepend, Freshid::UserConcernExtensions)
Freshid::SnsErrorNotification.send(:prepend, Freshid::SnsErrorNotificationExtensions)
Freshid::V2::RequestHandler.safe_send(:prepend, Freshid::V2::RequestHandlerExtensions)
Freshid::V2::EventProcessor.safe_send(:prepend, Freshid::V2::EventProcessorExtensions)
end
