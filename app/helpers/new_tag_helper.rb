# frozen_string_literal: true
module NewTagHelper
  private

  def load_flags_data
    @flags_data ||= load_combined_erm_config['features']
  end

  private

  def load_combined_erm_config
    # Start with main erm.yml file
    main_config_path = Rails.root.join('config/erm.yml')
    combined_config = File.exist?(main_config_path) ? YAML.load_file(main_config_path) : { 'features' => {} }
    # Load and merge files from config/erm/ directory
    erm_dir = Rails.root.join('config/erm')
    if Dir.exist?(erm_dir)
      Dir.glob(File.join(erm_dir, '*.yml')).sort.each do |erm_file|
        additional_config = YAML.load_file(erm_file)
        # Use the first occurrence of default_feature_owner
        combined_config['default_feature_owner'] ||= additional_config['default_feature_owner']
        # Merge features from this file
        if additional_config['features']
          combined_config['features'] ||= {}
          combined_config['features'].merge!(additional_config['features'])
        end
      end
    end

    combined_config
  end

  def get_new_features(category)
    flags = load_flags_data
    account_creation_date = DateTime.parse(Account.current.created_at.to_s).to_date
    new_features = []

    flags.each do |_, flag_data|
      new_signup_date = flag_data['new_signup_date']
      next unless new_signup_date && flag_data['new_features']

      new_signup_date = Date.parse(new_signup_date)
      next unless account_creation_date <= new_signup_date

      flag_data['new_features'].each do |feature|
        new_features << feature['name'] if feature['category']&.include?(category)
      end
    end

    new_features
  end

  def add_new_tag_class(item, item_list)
    # TODO [CLEANUP_CLASSIC_UI]: Show new tag for Classic UI Service Desk Rebranding when dew switcher is ON. Remove this when Classic UI is deprecated and DEW is globally enforced.
    return 'new-tag' if item.to_s == 'rebranding' && current_account.emb_modern_ui_switcher? && classic_ui_enabled?

    return unless item_list.include?(item)
    'new-tag'
  end
end
