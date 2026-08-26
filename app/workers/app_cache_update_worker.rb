# frozen_string_literal: true

class AppCacheUpdateWorker < MigrationTemplates::TenantJobExecutor
  class << self
    def conditions_for_tenant_scoper(args)
      shard_name = args[:shard_name]
      plan_id = args[:plan_id]
      last_processed_account = BaseRedis.get_key("#{Portal::APP_CACHE_VERSION}_lpa_#{shard_name}_#{plan_id}").to_i
      { conditions: ["accounts.id > #{last_processed_account} AND subscription_plan_id = #{plan_id} AND subscriptions.state = 'active'"], joins: :subscription }
    end

    def process_per_tenant(account, args)
      begin
        Sharding.run_on_replica do
          process_portals
          BaseRedis.set_key_with_expiry("#{Portal::APP_CACHE_VERSION}_lpa_#{args[:shard_name]}_#{args[:plan_id]}", 7.days, account.id)
        end
      rescue InfraAlertProcessor::DbBottleneckError
        NewRelic::Agent.notice_error(InfraAlertProcessor::DbBottleneckError, description: "Skipping app cache update for Shard - #{args[:shard_name]} due to db replication lag ")
      end
      args
    end

    private

    def process_portals
      support_url = Account.current.support_v2? ? 'support_v2' : 'support'
      Account.current.portals.each do |portal|
        controller, theme_file_version = get_controller_and_version(portal, support_url)
        process_theme_request(portal, controller, support_url, theme_file_version)
      end
    end

    def get_controller_and_version(portal, support_url)
      case support_url
      when 'support_v2'
        version = portal.portal_designer? ? "#{Portal::APP_CACHE_VERSION}#{portal.current_version.updated_at.to_i}" : "#{Portal::APP_CACHE_VERSION}#{portal.template.updated_at.to_i}"
        [Theme::SupportV2Controller.new, version]
      else
        [Theme::SupportController.new, "#{Portal::APP_CACHE_VERSION}#{portal.template.updated_at.to_i}"]
      end
    end

    def process_theme_request(portal, controller, support_url, theme_file_version)
      request = ActionDispatch::TestRequest.create(
        'HTTP_HOST' => portal.main_portal? ? Account.current.full_domain : portal.portal_url,
        'PATH_INFO' => "/#{support_url}/theme.css",
        'QUERY_STRING' => "v=#{theme_file_version}",
        'REQUEST_METHOD' => 'GET',
        'HTTP_ACCEPT' => 'text/css',
        'rack.url_scheme' => 'https'
      )
      controller.request = request
      controller.response = ActionDispatch::Response.new
      controller.process(:index)
    end
  end
end
