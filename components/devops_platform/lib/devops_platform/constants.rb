# frozen_string_literal: true
module DevopsPlatform
  module Constants
    SUPPORTED_APPLICATION_TYPES = %w(github azure_devops jira).freeze

    DEFAULT_PAGE_SIZE = 30

    DEFAULT_PAGE_NO = 1

    MAXIMUM_SEARCH_QUERY_LIMIT = 3
    MAXIMUM_ALLOWED_IN_SEARCH_FOR_IDS_LIMIT = 10

    ENTITY_TYPE = :entity_type
    PULL_REQUEST = 'pull_request'
    WORK_ITEM = 'work_item'
    PIPELINE_RUN = 'pipeline_run'
    ALLOWED_OBJECT_TYPE = [PULL_REQUEST, WORK_ITEM, PIPELINE_RUN].freeze
    ALLOWED_ACTIONS = %W(associate disassociate).freeze

    INDEX_FIELDS = %W(type entity_type per_page page format version id k).freeze

    HANDLER_CLASS_BY_ENTITY_KEY = {
      pull_request: DevopsPlatform::PullRequestService,
      work_item: DevopsPlatform::WorkItemService,
      pipeline_run: DevopsPlatform::PipelineRunService,
      search_business_entities: DevopsPlatform::SearchBusinessEntitiesService,
    }.freeze

    ACTION_CLASS_BY_NAME = {
      associate: DevopsPlatform::AssociateEntityService,
      disassociate: DevopsPlatform::DisassociateEntityService,
      index: DevopsPlatform::ListAssociatedEntityService,
      associated_urls: DevopsPlatform::ListAssociatedEntityService,
      fetch_alert_config: DevopsPlatform::FetchAlertConfigService
    }.freeze

    ENTITY_TYPES = [
      [:pull_request, 'pull-requests'],
      [:work_item, 'work-items'],
      [:pipeline_run, 'pipeline-runs']
    ].freeze

    ENTITY_TYPES_FOR_URL = Hash[ENTITY_TYPES.map { |i| [i[0], i[1]] }].freeze

    ACCOUNT_STATUS = {
      suspended: 0,
      active: 1,
      trial: 2
    }.freeze

    CHANNEL_URL = '/api/_/devops-platform/channel/'

    ENDPOINTS = {
      devops_associate: '%{entity_id}/associate',
      devops_disassociate: '%{entity_id}/disassociate',
      list_endpoint: '%{type}?entity_id=%{entity_id}&page=%{page}&per_page=%{per_page}',
      associated_urls: '%{entity_id}/%{type}/associated-urls',
      credential: 'credential/%{id}',
      assert: 'assert/%{type}',
      filter_via_devops_association: 'search-business-entities',
      manage_account: 'account',
      fetch_alert_config: '%{app_name}/fetch-alert-users-config'
    }.freeze

    ACCESSIBLE_FIELDS = [
      :application_type,
      :connection_id,
      application_config:{}
    ].freeze

    ACCESSIBLE_FIELDS_DISASSOCIATE = [:disassociate_ids]

    APP_APPLICATION_CONFIG = {
      github: [:org_name, :repo],
      azure_devops: [:org_name, :project],
      jira: [:host_name]
    }.deep_freeze
  end
end
