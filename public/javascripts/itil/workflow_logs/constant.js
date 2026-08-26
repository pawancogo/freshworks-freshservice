WF_LOG_CONSTANTS = {
	API_URL_LIST :{
		FILTERED_INDEX: API_V2_PATH + "/workflow_execution_logs/filtered_index",
		SAVE_SORT: API_V2_PATH + "/workflow_log_views/save_sort",
		COLUMN_SAVE: API_V2_PATH + "/workflow_log_views/save"
	},
   WEBREQUEST_LOG_PARAMS: ['workflow_title', 'node_label', 'status', 'node_type', 'source', 'source_type'],
   WEBREQUEST_JSON_PARAMS: ['request_body_new', 'headers_new', 'response_body_new', 'response_headers_new'],
   REQUEST_BODY_NEW: 'request_body_new'
}