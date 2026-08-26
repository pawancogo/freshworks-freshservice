# frozen_string_literal: true

module Seeds
  # BaseFixture serves as a base class for seeding data into the database.
  # Subclasses should override the `seed` method to provide specific seeding logic.
  class BaseFixture
    # Entry point for seeding data. Calls the `seed` method.
    def self.call
      new.seed
    end

    # Subclasses should override this method to implement specific seeding logic.
    # Logs a message indicating that there are no fixtures to seed if not overridden.
    def seed
      Rails.logger.info "No fixtures to seed for #{self.class.name}"
    end

    private

    # Returns the current account.
    # @return [Account] the current account
    def current_account
      ::Account.current
    end

    # Returns the current workspace.
    # @return [Workspace] the current workspace
    def current_workspace
      ::Workspace.current
    end

    # Returns the current user.
    # @return [User] the current user
    def current_user
      ::User.current
    end
  end
end
