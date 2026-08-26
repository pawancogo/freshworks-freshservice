# frozen_string_literal: true
module ErmHelper
  # rubocop:disable Metrics/AbcSize
  def setup_erm_features
    # Adding new features on the fly
    return if Account::SELECTABLE_FEATURES.key?(:new_selectable)
    Account.has_features do
      feature :test1
      feature :test2
      feature :new_selectable
    end

    Account.const_set('SELECTABLE_FEATURES', Account::SELECTABLE_FEATURES.dup)
    Account::SELECTABLE_FEATURES[:new_selectable] = false

    Account.const_set('PLANS_AND_FEATURES', Account::PLANS_AND_FEATURES.to_h.deep_dup)
    Account::PLANS_AND_FEATURES[:blossomfeb2018][:features].push(:test1, :test2)
    Account::PLANS_AND_FEATURES[:starter][:features].push(:test1, :test2)

    # Load ERM features from fixtures
    erm_config = YAML.load_file("#{Rails.root}/spec/fixtures/files/erm/erm_features.yml")
    obj = {}
    obj['features'] = erm_config['features'].each do |key, options|
      options['owners'] ||= erm_config['default_feature_owner']
      obj["#{options['type']}_features"] ||= {}
      obj["#{options['type']}_features"][key] = options
    end
    Erm.config = obj
  end
  # rubocop:enable Metrics/AbcSize
end
