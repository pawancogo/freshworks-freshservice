# frozen_string_literal: true

module Freshid
  module V2
    module Extensions
      class FreshidExtensionError < StandardError; end
      class Base
        attr_accessor :context

        def initialize(context = {})
          @context = context.deep_symbolize_keys
        end

        def update(entity)
          raise NotImplementedError, 'You must implement the update method'
        end

        def payload(entity)
          raise NotImplementedError, 'You must implement the payload method'
        end

        def scoper
          raise NotImplementedError, 'You must implement the scoper method'
        end

        def model
          raise NotImplementedError, 'You must implement the model method'
        end

        def sync?(entity, transaction_action = nil)
          raise NotImplementedError, 'You must implement the sync? method'
        end

        def meta(entity)
          raise NotImplementedError, 'You must implement the meta method'
        end

        def sync_extensions(entity, transaction_action)
          sync_needed = sync?(entity, transaction_action)
          Rails.logger.info("#{entity.id} - freshid extensions sync_needed: #{sync_needed} - transaction: #{transaction_action}")
          return unless sync_needed

          enqueue_freshid_update(entity, transaction_action)
        end

        # Enqueues a FreshID update for the given entity.
        # If async is true, the update is enqueued as a background job.
        # Otherwise, the update is performed synchronously.
        # In the case of Subscription the async is false
        #
        # @param entity [Object] the entity to update
        # @param async [Boolean] whether to perform the update asynchronously (default: true)
        def enqueue_freshid_update(entity, transaction_action, async = true)
          payload = { meta: meta(entity), data: payload(entity) }
          job_args = { payload: payload, entity_class: entity.class.name, entity_id: entity.id }
          if async
            if transaction_action == :create
              SidekiqWorker.enqueue_in(1.second, Freshid::V2::ExtensionsUpdate, job_args)
            else
              SidekiqWorker.enqueue(Freshid::V2::ExtensionsUpdate, job_args)
            end
            return
          end
          self.context = payload[:meta]
          update(payload[:data])
        end
      end
    end
  end
end
