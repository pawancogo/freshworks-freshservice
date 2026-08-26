# frozen_string_literal: true
module Billing
  module Handler
    module Addons
      class Sandbox
        class << self
          def call(addon: , subscription:, options: {} )
            begin

              Rails.logger.info("[SANDBOX_TASK_BILLING_CALLBACK_#{Account.current.id}]:: options :: #{options.inspect}")
              Rails.logger.info("[SANDBOX_TASK_BILLING_CALLBACK_#{Account.current.id}]:: Addon :: #{addon.inspect}")

              return unless Account.current.features_included?(:instance_management_enable)

              case options[:operation].to_sym
              when :addition, :updated
                send(options[:operation].to_sym, addon[:quantity].to_i)
              when :removal
                send(options[:operation].to_sym)
              when :subscription_changes_scheduled
                send(options[:operation].to_sym, subscription.next_renewal_at, options[:changed_quantity].to_i)
              when :subscription_scheduled_changes_removed
                send(options[:operation].to_sym, options[:subscription_changed])
              else
                raise ArgumentError, "Unknown operation: #{options[:operation]}"
              end
            rescue Exception => e
              Rails.logger.tagged("SANDBOX-ADDON-HANDLER-#{current_account.id}") { Rails.logger.error("Error calling Sandbox plan_update for #{current_account.id} Error: #{e}\nMessage: #{e.message}\nBacktrace:\n#{e.backtrace.join("\n")}") }
            end
          end

          def callback_events
            [:SUBSCRIPTION_CHANGED, :SUBSCRIPTION_CHANGES_SCHEDULED, :SUBSCRIPTION_SCHEDULED_CHANGES_REMOVED]
          end

          def addon_name
            :sandbox
          end

          private

          def current_account
            Account.current
          end

          def pricing
            InstanceManagement::Pricing.new
          end

          def addition(quantity)
            pricing.upgrade(quantity)
          end

          def removal
            pricing.removal
          end

          def updated(quantity)
            diff = quantity + InstanceManagement::ClonedInstance::CLONED_LIMIT - current_redis_count
            if diff > 0
              pricing.upgrade(diff)
            elsif diff < 0
              pricing.downgrade(diff.abs)
            end
          end

          def subscription_changes_scheduled(scheduled_time, quantity)
            diff = quantity + InstanceManagement::ClonedInstance::CLONED_LIMIT - Account.current.cloned_instances.detect(&:production?).additional_data['allowed_instance_limit'].to_i
            pricing.schedule_downgrade(scheduled_time, diff.abs) if diff < 0
          end

          def subscription_scheduled_changes_removed(subscription_changed)
            account = Account.current.cloned_instances.detect { |acc| acc.production? }
            additional_data = account.additional_data || {}
            allowed_instance_limit = additional_data['allowed_instance_limit'].to_i
            diff = allowed_instance_limit - current_redis_count
            additional_data['allowed_instance_limit'] = current_redis_count
            account.update(additional_data: additional_data)
            Account.current.cloned_instances.scheduled_for_deletion.map(&:dequeue_soft_delete) if diff < 0 && !subscription_changed
          end

          def current_redis_count
            key = Redis::RedisKeys::IM_CLONE_LIMIT % { account_id: Account.current.id }
            $redis_others.get(key).to_i
          end
        end
      end
    end
  end
end
