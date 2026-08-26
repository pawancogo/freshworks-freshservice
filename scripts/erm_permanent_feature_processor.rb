# frozen_string_literal: true
require 'yaml'

class ErmPermanentFeatureProcessor
  ERM_CONFIG_FILES = Dir['config/erm.yml'] + Dir['config/erm/**.yml']
  MIGRATION_DIR = 'db/migrate'
  ACCOUNT_FEATURES_FILE = 'lib/account_features.rb'
  SCHEMA_FILE = 'db/schema.rb'

  PLAN_HIERARCHY = {
    starter: [:new_signups, :starter, :growth, :pro, :enterprise, :businessteampro],
    growth: [:new_signups, :growth, :pro, :enterprise],
    pro: [:new_signups, :pro, :enterprise],
    enterprise: [:new_signups, :enterprise],
    core: [:msp_new_signups, :core],
    businessteampro: [:esm_new_signups, :businessteampro]
  }

  def process
    process_permanent_features
  end

  private

  def process_permanent_features
    new_feature_candidates = parse_new_permanent_features
    initialize_plans_cache_for_features(new_feature_candidates.keys)

    new_permanent_features = filter_permanent_features_with_cache(new_feature_candidates)
    if new_permanent_features.empty?
      puts 'No new permanent features found'
      return true
    end

    features_to_process = filter_existing_features(new_permanent_features)
    if features_to_process.empty?
      puts '✅ All new permanent features already have migration files - no changes needed'
      return true
    end

    generated_count = generate_migrations_for_features(features_to_process)
    update_schema_version if generated_count > 0
    true
  rescue StandardError => e
    puts "Error processing ERM permanent features: #{e.message}\n#{e.backtrace.join("\n")}"
    false
  end

  def filter_existing_features(new_permanent_features)
    new_permanent_features.reject do |feature_name, _|
      if migration_file_exists_for_feature?(feature_name)
        puts "⏭️ Skipping #{feature_name}: migration file already exists"
        true
      else
        false
      end
    end
  end

  def generate_migrations_for_features(features_to_process)
    puts "📝 Generating migrations for #{features_to_process.keys.size} feature(s): #{features_to_process.keys.join(', ')}"
    base_timestamp = Time.now.strftime('%Y%m%d%H%M%S').to_i
    index = generated_count = 0

    features_to_process.each do |feature_name, feature_config|
      next if feature_config.nil?
      begin
        puts "🚀 Generating migration for feature: #{feature_name}"
        generate_migration_file_for_feature(feature_name, feature_config, (base_timestamp + index).to_s)
        puts "✅ Migration file generated successfully for feature: #{feature_name}"
        generated_count += 1
      rescue StandardError => e
        puts "❌ Failed to generate migration for #{feature_name}: #{e.message}"
      end
      index += 1
    end

    puts "🎉 Successfully generated #{generated_count} migration file(s)"
    generated_count
  end

  def migration_file_exists_for_feature?(feature_name)
    Dir.glob(File.join(MIGRATION_DIR, "*_add_#{feature_name}_to_erm_cache.rb")).any?
  end

  # Parse all ERM files to find new permanent features
  def parse_new_permanent_features
    old_features = {}
    new_features = {}

    ERM_CONFIG_FILES.each do |file|
      next unless File.exist?(file)
      old_content = `git show origin/prestaging:#{file}` rescue {}
      old_config = YAML.load(old_content) || {}
      new_config = YAML.load_file(file) || {}
      old_features.merge!(old_config['features'] || {})
      new_features.merge!(new_config['features'] || {})
    end

    new_feature_keys = new_features.keys - old_features.keys

    new_feature_keys.each_with_object({}) do |feature_name, result|
      feature_config = new_features[feature_name]
      result[feature_name] = feature_config if feature_config && feature_config['type'] == 'permanent' && feature_config['account_type'] == 'all'
    end
  rescue StandardError => e
    puts "Error parsing ERM features: #{e.message}"
    raise e
  end

  def filter_permanent_features_with_cache(feature_candidates)
    feature_candidates.select do |feature_name, _feature_config|
      !(@plans_cache[feature_name] || []).empty?
    end
  end

  def initialize_plans_cache_for_features(feature_names)
    @plans_cache = {}
    feature_names.each do |feature_name|
      @plans_cache[feature_name] = get_plans_for_feature(feature_name)
    end
  end

  def account_features_content
    @account_features_content ||= `git show origin/prestaging:#{ACCOUNT_FEATURES_FILE}`
  end

  def get_plans_for_feature(feature_name)
    plans_and_features = extract_plans_and_features(account_features_content)
    feature_symbol = feature_name.to_sym

    plans_and_features.filter_map do |plan_name, plan_config|
      features = plan_config[:features] || []
      plan_name if features.include?(feature_symbol)
    end
  rescue => e
    puts "Error parsing account features: #{e.message}"
    []
  end

  def extract_plans_and_features(content)
    content.scan(/(\w+):\s*\{[^}]*features:\s*\[(.*?)\]/m).to_h do |plan_name, features_content|
      features = features_content.scan(/:(\w+)/).flatten.map(&:to_sym)
      [plan_name.to_sym, { features: features }]
    end
  end

  def generate_migration_file_for_feature(feature_name, feature_config, timestamp)
    migration_path = File.join(MIGRATION_DIR, "#{timestamp}_add_#{feature_name}_to_erm_cache.rb")
    # Load and merge ERM configs safely
    merged_features = {}
    ERM_CONFIG_FILES.each do |file_path|
      next unless File.exist?(file_path)
      begin
        config = YAML.load_file(file_path) || {}
        file_features = config['features'] || {}
        merged_features.merge!(file_features)
      rescue StandardError => e
        puts "Warning: Failed to load #{file_path}: #{e.message}"
        next
      end
    end
    File.write(migration_path, generate_migration_content_for_feature(feature_name, feature_config, merged_features))
  end

  def generate_migration_content_for_feature(feature_name, feature_config, features_config)
    class_name = "Add#{camelize(feature_name)}ToErmCache"
    up_method_body = generate_cache_operations(feature_name, feature_config['account_type'])

    <<~MIGRATION
      # frozen_string_literal: true
      class #{class_name} < ActiveRecord::Migration[6.1]
        shard :none

        def self.up
          begin
            # Print the current version of ERM cache
            current_version = Erm.config.store.get(Erm::Store.send(:key, 'cache_version'))
            puts "Current ERM cache version: \#{current_version}"

            # Enable #{feature_name} for all accounts for applicable cache keys
            puts 'Adding ERM feature: #{feature_name} for itsm'
      #{up_method_body}
            # Print the updated version of ERM cache
            new_version = Erm.config.store.get(Erm::Store.send(:key, 'cache_version'))
            puts "Updated ERM cache version to: \#{new_version}"
          rescue => e
            puts "Exception occurred when enabling permanent ERM features: \#{e.message}\\n\#{e.backtrace}"
          end
        end

        def self.down
          puts 'Down migration for #{class_name} is not supported. This migration need not be reversed.'
        end
      end
    MIGRATION
  end

  def camelize(string)
    string.split('_').map(&:capitalize).join
  end

  def generate_cache_operations(feature_name, account_type)
    cache_keys = get_cache_keys_for_account_type(feature_name, account_type)

    "      itsm_cache_keys = %w[#{cache_keys.join(' ')}]\n" \
    "\n" \
    "      itsm_cache_keys.each do |cache_key|\n" \
    "        Erm::Store.add_feature_to!(cache_key, '#{feature_name}')\n" \
    "\n" \
    "        if Erm::Store.enabled_for?(cache_key, '#{feature_name}')\n" \
    "          puts \"Successfully added #{feature_name} to \#{cache_key}\"\n" \
    "        else\n" \
    "          puts \"Failed to add #{feature_name} to \#{cache_key}\"\n" \
    "        end\n" \
    "      end\n"
  end

  def get_cache_keys_for_account_type(feature_name, account_type)
    plans_with_feature = @plans_cache[feature_name] || []
    puts "Feature '#{feature_name}' found in plans: #{plans_with_feature.inspect}"

    cache_keys = plans_with_feature.flat_map do |plan_name|
      PLAN_HIERARCHY[plan_name.to_sym] || []
    end

    raise "No plans found for '#{feature_name}'" if cache_keys.empty?

    result = cache_keys.uniq.map(&:to_s)
    puts "Final cache keys for '#{feature_name}': #{result.inspect}"
    result
  end

  def update_schema_version
    latest_version = find_latest_migration_version
    return true unless latest_version

    schema_version = format_schema_version(latest_version)
    puts "Updating schema.rb to version: #{schema_version}"
    update_schema_with_sed(SCHEMA_FILE, schema_version)
    puts "Successfully updated schema.rb to version: #{schema_version}"
    true
  rescue StandardError => e
    puts "Error updating schema.rb: #{e.message}"
    false
  end

  def find_latest_migration_version
    migration_files = Dir.glob(File.join(MIGRATION_DIR, '*_add_*_to_erm_cache.rb'))
    return nil if migration_files.empty?

    migration_files.filter_map do |file|
      match = File.basename(file).match(/^(\d{14})/)
      match[1] if match
    end.max
  end

  def format_schema_version(timestamp)
    # Convert 20250124123456 to 2025_01_24_123456
    timestamp.match(/(\d{4})(\d{2})(\d{2})(\d{6})/) do |match|
      "#{match[1]}_#{match[2]}_#{match[3]}_#{match[4]}"
    end
  end

  def update_schema_with_sed(schema_file, schema_version)
    sed_pattern = "s/ActiveRecord::Schema\\.define(version: [0-9_]*)/ActiveRecord::Schema.define(version: #{schema_version})/"

    # Execute sed command for in-place editing
    success = system('sed', '-i', sed_pattern, schema_file)

    raise 'Failed to update schema.rb using sed command' unless success
  rescue StandardError => e
    raise "Failed to update schema file with sed: #{e.message}"
  end
end

processor = ErmPermanentFeatureProcessor.new
success = processor.process
exit(success ? 0 : 1)
