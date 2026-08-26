# frozen_string_literal: true

module Middleware
  module Shoryuken
    module Server
      class WithActsAsTenant
        def initialize(options = {})
          @ignore = options.fetch(:ignore, [])
        end

        def call(worker_instance, _queue, _sqs_msg, body)
          if skip_account_middleware?(worker_instance)
            yield
          else
            msg = JSON.parse body
            args = msg['args'] && msg['args'].first

            if args && args.key?('acts_as_tenant')
              ActsAsTenant.with_tenant Account.current do
                yield
              end
            else
              yield
            end
          end
        end

        def skip_account_middleware?(worker_instance)
          @ignore.include?(worker_instance.class.name)
        end
      end
    end
  end
end
