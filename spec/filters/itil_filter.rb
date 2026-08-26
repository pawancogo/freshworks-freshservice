# [FORUMS_CHECK] : can be removed completely once collab is out.
#Coverage Exclusion
require File.join(File.dirname(__FILE__), '.', 'spec_filter')

class ItilFilter < SpecFilter

  ITIL_FILTERS = [
    'lib/support/v2_path.rb',
    'search', 'reports', 'companies', 'company',
    'discussions', 'theme', 'xml', 'forum', 'fdadmin',
		'billing/config/',
		'app/controllers/subscription_admin',
    'app/controllers/admin/widget_config_controller.rb',
    'app/controllers/admin/zen_import_controller.rb',
    'app/controllers/application_controller.rb',
    'app/controllers/customers_controller.rb',
    'app/controllers/health_check_controller.rb',
    'app/controllers/helpdesk/reminders_controller.rb',
    'app/controllers/mailgun_controller.rb',
    'app/controllers/referrals_controller.rb',
    'app/controllers/s3_private_url_controller.rb',
    'app/controllers/integrations/oauth_util_controller.rb',
		'lib/export/project/new_gen_project_data_migrator.rb',
		'lib/export/project/csv_util.rb',
		'app/helpers/helpdesk/leaderboard_helper.rb',
    'lib/migration_service/',
		# app ecosystem unused code
		'app/helpers/admin/marketplace/installed_extensions_helper.rb',
		'app/workers/integrations/workflowmax_worker.rb',
		'lib/integrations/workflow_max/api.rb',
		'lib/omniauth/strategies/workflow_max.rb',
		'app/controllers/integrations/workflow_max_controller.rb',
		'app/workers/integrations/fetch_yammer_posts.rb',
		'app/workers/integrations/yammer_feed_worker.rb',
		'lib/integrations/sync_yammer.rb',
		'app/models/integrations/yammer_feed.rb',
		'lib/authentication_system.rb',
		'lib/integrations/actions_util.rb',
		'lib/marketplace/helper_methods.rb',
		'app/helpers/admin/marketplace/common_helper.rb',
		'app/controllers/admin/marketplace/installed_extensions_controller.rb',
		'lib/marketplace/inst_ext_controller_methods.rb',
		'lib/marketplace/data_api_concern.rb',
		'app/controllers/calendar_integration_controller.rb',
		'app/helpers/integrations/applications_helper.rb',
		# lib/integrations/slack/slack_util.rb',
		'lib/omniauth/strategies/slack.rb',
		'app/workers/integrations/slack_reminder_worker.rb',
		'app/workers/integrations/slack_reminder_worker.rb',
		'lib/integrations/slack/slackv2_util.rb',
		'lib/integration_services/services/slack_service.rb',
		'app/controllers/integrations/slack_v2_controller.rb',
		'lib/integrations/rule_action_handler.rb',
		'lib/integrations/slack/slack_configurations_util.rb',
		'lib/integration_services/services/freshrelease/slack_resource.rb',
		'components/service_bot/lib/integration_services/services/slack/im_resource.rb',
		'components/service_bot/lib/integration_services/services/slack/channel_resource.rb',
		'components/service_bot/lib/integration_services/services/slack/team_resource.rb',
		'components/service_bot/lib/integration_services/services/slack/formatter/message_formatter.rb',
		'components/service_bot/lib/integration_services/services/slack/user_resource.rb',
		'components/service_bot/lib/integration_services/services/slack/slack_resource.rb',
		'components/service_bot/lib/integration_services/services/slack/formatter/attachment_formatter.rb',
		'components/service_bot/lib/integration_services/services/slack/auth_resource.rb',
		'components/service_bot/lib/integration_services/services/slack/processor/ticket_processor.rb',
		'components/service_bot/lib/integration_services/services/slack/chat_resource.rb',
		'components/service_bot/lib/integration_services/services/slack/formatter/base_formatter.rb'
	]

	FD_UNWANTED = [
		'app/controllers/admin/products_controller.rb',
		'app/controllers/helpdesk/visitor_controller.rb',
		'app/controllers/topics_controller.rb',
		'app/controllers/helpdesk/subscriptions_controller.rb',
		'app/controllers/subscriptions_controller.rb',
		'app/controllers/google_login_controller.rb',
		'app/controllers/google_signup_controller.rb',
		'app/controllers/posts_controller.rb',
		'app/controllers/monitorships_controller.rb',
		'app/controllers/contacts_controller.rb',
		'app/controllers/integrations/cti/customer_details_controller.rb'
	]

	FS_FILTERS = [ ITIL_FILTERS, FD_UNWANTED, SpecFilter::SPEC_FILTERS ].flatten
  # We can add relevant files names here which we want to include in coverage.
	ITIL_FILES_TO_BE_ADDED_IN_COVERAGE = [
		'app/mailers/itil/notifier.rb',
		'lib/cmdb/asset_search_with_filter.rb', 'lib/search/v2/global_device42_search_handler.rb', 'lib/search/search_result_json.rb', 'app/controllers/search/v2/spotlight_controller.rb', 'components/solution/lib/articles/api_search.rb', 'api/app/constants/api_search_constants.rb',
		'app/controllers/fdadmin/accounts_controller.rb', 'app/controllers/subscription_admin/accounts_controller.rb',
		'lib/fdadmin/accounts_controller_methods.rb', 'app/controllers/fdadmin/freshops_pod_controller.rb', 'lib/federated_search.rb',
		'lib/federated_search/datasource/activate.rb', 'lib/federated_search/datasource/crawlable.rb', 'lib/federated_search/datasource/create.rb',
		'lib/federated_search/datasource/delete.rb', 'lib/federated_search/datasource/get_datasource.rb', 'lib/federated_search/datasource/index.rb',
		'lib/federated_search/datasource/sync_history.rb', 'lib/federated_search/datasource/update.rb', 'app/controllers/fdadmin/account_tools_controller.rb', 'app/controllers/search/v2/suggest_controller.rb',
		# Freshrelease files - explicitly include in coverage
		'lib/freshrelease_config.rb', 'lib/integrations/freshrelease/api.rb'
	]

  def matches?(src)
    !include_in_coverage?(src) && FS_FILTERS.find { |file| src.filename =~ /#{file}/ }
  end

  def include_in_coverage?(src)
    ITIL_FILES_TO_BE_ADDED_IN_COVERAGE.find { |file| src.filename =~ /#{file}/ }
  end
end
