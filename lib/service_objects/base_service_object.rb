# frozen_string_literal: true

module ServiceObjects
  class BaseServiceObject
    def initialize
    end

    def before_validate_actions
    end

    def validate_record
    end

    def before_commit_actions
    end

    def before_save_actions
    end

    def call
    end

    def after_save_actions
    end

    def after_commit_actions
    end

    def rollback_transaction
    end

    private

    def load_record
    end
  end
end
