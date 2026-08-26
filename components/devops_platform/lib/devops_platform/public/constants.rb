# frozen_string_literal: true

module DevopsPlatform
  module Public
    module Constants
      GITHUB_DEVOPS = DevopsPlatform::DEVOPS_PLATFORM_CONFIG[:github_devops]
      AZURE_DEVOPS = DevopsPlatform::DEVOPS_PLATFORM_CONFIG[:azure_devops]
      JIRA_DEVOPS = DevopsPlatform::DEVOPS_PLATFORM_CONFIG[:jira_devops]
      MKP_CATEGORY_ID = 154
      URL_ENTITIES = Hash[DevopsPlatform::Constants::ENTITY_TYPES.map { |i| [i[1], i[0]] }].freeze
      DEVOPS_APPS_AUTH_MAPPING = {
        GITHUB_DEVOPS => %w[personal_access_token],
        AZURE_DEVOPS => %w[personal_access_token],
        JIRA_DEVOPS => %w[username password]
      }.deep_freeze

      DEVOPS_APPS_TO_FRIENDLY_NAME_MAPPING = {
        'github' => 'Github',
        'azure_devops' => 'Azure DevOps',
        'jira' => 'Jira'
      }.deep_freeze

      DESTROY_ACTION = :destroy

      ACCOUNT_STATUS = {
        active: 'active',
        inactive: 'inactive',
        deleted: 'deleted',
        suspended: 'suspended',
        trial: 'trial'
      }.deep_freeze
    end
  end
end
