# frozen_string_literal: true

# Custom class to override Bullet stack trace method to return first line that caused the N+1 error instead of complete trace.
if EnvHelper.ci?
  module Bullet
    module Notification
      class CustomNPlusOneQuery < NPlusOneQuery
        def call_stack_messages
          (['call stack'] + [@callers.first]).join("\n  ")
        end
      end

      class CustomUnusedEagerLoading < UnusedEagerLoading
        def call_stack_messages
          (['call stack'] + [@callers.first]).join("\n  ")
        end
      end
    end
  end
end
