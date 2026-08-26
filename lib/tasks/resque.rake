require 'resque/tasks'
require 'resque_scheduler/tasks'
# task "resque:setup" => :environment
namespace :resque do
  task :setup => :environment do
    ['shard_mappings','domain_mappings'].each do |table_name|
      ActiveRecord::Base.connection.schema_cache.columns_hash(table_name)
    end
  end
  Rake::Task["resque:preload"].clear
  # taken exactly from resque gem
  # this is to avoid eager_loading in dev - causing issues with FeaturesObserver
  task :preload => :setup do
    if defined?(Rails) && !Rails.env.development? && Rails.respond_to?(:application)
      # Rails 3
      Rails.application.eager_load!
    elsif defined?(Rails::Initializer)
      # Rails 2.3
      $rails_rake_task = false
      Rails::Initializer.run :load_application_classes
    end
  end
end