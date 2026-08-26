# frozen_string_literal: true

# Entry point for fixture seeding, delegating execution and filtering
# to appropriate handlers based on account mode.
module Seeds
  # Base class for fixture handlers, providing functionality for seeding fixtures.
  class FixtureHandler
    @fixture_class_map = {}

    class << self
      # Seeds all fixtures for the specified entity.
      # Called as Seeds::FixtureHandler.seed_all(:account)
      #
      # @param entity [Symbol] the entity for which to seed all fixtures
      # @example Seeds::FixtureHandler.seed_all(:account)
      # @example Seeds::FixtureHandler.seed_all(:workspace)
      def seed_all(entity)
        Current.account_creation_seeding = true
        seed(entity, all_fixtures(entity))
      end

      # Seeds specific fixtures for the specified entity.
      #
      # @param entity [Symbol] the entity for which to seed fixtures
      # @param fixtures [Array<String>] the names of the fixtures to seed
      # @example Seeds::FixtureHandler.seed(:account, ESSENTIALS_ACCOUNT_FIXTURES)
      # @example Seeds::FixtureHandler.seed(:workspace, WORKSPACE_FIXTURES)
      # WORKSPACE_FIXTURES = [configs, groups]
      # ESSENTIALS_ACCOUNT_FIXTURES = [roles, ticket_fields]
      def seed(entity, fixtures)
        Current.account_creation_seeding = true
        fixtures.each do |fixture|
          fixture_class = constantize_fixture_class(entity, fixture)
          fixture_class&.call
        end
      end

      private

      # Fetches the list of fixtures to seed from the configuration file.
      #
      # @param entity [Symbol] the entity for which to fetch fixtures
      # @return [Array<String>] the list of fixture names
      def all_fixtures(entity)
        fixtures_config = load_yaml_file("config/seeds/#{current_account.mode.downcase}_fixtures.yml")
        fixtures_config['fixtures'][entity.to_s] || []
      end

      # Loads and parses a YAML file.
      #
      # @param file [String] the path to the YAML file
      # @return [Hash] the parsed contents of the file
      def load_yaml_file(file)
        YAML.safe_load(File.read(file), permitted_classes: [Symbol], aliases: true) || {}
      end

      # Determines the appropriate fixture class for the given fixture name.
      #
      # @param entity [Symbol] the entity for which to determine the fixture class
      # @param fixture [String] the name of the fixture
      # @return [Class, nil] the fixture class, or nil if not found
      def constantize_fixture_class(entity, fixture)
        @fixture_class_map[current_account.mode] ||= {}
        @fixture_class_map[current_account.mode][entity] ||= {}
        @fixture_class_map[current_account.mode][entity][fixture] ||= begin
          fixture_class = "Seeds::#{entity.to_s.camelize}::#{current_account.mode.to_s.camelize}::#{fixture.to_s.camelize}".safe_constantize
          common_fixture_class = "Seeds::#{entity.to_s.camelize}::#{fixture.to_s.camelize}".safe_constantize
          fixture_class || common_fixture_class
        end
      end

      # Retrieves the current account instance.
      def current_account
        ::Account.current
      end
    end
  end
end
