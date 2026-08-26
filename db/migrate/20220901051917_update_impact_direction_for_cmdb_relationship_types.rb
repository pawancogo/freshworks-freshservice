# frozen_string_literal: true

class UpdateImpactDirectionForCmdbRelationshipTypes < ActiveRecord::Migration[5.2]
  shard :all

  CMDB_RELATIONSHIP_TYPE_MAP = [
    { forward_relationship: "Depends On", backward_relationship: "Used By", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Uses", backward_relationship: "Used By", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Sends Data To", backward_relationship: "Receives Data From", upstream_impact: false, downstream_impact: true },
    { forward_relationship: "Runs on", backward_relationship: "Runs", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Connected to", backward_relationship: "Connected to", upstream_impact: false, downstream_impact: false },
    { forward_relationship: "Subscribes to", backward_relationship: "Subscribed by", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Impacted By", backward_relationship: "Impacts", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Submitted By", backward_relationship: "Submits", upstream_impact: false, downstream_impact: false },
    { forward_relationship: "Supported By", backward_relationship: "Supports", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Author of", backward_relationship: "Written By", upstream_impact: false, downstream_impact: false },
    { forward_relationship: "Hosted On", backward_relationship: "Hosts", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Is Enabled By", backward_relationship: "Enables", upstream_impact: false, downstream_impact: false },
    { forward_relationship: "Member of", backward_relationship: "Includes", upstream_impact: false, downstream_impact: false },
    { forward_relationship: "In Rack", backward_relationship: "Contains", upstream_impact: false, downstream_impact: true },
    { forward_relationship: "Located In", backward_relationship: "Houses", upstream_impact: false, downstream_impact: false },
    { forward_relationship: "Exchanges data with", backward_relationship: "Exchanges data with", upstream_impact: true, downstream_impact: true },
    { forward_relationship: "Manages", backward_relationship: "Managed by", upstream_impact: false, downstream_impact: false },
    { forward_relationship: "Uses", backward_relationship: "Owned By", upstream_impact: false, downstream_impact: false },
    { forward_relationship: "Virtualized by", backward_relationship: "Virtualizes", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Editor", backward_relationship: "Is Edited by", upstream_impact: false, downstream_impact: false },
    { forward_relationship: "Backed Up by", backward_relationship: "Backed Up by", upstream_impact: false, downstream_impact: false },
    { forward_relationship: "Consists of", backward_relationship: "Are part of", upstream_impact: false, downstream_impact: false },
    { forward_relationship: "Contains", backward_relationship: "Attached to", upstream_impact: false, downstream_impact: false },
    { forward_relationship: "Receives Data From", backward_relationship: "Sends Data To", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Has", backward_relationship: "Is Attached To", upstream_impact: false, downstream_impact: false },
    { forward_relationship: "Has Registered", backward_relationship: "Is Registered On", upstream_impact: false, downstream_impact: false },
    { forward_relationship: "Contains", backward_relationship: "Contained By", upstream_impact: false, downstream_impact: false },
    { forward_relationship: "Used By", backward_relationship: "Uses", upstream_impact: false, downstream_impact: true },
    { forward_relationship: "Provides storage for", backward_relationship: "Stored on", upstream_impact: false, downstream_impact: true },
    { forward_relationship: "Provides", backward_relationship: "Provided By", upstream_impact: false, downstream_impact: false },
    { forward_relationship: "Connects", backward_relationship: "Connected By", upstream_impact: false, downstream_impact: false },
    { forward_relationship: "Defines Resources for", backward_relationship: "Gets Resources from", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Provisioned From", backward_relationship: "Provisioned", upstream_impact: false, downstream_impact: false },
    { forward_relationship: "Routes Traffic", backward_relationship: "Receives Traffic", upstream_impact: false, downstream_impact: true }
  ]

  def self.additional_info(r_type)
    relationship = CMDB_RELATIONSHIP_TYPE_MAP.detect { |cmdb_rtype| cmdb_rtype[:forward_relationship] == r_type.forward_relationship && cmdb_rtype[:backward_relationship] == r_type.backward_relationship }
    { upstream_impact: relationship[:upstream_impact], downstream_impact: relationship[:downstream_impact] }
  end

  def self.up
    failed_accounts = {}
      Account.find_in_batches(batch_size: 500) do |accounts|
        accounts.each do |account|
          account.relationship_types.where(is_default: true).all.each do |r_type|
            begin
              r_type.update!(additional_info: additional_info(r_type)) unless r_type.additional_info.present?
            rescue => e
              if !failed_accounts.key?(account.id)
                failed_accounts[account.id] = []
              end
              failed_accounts[account.id] << { relationship_type: r_type.id, error: e.inspect}
            end
          end
        end
      end
    puts "failed_accounts ....................... #{failed_accounts.inspect}"
  end

  def self.down
    Account.find_in_batches(batch_size: 500) do |accounts|
      accounts.each do |account|
        account.relationship_types.where(is_default: true).all.each do |r_type|
          begin
            r_type.update!(additional_info: {})
          rescue => e
            Rails.logger.debug "Error occurred while reverting for account #{account.id} for cmdb relationship_type #{r_type.id} Error -> #{e.inspect}"
          end
        end
      end
    end
  end
end