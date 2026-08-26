# frozen_string_literal :true
module SearchService
  module Constants
  	MULTI_QUERY_PATH = "#{ES_V2_CONFIG[:esv2_service_host]}/v1/#{ES_V2_CONFIG[:product_name]}/%{account_id}/multi_query"
    QUERY_PATH = "#{ES_V2_CONFIG[:esv2_service_host]}/v1/#{ES_V2_CONFIG[:product_name]}/%{account_id}/query"
    ITAM_MULTI_QUERY_PATH = "#{ES_V2_CONFIG[:esv2_service_host]}/v2/#{ES_V2_CONFIG[:product_name]}/%{account_id}/multi_query"
    ITAM_QUERY_PATH = "#{ES_V2_CONFIG[:esv2_service_host]}/v2/#{ES_V2_CONFIG[:product_name]}/%{account_id}/query"
    LIST_PATH = "#{ES_V2_CONFIG[:esv2_service_host]}/v1/list/#{ES_V2_CONFIG[:product_name]}/%{account_id}/%{document_name}"
    TENANTS_PATH = "#{ES_V2_CONFIG[:esv2_service_host]}/v1/#{ES_V2_CONFIG[:product_name]}/accounts"
    TENANT_PATH = "#{ES_V2_CONFIG[:esv2_service_host]}/v2/#{ES_V2_CONFIG[:product_name]}/accounts/%{account_id}"
    WRITE_PATH = "#{ES_V2_CONFIG[:esv2_service_host]}/v1/#{ES_V2_CONFIG[:product_name]}/%{account_id}/%{document_name}/%{id}"
    DELETE_PATH = "#{ES_V2_CONFIG[:esv2_service_host]}/v1/#{ES_V2_CONFIG[:product_name]}/%{account_id}/%{document_name}/%{id}"
    DELETE_WITH_VERSION_PATH = "#{ES_V2_CONFIG[:esv2_service_host]}/v2/#{ES_V2_CONFIG[:product_name]}/%{account_id}/%{document_name}/%{id}"
    ALIAS_DELETE_PATH = "#{ES_V2_CONFIG[:esv2_service_host]}/v1/#{ES_V2_CONFIG[:product_name]}/%{account_id}/%{document_name}"
    MULTI_AGGREGATE_PATH = "#{ES_V2_CONFIG[:esv2_service_host]}/v1/analytics/#{ES_V2_CONFIG[:product_name]}/%{account_id}/multi_aggregate"
    AGGREGATE_PATH = "#{ES_V2_CONFIG[:esv2_service_host]}/v1/analytics/#{ES_V2_CONFIG[:product_name]}/%{account_id}/aggregate"
    CRAWLER_PATH = "#{ES_V2_CONFIG[:esv2_service_host]}/v2/crawler/#{ES_V2_CONFIG[:product_name]}/%{account_id}/%{document_name}/%{id}"
    # UPDATE_QUERY_PATH = "#{ES_V2_CONFIG[:esv2_service_host]}/v2/#{ES_V2_CONFIG[:product_name]}/%{account_id}/%{document_name}"
    SUPPORTED_LANGUAGES = ["ja-JP"].deep_freeze
    FQL_MAX_LIMIT = 256
  end
end
