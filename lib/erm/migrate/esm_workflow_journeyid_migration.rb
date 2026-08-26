# frozen_string_literal: true

require 'set'

module Erm
  module Migrate
    class EsmWorkflowJourneyidMigration
      CONDITION_NODE_RANGE = 20_000..29_999
      BATCH_SIZE = 50

      def self.execute!(args = {})
        new.execute!(args)
      end

      def execute!(_args = {})
        Rails.logger.info("Starting workflow associated_journey journey_id migration for account #{Account.current.id}")

        begin
          unless Account.current.features_included?(:journeys)
            Rails.logger.info("Account #{Account.current.id} does not have journeys feature enabled, skipping migration")
            return true
          end

          account_id = Account.current.id
          nodes = fetch_nodes(account_id)

          if nodes.count.zero?
            Rails.logger.info("No condition nodes with associated_journey found for account #{account_id}, skipping")
            return true
          end

          Rails.logger.info("Found #{nodes.count} condition nodes with associated_journey for account #{account_id}")

          total_migrated = 0

          nodes.find_in_batches(batch_size: BATCH_SIZE) do |batch|
            Rails.logger.info("Processing batch of #{batch.size} nodes")

            collected_ids = extract_associated_journey_ids(batch)
            Rails.logger.info("Collected config IDs: #{collected_ids.to_a}")

            if collected_ids.empty?
              Rails.logger.info('No config IDs found in batch, skipping')
              next
            end

            id_mapping = fetch_journey_mapping(collected_ids)
            Rails.logger.info("Journey ID mapping: #{id_mapping}")

            if id_mapping.empty?
              Rails.logger.info('No mappable journeys found for batch, skipping')
              next
            end

            migrated_count = update_nodes(batch, id_mapping)
            total_migrated += migrated_count

            Rails.logger.info("Batch migration complete. Updated #{migrated_count} nodes")
          end

          Rails.logger.info("Migration complete. Updated #{total_migrated} nodes in total for account #{account_id}")
          true
        rescue => e
          Rails.logger.error("Workflow associated_journey journey_id migration failed for account #{Account.current.id}: #{e.message}")
          Rails.logger.error(e.backtrace.join("\n"))
          false
        end
      end

      private

      def fetch_nodes(account_id)
        Workflow::WorkflowNode
          .where(account_id: account_id, wf_node: CONDITION_NODE_RANGE)
          .where('data LIKE ?', '%associated_journey%')
      end

      def extract_associated_journey_ids(nodes)
        collected_ids = Set.new

        nodes.each do |node|
          data = node.data
          next unless data.is_a?(Hash)

          each_associated_journey_condition(data) do |condition|
            each_stored_id_for_journey_condition(condition[:value]) { |id| collected_ids.add(id) }
          end
        end

        collected_ids
      end

      def fetch_journey_mapping(collected_ids)
        return {} if collected_ids.empty?

        journeys = JourneyService::Utils.send(:fetch_data, :journeys, { 'ids' => collected_ids.to_a.join(',') }, nil, nil)

        journeys.each_with_object({}) do |journey, mapping|
          mapping[journey[:id].to_s] = journey[:journey_id].to_s
        end
      end

      def update_nodes(nodes, id_mapping)
        migrated_count = 0

        nodes.each do |node|
          data = node.data
          next unless data.is_a?(Hash)

          changed = false

          each_associated_journey_condition(data) do |condition|
            old_value = condition[:value]
            new_value, did_change = remap_stored_value(old_value, id_mapping)
            next unless did_change

            Rails.logger.info("Node #{node.id}: #{old_value.inspect} -> #{new_value.inspect}")

            condition[:value] = new_value
            changed = true
          end

          next unless changed

          begin
            node.save!
            migrated_count += 1

            Rails.logger.info("Node #{node.id} updated successfully for account_id=#{Account.current.id}")
          rescue StandardError => e
            Rails.logger.error(
              "[EsmWorkflowJourneyidMigration] Node not migrated: account_id=#{Account.current.id} " \
              "workflow_node_id=#{node.id} error=#{e.class}: #{e.message}"
            )
            Rails.logger.error(e.backtrace&.first(15)&.join("\n"))
          end
        end

        migrated_count
      end

      def each_associated_journey_condition(data)
        %i[any all].each do |match_type|
          conditions = data[match_type] || data[match_type.to_s]
          next unless conditions.is_a?(Array)

          conditions.each do |condition|
            next unless associated_journey_condition?(condition)

            yield condition
          end
        end
      end

      def associated_journey_condition?(condition)
        condition.is_a?(Hash) &&
          condition[:name].to_s == 'associated_journey'
      end

      # Multi-select stores `value` as Array; single-select as scalar. Do not use Array#to_s for API ids.
      def each_stored_id_for_journey_condition(value)
        case value
        when Array
          value.flatten.compact.each do |v|
            s = v.to_s
            yield s if s.present?
          end
        else
          s = value.to_s
          yield s if s.present?
        end
      end

      def remap_stored_value(old_value, mapping)
        case old_value
        when Array
          mapped = old_value.flatten.compact.map { |v| mapping[v.to_s] || v }
          return [old_value, false] if mapped == old_value

          [mapped, true]
        else
          new_value = mapping[old_value.to_s] || old_value
          return [old_value, false] if new_value == old_value

          [new_value, true]
        end
      end
    end
  end
end
