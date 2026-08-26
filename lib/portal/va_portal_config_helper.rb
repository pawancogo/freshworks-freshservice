# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder

class Portal::VaPortalConfigHelper
  attr_reader :testing_mode, :enabled, :testing_group

  def initialize(config = {}, va_testing_config = {})
    config = config.with_indifferent_access if config.respond_to?(:with_indifferent_access)
    bool = ActiveModel::Type::Boolean.new

    @testing_mode = bool.cast(config[:testing_mode].nil? ? va_testing_config[:testing_mode] : config[:testing_mode])
    @enabled = bool.cast(config[:enabled]) || false
    @testing_group = normalize_testing_group(config[:testing_group])
  end

  def as_json(*)
    {}.tap do |data|
      data[:testing_mode] = testing_mode
      data[:enabled] = enabled
      data[:testing_group] = testing_group if testing_group.present?
    end.with_indifferent_access
  end

  private

  def normalize_testing_group(testing_group)
    return {} unless testing_group.is_a?(Hash)
    group_config = testing_group.with_indifferent_access
    if group_config.key?(:users)
      users = group_config[:users]
      group_config[:users] = Array(
        users.is_a?(String) ? users.split(',') : users
      ).compact.map(&:to_s).map(&:strip).reject(&:blank?).uniq.map(&:to_i)
    end
    group_config
  end
end
