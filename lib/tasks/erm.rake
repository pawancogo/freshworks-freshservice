# =====================================================================================================
# This rake task helps to find any mismatch in erm.yml and erm/**/*.yml
#
# Author: Seetharaman Chandramouli <seetharaman.chandramouli@freshworks.com>
#
# Description:
# If a flag is mentioned in erm.yml or erm/**/*.yml and missed in temp_features.yml this will throw error
#
# Invocation:
#    bundle exec rake erm:validate
# ======================================================================================================

namespace "erm" do  
  VALID_PLANS = ['starter', 'growth', 'sprout', 'pro', 'enterprise', 'businessteampro', 'core'].freeze
  NEW_SIGNUPS_PLANS = ['enterprise', 'core', 'businessteampro'].freeze
  VALID_ROLLOUT_KEYS = ['softlaunch', 'ga'].freeze

  ###################################################################################################
  desc "Finds any mismatch between temp_features.yml and [ erm.yml and erm/**/*.yml ]"
  ###################################################################################################
  task :validate do
    puts "*** loading the erm.yml file ***"
    erm_config = YAML.load_file(File.join('config', 'erm.yml'))
    
    # Load and combine YAML files from config/erm directory
    erm_dir = File.join('config', 'erm')
    erm_theme_configs = {}
    if Dir.exist?(erm_dir)
      Dir.glob(File.join(erm_dir, '*.yml')).sort.each do |erm_file|
        puts "*** loading #{File.basename(erm_file)} ***"
        additional_config = YAML.load_file(erm_file)
        # Store theme configs separately as well for schema validation (theme files have stricter rules)
        erm_theme_configs[erm_file] = additional_config
        erm_config['default_feature_owner'] ||= additional_config['default_feature_owner']
        if additional_config['features']
          erm_config['features'] ||= {}
          additional_config['features'].each do |feature_name, feature_config|
            erm_config['features'][feature_name] ||= feature_config
          end
        end
      end
    end
    
    temp_features_from_erm = load_features_from_erm(erm_config, :temporary)
    permanent_features_from_erm = load_features_from_erm(erm_config, :permanent)

    puts "*** loading the features/flag list ***"
    temp_features = load_temp_features
    permanent_features = load_permanent_features

    puts "*** Validating temporary and permanent features ***"
    validate_temp_features(temp_features_from_erm, temp_features)
    validate_permanent_features(permanent_features_from_erm, permanent_features)

    puts "*** Validating sandbox temporary features ***"
    validate_sandbox_temp_features(temp_features)

    puts "*** Validate JSON schema ***"
    require 'json-schema'
    feature_flags = (temp_features + permanent_features).uniq
    validate_json_schema(feature_flags, erm_config, erm_theme_configs)
    
    puts "*** Validate enablement details ***"
    validate_enablement_details(erm_config)

    puts "Success"
  end

  private

  # Loads and renders the JSON schema template for validating ERM config files
  # @param features [Array] List of feature flag names to include in schema validation
  # @param file_type [Symbol] Type of file (:old_erm for main erm.yml, :theme_files for theme-specific files)
  # @return [Hash] Parsed JSON schema
  def load_schema(features = [], file_type = :old_erm)
    schema_template = File.read(File.join('.github', '.erm-schema.json.erb'))
  
    view_paths = ActionController::Base.view_paths
    lookup_context = ActionView::LookupContext.new(view_paths)
    
    # Initialize the ActionView::Base instance with the LookupContext
    view = ActionView::Base.with_empty_template_cache.new(lookup_context, {}, nil)
    
    schema_str = view.render(inline: schema_template, layout: false, locals: { 
      feature_flags: features, 
      file_type: file_type 
    })
    
    JSON.parse(schema_str)
  end

  def load_temp_features
    feature_flags = YAML.load_file(File.join('config', 'temp_features.yml'))['flags']
    feature_flags.uniq.map(&:to_s)
  end

  def load_permanent_features
    feature_flags = []
    account_constant = File.read(File.join('lib', 'account_features.rb')).gsub(/\R+\s+/, ' ')

    plan_based_features = eval account_constant.scan(/PLANS_AND_FEATURES.*deep_freeze/)[0].gsub('.deep_freeze', '')
    permanent_features = eval account_constant.scan(/SELECTABLE_FEATURES.*?\.freeze/m)[0]

    feature_flags.concat(permanent_features.keys)
    plan_based_features.keys.each { |plan| feature_flags.concat(plan_based_features[plan][:features]) }
    feature_flags.uniq.map(&:to_s)
  end

  def load_features_from_erm(erm_config, type)
    erm_temp_features = []
    erm_config['features'].each do |temp_flag, config|
      if config['owner'].nil? || config['owner'].eql?('freshservice')
        erm_temp_features << temp_flag if config['type'].eql?(type) || config['type'].eql?(type.to_s)
      end
    end
    erm_temp_features
  end

  def load_sandbox_temp_features
    sandbox_constant = File.read(File.join('lib', 'sandbox', 'constants.rb')).gsub(/\R+\s+/, ' ')
    sandbox_constant.scan(/(?<=FLAG_CONFIGS = \[).*?(?=\])/)[0].gsub(' ', '').gsub(':', '').split(',')
  end

  def validate_sandbox_temp_features(temp_features)
    sandbox_temp_features = load_sandbox_temp_features
    unknown_features = sandbox_temp_features - temp_features
    return if unknown_features.blank?
    File.open("erm_issues.txt", 'w') do |file|
      file.write("Flags are not present in temp_features.yml - #{unknown_features.join(', ')}, But present in sandbox/constants.rb")
    end
    abort("*** Aborting ***")
  end

  def validate_temp_features(temp_features_from_erm, temp_features)
    return unless temp_features_from_erm
    unknown_features = temp_features_from_erm - temp_features
    return if unknown_features.blank?
    File.open("erm_issues.txt", 'w') do |file|
      file.write("Flags are not present in temp_features.yml - #{unknown_features.join(', ')}, But present in erm.yml (or) erm/**/*.yml")
    end
    abort("*** Aborting ***")
  end

  def validate_permanent_features(permanent_features_from_erm, permanent_features)
    return unless permanent_features_from_erm
    unknown_features = permanent_features_from_erm - permanent_features
    return if unknown_features.blank?
    File.open("erm_issues.txt", 'w') do |file|
      file.write("Invalid features - #{unknown_features.join(', ')}")
    end
    abort("*** Aborting ***")
  end

  # Validates ERM config files against their respective JSON schemas
  # Main erm.yml uses a lenient schema (allows 'NA' values for old flags)
  # Theme files use a strict schema (requires proper arrays for all fields)
  # @param feature_flags [Array<String>] All feature flags (used for reference)
  # @param erm_config [Hash] Merged ERM Hash of all features under config/erm directory & erm.yml 
  # @param erm_theme_configs [Hash] Theme-specific configurations keyed by file path
  def validate_json_schema(feature_flags, erm_config, erm_theme_configs = {})
    # Validate main erm.yml with old_erm schema (allows NA)
    puts "*** Validating main erm.yml with old_erm schema ***"
    main_erm_file_config = YAML.load_file(File.join('config', 'erm.yml'))
    main_erm_feature_flags = main_erm_file_config['features']&.keys || []
    main_erm_schema = load_schema(feature_flags, :old_erm)
    validate_config_against_schema(main_erm_schema, main_erm_file_config, "erm.yml")
    
    # Validate theme files with theme-specific schema (arrays only, no 'NA')
    return if erm_theme_configs.empty?
    puts "*** Validating theme files with array-only schema ***"
    theme_feature_flags = erm_theme_configs.values.filter_map { |config| config['features']&.keys }.flatten.uniq 
    theme_feature_flags = theme_feature_flags + feature_flags
    return if theme_feature_flags.empty?
    theme_schema = load_schema(feature_flags, :theme_files)
    erm_theme_configs.each do |file_path, config|
      next unless config['features']
      validate_config_against_schema(theme_schema, config, File.basename(file_path))
    end
  end

  # Validates a configuration against a JSON schema
  # Performs both regular and strict validation to catch undefined properties
  # @param schema [Hash] The JSON schema to validate against
  # @param config [Hash] The Hash of feature enablement details to validate
  # @param file_name [String] Name of the file being validated (for error messages)
  def validate_config_against_schema(schema, config, file_name)
    errors = JSON::Validator.fully_validate(schema, config)
    undefined_feature = JSON::Validator.fully_validate(schema, config, strict: true)[-1]
    errors << undefined_feature if undefined_feature != nil && undefined_feature.include?("contained undefined properties")
    return unless errors.size > 0
    File.open("erm_issues.txt", 'w') do |file|
      file.write("Errors in #{file_name}: #{errors.inspect}")
    end
    abort("*** Aborting ***")
  end

  # Validates format of feature enablement details for all features
  # @param erm_config [Hash] The merged ERM Hash of all features under config/erm directory & erm.yml 
  def validate_enablement_details(erm_config)
    errors = []
    erm_config['features'].each do |feature_name, feature_config|
      feature_errors = validate_single_feature_enablement(feature_name, feature_config)
      errors.concat(feature_errors)
    end
    return if errors.empty?
    File.open("erm_issues.txt", 'w') do |file|
      file.write("Enablement Details Validation Errors:\n#{errors.join("\n")}")
    end
    abort("*** Aborting ***")
  end

  # Validates enablement details for a single feature
  # @param feature_name [String] Name of the feature being validated
  # @param feature_config [Hash] Hash of feature enablement details
  # @return [Array<String>] List of validation errors (empty if valid)
  def validate_single_feature_enablement(feature_name, feature_config)
    available_for = feature_config['available_for'] || []
    # Skip validation if any field is "NA" (allowed only in main erm.yml)
    return [] if available_for == ['NA']

    softlaunch = feature_config['softlaunch'] || []
    ga = feature_config['ga'] || []
    account_type = feature_config['account_type']
    
    # Combine all plans from all rollout keys for validation
    combined_plans = []
    VALID_ROLLOUT_KEYS.each do |key|
      next if feature_config[key].blank?
      combined_plans.concat(feature_config[key])
    end
    
    errors = []
    errors.concat(validate_required_keys_presence(feature_name, feature_config, available_for))
    errors.concat(validate_no_duplicates_between_subset_keys(feature_name, combined_plans))
    errors.concat(validate_available_for_rules(feature_name, available_for))
    errors.concat(validate_plan_subset_rules(feature_name, feature_config, available_for))
    errors.concat(validate_all_plans_covered(feature_name, combined_plans, available_for))
    
    # MSP account type has special requirements (must include 'core' plan)
    if account_type == 'msp'
      errors.concat(validate_msp_account_type_rules(feature_name, feature_config))
    end
    errors
  end

  # Validates that a feature has at least one rollout stage defined (Eg: softlaunch, ga)
  # @param feature_name [String] Name of the feature
  # @param feature_config [Hash] Feature configuration
  # @param available_for [Array] List of plans the feature is available for
  # @return [Array<String>] Validation errors (empty if valid)
  def validate_required_keys_presence(feature_name, feature_config, available_for)
    # Check if at least one rollout key has a non-empty value
    has_valid_config = VALID_ROLLOUT_KEYS.any? { |key| 
      value = feature_config[key]  
      value && (value.respond_to?(:empty?) ? !value.empty? : true)  
    } 
    return [] if has_valid_config
    ["Feature '#{feature_name}' must have atleast one of [#{VALID_ROLLOUT_KEYS.join(', ')}] keys present."]
  end

  # Validates that no duplicate plans are present amongst rollout keys (Eg: softlaunch and ga). A plan should only be in one stage at a time.
  # @param feature_name [String] Name of the feature
  # @param feature_plans [Array] Combined list of plans from all rollout keys
  # @return [Array<String>] Validation errors (empty if valid)
  def validate_no_duplicates_between_subset_keys(feature_name, feature_plans)
    duplicates = feature_plans.tally.select { |_, count| count > 1 }.keys 
    return [] if duplicates.empty?
    ["Feature '#{feature_name}' has duplicate values between its plans in [#{VALID_ROLLOUT_KEYS.join(', ')}]: #{duplicates.inspect}. Each plan/signup should only appear in either of [#{VALID_ROLLOUT_KEYS.join(', ')}]"]
  end 

  # Validates that all plans in available_for are valid plans present in VALID_PLANS
  # @param feature_name [String] Name of the feature
  # @param available_for [Array] List of plans the feature is available for
  # @return [Array<String>] Validation errors (empty if valid)
  def validate_available_for_rules(feature_name, available_for)
    invalid_plans = available_for - VALID_PLANS
    return [] if invalid_plans.empty?
    ["Feature '#{feature_name}' has invalid plans in available_for : #{invalid_plans.inspect}. Valid plans: #{VALID_PLANS.inspect}"]
  end

  # Validates that plans in rollout keys (Eg: softlaunch, ga) are subset of available_for
  # Also allows 'new_signups' as a special value to represent NEW_SIGNUPS_PLANS
  # @param feature_name [String] Name of the feature
  # @param feature_config [Hash] Feature configuration
  # @param available_for [Array] List of plans the feature is available for
  # @return [Array<String>] Validation errors (empty if valid)
  def validate_plan_subset_rules(feature_name, feature_config, available_for)
    errors = []
    VALID_ROLLOUT_KEYS.each do |key|
      next if feature_config[key].blank?
      # Plans in rollout stages must be either in available_for or be 'new_signups'
      allowed_values = available_for + ['new_signups']
      invalid_plans = feature_config[key] - allowed_values
      next if invalid_plans.empty?
      errors.concat(["Feature '#{feature_name}' has plans in #{key} : #{invalid_plans.inspect} that are not in available_for : #{available_for.inspect}. For new_signups, include the applicable plans of the account type [ Eg: 'core' for msp and 'enterprise' for itsm ]"])
    end
    errors
  end

  # Validates that all plans in available_for are covered by at least one rollout stage
  # A plan is covered if it's in softlaunch/ga OR covered by 'new_signups' keyword
  # @param feature_name [String] Name of the feature
  # @param feature_plans [Array] Combined list of plans from all rollout stages
  # @param available_for [Array] List of plans the feature is available for
  # @return [Array<String>] Validation errors (empty if valid)
  def validate_all_plans_covered(feature_name, feature_plans, available_for)
    feature_plans.uniq!
    plans_covered_by_new_signups = feature_plans.include?('new_signups') ? NEW_SIGNUPS_PLANS : []
    feature_plans.delete('new_signups')
    uncovered_plans = available_for.reject do |plan|
      feature_plans.include?(plan) || plans_covered_by_new_signups.include?(plan)
    end
    return [] if uncovered_plans.empty?
    ["Feature '#{feature_name}' has plans in available_for: #{uncovered_plans.inspect} that are not covered by #{VALID_ROLLOUT_KEYS.join(' or ')}. Each plan must appear in either: #{VALID_ROLLOUT_KEYS.join(' or ')}. If [new_signups] given, it covers #{NEW_SIGNUPS_PLANS.inspect}"]
  end

  # Validates that MSP features must include the 'core' plan
  # @param feature_name [String] Name of the feature
  # @param feature_config [Hash] Feature configuration
  # @return [Array<String>] Validation errors (empty if valid)
  def validate_msp_account_type_rules(feature_name, feature_config)
    core_present = VALID_ROLLOUT_KEYS.any? do |key|
      feature_config[key].include?('core')
    end
    return [] if core_present
    ["Feature '#{feature_name}' with account_type 'msp' must have 'core' plan in either of : #{VALID_ROLLOUT_KEYS.join(', ')}"]
  end
end
