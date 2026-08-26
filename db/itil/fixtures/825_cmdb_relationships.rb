# frozen_string_literal: true
account = Account.current

def self.relationship_types_data
  return [] if Account.current.cloned_account?

  relationship_types = [
    { forward_relationship: "Depends On", backward_relationship: "Used By", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Uses", backward_relationship: "Used By", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Sends Data To", backward_relationship: "Receives Data From", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Runs on", backward_relationship: "Runs", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Connected to", backward_relationship: "Connected to", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Subscribes to", backward_relationship: "Subscribed by", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Impacted By", backward_relationship: "Impacts", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Submitted By", backward_relationship: "Submits", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Supported By", backward_relationship: "Supports", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Author of", backward_relationship: "Written By", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Hosted On", backward_relationship: "Hosts", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Is Enabled By", backward_relationship: "Enables", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Member of", backward_relationship: "Includes", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "In Rack", backward_relationship: "Contains", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Located In", backward_relationship: "Houses", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Exchanges data with", backward_relationship: "Exchanges data with", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Manages", backward_relationship: "Managed by", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Uses", backward_relationship: "Owned By", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Virtualized by", backward_relationship: "Virtualizes", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Editor", backward_relationship: "Is Edited by", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Backed Up by", backward_relationship: "Backed Up by", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Consists of", backward_relationship: "Are part of", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Contains", backward_relationship: "Attached to", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Receives Data From", backward_relationship: "Sends Data To", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Has", backward_relationship: "Is Attached To", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Has Registered", backward_relationship: "Is Registered On", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Contains", backward_relationship: "Contained By", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Used By", backward_relationship: "Uses", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Provides storage for", backward_relationship: "Stored on", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Provides", backward_relationship: "Provided By", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Connects", backward_relationship: "Connected By", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Defines Resources for", backward_relationship: "Gets Resources from", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Provisioned From", backward_relationship: "Provisioned", upstream_impact: true, downstream_impact: false },
    { forward_relationship: "Routes Traffic", backward_relationship: "Receives Traffic", upstream_impact: true, downstream_impact: false }
  ]
  relationship_types.concat(Asset::CloudDiscoveryDataConstants.cmdb_cd_v4_relation_types)
  relationship_types.concat(Asset::CloudDiscoveryDataConstants.cmdb_cd_v3_relation_types)
  relationship_types
end

Cmdb::RelationshipType.seed_many(:account_id, :forward_relationship, :backward_relationship,
                                 relationship_types_data.map do |f|
                                   {
                                     account_id: account.id,
                                     description: nil,
                                     forward_relationship: f[:forward_relationship],
                                     backward_relationship: f[:backward_relationship],
                                     is_default: true,
                                     additional_info: { upstream_impact: f[:upstream_impact], downstream_impact: f[:downstream_impact] }
                                   }
                                 end
)
