require 'rubygems'
require 'pry'
require 'rspec/collection_matchers'
require 'sidekiq/testing'
# Processor loads this; Sidekiq::Testing.inline! does not — needed for Sidekiq::JobRetry::Skip in workers/specs.
require 'sidekiq/job_retry'
require 'sidekiq/job_logger'
require 'rspec/core'

ROOT = File.expand_path(File.join(File.dirname(__FILE__)) + '/..')

# Setup SimpleCov with conditional loading for main tests
require_relative '../lib/simple_cov_helper'
SimpleCovHelper.setup(:main, skip_message: "SimpleCov is disabled via DISABLE_SIMPLECOV=true. Skipping coverage for this test run.")

# GC Tuning for parallel test execution
if ENV['PARALLEL_TEST_GROUPS']
  # Tune GC for memory efficiency during parallel execution
  # These settings reduce peak memory usage at the cost of slightly more GC time
  GC.start(full_mark: true, immediate_sweep: true)

  # Set malloc trimming to return memory to OS more aggressively
  if defined?(GC.malloc_allocated_size)
    # Ruby 3.x: Use compaction to reduce fragmentation
    GC.compact if GC.respond_to?(:compact)
  end
end

%w(
  active_record/railtie
  action_controller/railtie
  action_view/railtie
  action_mailer/railtie
  sprockets/railtie
).each do |railtie|
  require railtie
end
require 'rspec/rails'
# require 'codecov' - TODO: Enable after Continuous Deployment
require 'grpc_mock/rspec'
require 'fileutils'
require 'yaml'
require 'shoulda/matchers'
require 'json_expressions/rspec'
require 'faker'
require_relative 'sidekiq_helper'
require_relative 'support/formatters/file_announcing_formatter'
# Commenting deprecation toolkit which is not needed now
# require 'deprecation_toolkit'
# require "deprecation_toolkit/rspec"
# Commenting deprecation toolkit which is not needed now
begin
  require 'patches/custom_action_dispatch_integration_request_helpers'
rescue LoadError => e
  require "#{Rails.root}/spec/patches/custom_action_dispatch_integration_request_helpers"
end


#DeprecationToolkit::Configuration.test_runner = :rspec
#DeprecationToolkit::Configuration.deprecation_path = 'deprecations'

# class RecordDeprecationWithTrace
#   #extend DeprecationToolkit::ReadWriteHelper

#   def self.trigger(test, collector, _)
#     deprecation_file = recorded_deprecations_path(test)
#     write(deprecation_file, test_name(test) => collector.deprecations)
#   end
# end

#DeprecationToolkit::Configuration.behavior = RecordDeprecationWithTrace
Shoulda::Matchers.configure do |config|
  config.integrate do |with|
    with.test_framework :rspec
    with.library :rails
  end
end


  ENV["RAILS_ENV"] ||= 'test'
  ENV['API_LAYER'] = 'true'
  require File.expand_path(File.join(File.dirname(__FILE__),'..','config','environment'))
  require 'factory_bot'
  # TOD-RAILS3
  require 'authlogic/test_case'

  # Uncomment the next line to use webrat's matchers
  #require 'webrat/integrations/rspec-rails'

  # Requires supporting files with custom matchers and macros, etc,
  # in ./support/ and its subdirectories.
  Dir[File.expand_path(File.join(File.dirname(__FILE__), 'support/tooling/', '*.rb'))].sort.each { |file_path| require file_path }
  Dir[File.expand_path(File.join(File.dirname(__FILE__),'support',  '*.rb'))].sort.each {|f| require f}
  Dir[File.expand_path(File.join(File.dirname(__FILE__),'controllers/shared_examples', '*.rb'))].each {|f| require f}
  Dir[File.expand_path(File.join(File.dirname(__FILE__),'models/shared_examples', '*.rb'))].each {|f| require f}
  Dir[File.expand_path(File.join(File.dirname(__FILE__),'models/shared_examples/itil', '*.rb'))].each {|f| require f}

 ['spec/support/controller_data_fetcher.rb',
  'spec/support/va/operator_helper/dispatcher.rb',
  'spec/support/va/operator_helper/supervisor.rb',
  'spec/support/va/random_case/action.rb',
  'spec/support/va/random_case/condition/dispatcher.rb',
  'spec/support/va/random_case/condition/supervisor.rb',
  'spec/support/va/random_case/event.rb',
  'spec/support/va/random_case/performer.rb',
  'spec/support/va/tester.rb',
  'spec/support/va/tester/action.rb',
  'spec/support/va/tester/condition.rb',
  'spec/support/va/tester/condition/dispatcher.rb',
  'spec/support/va/tester/condition/supervisor.rb',
  'spec/support/va/tester/event.rb',
  'spec/support/va/tester/performer.rb',
  'spec/support/va/rule_helper.rb',
  'spec/support/va/test_case.rb',
  'spec/support/wf/filter_functional_tests_helper.rb',
  'spec/support/wf/test_case_generator.rb',
  'spec/support/wf/operator_helper.rb',
  'spec/support/wf/option_selector.rb',
  'spec/support/wf/test_case.rb',
  'spec/support/google/people_api/client_test_helper.rb',
  'spec/support/controller_macros/instance_methods.rb',
  'spec/patches/workspace.rb',
  'spec/patches/rspec_junit_formatter_patch.rb',
  'spec/support/pom/purchase_order_helper.rb'].each { |file_path| require "#{Rails.root}/#{file_path}" }

  GrpcMock::GrpcStubAdapter.enable!

  # Makes after_commit callbacks to fire in tests for Rails 3+ with transactional_fixtures = true.
  # after_commit callbacks are supported from Rails 5.0+ hence remove this gem when migrating to Rails 5.0+ - https://github.com/rails/rails/pull/18458

  RSpec.configure do |config|

    # If you're not using ActiveRecord you should remove these
    # lines, delete config/database.yml and disable :active_record
    # in your config/boot.rb
    config.example_status_persistence_file_path = "tmp/examples.txt"
    config.expect_with :rspec do |c|
      c.syntax = [:should, :expect]
    end
    config.render_views
    config.add_formatter Formatters::FileAnnouncingFormatter, $stdout
    Kernel.srand config.seed
    Faker::Config.random = Random.new(config.seed)
    # Removed database_cleaner gem as it was not used (PR - https://github.com/freshdesk/itildesk/pull/10860).
    # Setting use_transactional_fixtures = true works in same way as database_cleaner gem for our use case.
    # Hence deprecated database_cleaner in favour of use_transactional_fixtures = true.
    config.use_transactional_fixtures = true
    config.use_instantiated_fixtures  = false
    config.mock_with :rspec
    config.fixture_path = "#{Rails.root}/spec/fixtures/"
    config.include AccountHelper
    config.include AgentHelper
    config.include Authlogic::TestCase
    config.include ControllerHelper
    config.include UsersHelper
    config.include APIHelper, type: :controller
    config.include CustomActionDispatch::Integration::RequestHelpers, type: :controller
    config.include ApiV2Helper, type: :controller

    config.infer_spec_type_from_file_location!
    config.add_setting :account
    config.add_setting :agent
    config.add_setting :timings

    module SpecConstants
      YAML.load_file("#{Rails.root}/spec/spec_constants.yml")[AppConfig[:app_name].to_sym].each { |k, v|
        SpecConstants.const_set(k, v)
      }
    end

    config.before(:all) do
      create_test_account
      @account = Account.first.make_current
      @account_manager = @account.account_managers.first
      Workspace.primary_workspace.make_current
      @agent = get_admin
      @group = Group.first

      @generate_trace = ENV['GENERATE_TRACE'] == 'true'
      FactoryBot.reload if defined?(Spring)
      if @generate_trace
        @trace = nil
        @trace_hash = {}
        @action_mapping_hash = {}
      end
      # to enable V1 controllers to run without raise error.
      ActionController::Parameters.action_on_unpermitted_parameters = nil
      Rails.logger.info "config before all :: workspace :: #{Workspace.primary_workspace.inspect} :: #{Workspace.all.inspect}"
      if Workspace.primary_workspace.present?
        @primary_workspace = Workspace.primary_workspace.make_current
      else
        Rails.logger.info "Workspace not available :: #{Workspace.primary_workspace.inspect} :: #{Workspace.all.inspect}"
      end

      # Setting the default personalization data for nuo_progress_config
      Config.clear_cache_for(:nuo_progress)
      if Config.nuo_progress_config&.dig(:personalization).blank?
        personalization_data = { q1: %w(option1), q2: %w(option1), q3: %w(option1) }.with_indifferent_access
        Config.nuo_progress = (Config.nuo_progress_config || {}).merge({ personalization: personalization_data })
      end
    end

    config.before(:each) do
      Bullet.start_request if defined?(Bullet)
    end

    config.after(:each) do
      if defined?(Bullet)
        Bullet.perform_out_of_channel_notifications if Bullet.notification_collector
        Bullet.end_request
      end
    end

    config.before(:each, freshid: true) do
      @account.set_freshid_key(true)
      stub_request(:any,/freshidtest.local.dev/).to_rack(FakeFreshid)
      @account.agent_password_policy.try(:destroy)
      @account.email_notifications.find_by(notification_type: EmailNotification::PASSWORD_RESET).update_attribute(:agent_notification, false) if @account.email_notifications.find_by(notification_type: EmailNotification::PASSWORD_RESET).present?
      # Create agent invitation email notification
      agent_invitation_email_template = 'Hi {{agent.name_for_email}},<br /><br />Your {{service_desk_name}} account has been created.<br /><br />Click <a href="{{service_desk_url}}">here</a> to go to your account. <br /><br />If the above URL does not work, try copying and pasting it into your browser. Please feel free to contact us, if you continue to face any problems.<br /><br />Regards,<br />{{service_desk_name}}'
      @account.email_notifications.create(notification_type: EmailNotification::USER_INVITATION_FRESHID, requester_notification: false, agent_notification: true, agent_template: agent_invitation_email_template, agent_subject_template: '{{portal_name}} agent invitation') unless @account.email_notifications.find_by(notification_type: EmailNotification::USER_INVITATION_FRESHID)
    end

    config.after(:each, freshid: true) do
      @account.set_freshid_key(false)
      @account.reload
      # Delete Agent Invite email notification
      @account.email_notifications.find_by(notification_type: EmailNotification::USER_INVITATION_FRESHID).try(:delete)
      # Turn on Password reset email notification
      @account.email_notifications.find_by(notification_type: EmailNotification::PASSWORD_RESET).update_attribute(:agent_notification, true)
      # Create default Agent Password Policy
      @account.build_agent_password_policy(
        user_type: 2,
        policies: FDPasswordPolicy::Constants::DEFAULT_PASSWORD_POLICIES,
        configs: FDPasswordPolicy::Constants::DEFAULT_CONFIGS,
        signup: true
      ).save!
    end

    config.before(:each, :type => :controller) do
      User.reset_current
      @request.host = @account.full_domain
      @request.env['HTTP_REFERER'] = '/sessions/new'
      @request.user_agent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_7_5) AppleWebKit/537.36\
                                          (KHTML, like Gecko) Chrome/32.0.1700.107 Safari/537.36"
    end

    config.before(:example, bullet: true) do
      Bullet.n_plus_one_query_enable = true
    end

    config.after(:example, bullet: true) do
      Bullet.n_plus_one_query_enable = false
    end

    config.around(:each) do |example|
      begin
        original_redis_others = defined?($redis_others) ? $redis_others : nil
        I18n.locale = I18n.default_locale
        example.run
      ensure
        I18n.locale = I18n.default_locale
        $redis_others = original_redis_others
      end
    end

    # Setting action_on_unpermitted_parameters to :raise when v2_controller is true
    config.around(:each, :v2_controller) do |example|
      begin
        ActionController::Parameters.action_on_unpermitted_parameters = :raise
        example.run
      ensure
        ActionController::Parameters.action_on_unpermitted_parameters = nil
      end
    end

    config.before(:each) do |x|
      $s3_buckets = Hash.new { |hash, key| hash[key] = {} }
      # We are finding the object instead of reloading since @account.reload
      # still persists the memoized instance variable causing flaky specs
      @account = Account.fetch_by_id(@account.id)
      if Account.current
        Account.fetch_by_id(Account.current.id)&.make_current
      else
        @account.make_current
      end
      Workspace.primary_workspace.make_current if Workspace.primary_workspace
      # po_form = @account.build_purchase_order_form(name: 'Purchase Order Form'.freeze, fields: [])
      # po_form.save!
      # @account.purchase_order_form.update({ fields: [ { default: false, position: 1, deleted: false, required: false, label: Faker::Lorem.word, type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], choices: [{ 'value' => 'choice1', 'id' => '1', 'dependent_ids' => {}, 'position' => 1 }, { 'value' => 'choice2', 'id' => '2', 'dependent_ids' => {}, 'position' => 2 }], fields: [], field_options: {}, dom_type: 'dropdown', custom: true, column_type_blob: false } ] })
      RequestStore.clear! unless x.metadata[:without_clearing_requeststore]
      # User.current is Thread.current[:user], not RequestStore; clear it so examples do not inherit
      # a user from a prior example (flaky validations on Solution::Folder and similar).
      User.reset_current
      Redis.current.flushdb
      @agent.reload if @agent.present?
      ActsAsTenant.current_tenant = @account
      if @generate_trace
        # Write trace data to file
        @case_id = x.metadata[:full_description]
        @trace = TracePoint.new(:line) do |tp|
          if YAML.load_file(Rails.root.join("/runway/ci.yml"))['impactracer']['trace_to_ignore'].map { |path| tp.path.exclude?(path) }.all?(true)
            file_name = tp.path.split("#{Rails.root}").last
            method_name = tp.method_id
            line_no = tp.lineno
            if @trace_hash.key?(file_name)
              if @trace_hash[file_name].key?(method_name)
                if @trace_hash[file_name][method_name].key?(line_no)
                  @trace_hash[file_name][method_name][line_no] << @case_id
                else
                  @trace_hash[file_name][method_name][line_no] = [@case_id]
                end
              else
                @trace_hash[file_name][method_name] = {
                  line_no => [@case_id]
                }
              end
            else
              @trace_hash[file_name] = {
                method_name => {
                 line_no => [@case_id]
                }
              }
            end
          end
        end
        @trace.enable
      end
    end

    config.before(:all, account_mode: :msp) do
      stub_fake_services
      SeedFu::PopulateSeed.populate('spec/fixtures/seeds') unless Account.msp.exists?
      @account = Account.msp.first.make_current
      if Workspace.primary_workspace
        @primary_workspace = Workspace.primary_workspace.make_current
      else
        @account.workspaces.first.make_current
      end
    end

    config.around(:each, account_mode: :msp) do |example|
      # We are finding the object instead of reloading since @account.reload
      # still persists the memoized instance variable causing flaky specs
      @account = Account.fetch_by_id(@account.id)
      @account.make_current
      Workspace.primary_workspace.make_current if Workspace.primary_workspace
      @agent = get_admin
      example.run
    ensure
      Account.reset_current_account
    end

    config.before(:each, account_mode: :msp) do
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)
    end

    config.before(:each, account_mode: :msp, type: :controller) do
      User.reset_current
      @request.host = @account.full_domain
      @request.env['HTTP_REFERER'] = '/sessions/new'
      @request.user_agent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_7_5) AppleWebKit/537.36\
                                          (KHTML, like Gecko) Chrome/32.0.1700.107 Safari/537.36"
    end

    config.define_derived_metadata(file_path: %r{/spec/workers/}) do |x|
      x[:type] = :worker
    end

    # Add controller action to tracer action mapping
    config.after(:each, type: :controller) do |spec_name|
      @action_mapping_hash[@case_id] = [spec_name.metadata[:described_class].to_s, request.params[:action]] if @generate_trace
    end

    config.after(:each) do
      @trace.disable if @generate_trace
    end

    config.after(:all) do
      if @generate_trace
        @trace_hash.each do |file, method_hash|
          file_path = "#{Rails.root}/tmp/tracer/#{file}.json"
          if File.exist?(file_path)
            existing_content = JSON.parse(File.read(file_path))
            existing_content = {} unless existing_content.is_a?(Hash)
            method_hash.each do |method_name, lines|
              if existing_content.key?(method_name)
                lines.each do |line, cases|
                  if existing_content[method_name].key?(line)
                    existing_content[method_name][line] |= cases
                  else
                    existing_content[method_name][line] = cases
                  end
                end
              else
                existing_content[method_name] = lines
              end
            end
            new_content = existing_content
          else
            parent_dir = File.dirname(file_path)
            FileUtils.mkdir_p(parent_dir) unless File.exist?(parent_dir)
            new_content = method_hash
          end
          trace_file = File.open(file_path, "w")
          trace_file.write(new_content.to_json)
          trace_file.close
        end
        mapping_hash = { "action_mapping" => @action_mapping_hash }
        mapping_file_path = "#{Rails.root}/tmp/tracer/action_mapping.json"
        if File.exist?(mapping_file_path)
          existing_mapping_hash = JSON.parse(File.read(mapping_file_path))
          existing_content = {} unless existing_content.is_a?(Hash)
          mapping_hash.deep_merge!(existing_mapping_hash)
        end
        mapping_file = File.open(mapping_file_path, "w")
        mapping_file.write(mapping_hash.to_json)
        mapping_file.close
      end
    end
  end




public

require_relative 'support/sidekiq_worker_extensions'

  class ActionController::TestResponse < ActionDispatch::TestResponse
    def body
      CGI.unescape_html super
    end
  end

  class Faker::Internet < Faker::Base
    def self.email(name=nil)
      safe_email(name: name || Faker::Lorem.characters(number: 25))
    end
  end

  class MockSMTP
    def initialize
      @delivered_mails = []
    end

    def deliver!(mail)
      @delivered_mails << mail
    end

    def delivered_mails
      @delivered_mails
    end

    def clear_mails
      @delivered_mails = []
    end
  end

# https://github.com/rails/rails/issues/34790 - fix for this issue

if RUBY_VERSION>='2.6.0'
  if Rails.version < '5'
    class ActionController::TestResponse < ActionDispatch::TestResponse
      def recycle!
        # hack to avoid MonitorMixin double-initialize error:
        @mon_mutex_owner_object_id = nil
        @mon_mutex = nil
        initialize
      end
    end
  else
    puts "Monkeypatch for ActionController::TestResponse no longer needed"
  end
end

if Rails.env.test?
  class ActiveRecord::Base
    mattr_accessor :shared_connection
    @@shared_connection = nil

    def self.connection
      return retrieve_connection if Thread.current[:sandbox_rspec]
      @@shared_connection || retrieve_connection
    end
  end
  # Forces all threads to share the same connection. This works on
  # Capybara because it starts the web server in a thread.
  # http://blog.plataformatec.com.br/2011/12/three-tips-to-improve-the-performance-of-your-test-suite/
  ActiveRecord::Base.shared_connection = ActiveRecord::Base.connection
end

def fix_fields_sequence(fields)
  fields.each_with_index do |f_d, indx|
    f_d[:position] = indx + 1 unless f_d[:position] && (f_d[:position] == (indx + 1))
  end
end

def read_json_file(file_path, symbolize_flag = true)
  JSON.parse(File.read(file_path), symbolize_names: symbolize_flag)
end

def construct_output_helper(data)
  if data.is_a?(Array)
    data.map do |d|
      construct_output_helper(d)
    end
  else
    if data.include?(:translation_key)
      [I18n.t(data[:translation_key], **data[:translation_args])]
    else
      data[:attribute_val].present? ? ["#{data[:attribute_name]} #{data[:attribute_val]}"] : ["#{data[:attribute_name]}"]
    end
  end
end

def construct_output(file_path)
  translation_data = read_json_file(file_path)
  translation_data.map do |data|
    construct_output_helper(data)
  end
end

# This file is copied to ~/spec when you run 'ruby script/generate rspec'
# from the project root directory.
