# frozen_string_literal: true
module Freshid
  module V2
    module Extensions
      module Group
        class GroupSyncService
          TYPE_AGENT = 'AGENT'
          USER_LIMIT = 100
          def initialize(group)
            @group = group
          end

          def product_group_identifier
            {
              product_group_id: @group.id.to_s,
              product_account_id: @group.account_id.to_s,
              type: TYPE_AGENT
            }
          end

          def product_group_attributes
            {
              product_group_id: @group.id.to_s,
              product_account_id: @group.account_id.to_s,
              type: TYPE_AGENT,
              name: @group.name,
              description: @group.description,
              is_restricted: @group.restricted || false,
              group_extensions: {},
              product_workspace_ids: extract_workspace_ids
            }
          end

          def update_product_group_attributes
            added_ids, removed_ids = compute_user_id_deltas
            {
              product_group_id: @group.id.to_s,
              product_account_id: @group.account_id.to_s,
              type: TYPE_AGENT,
              product_group: product_group_attributes,
              product_user_ids_to_add: added_ids,
              product_user_ids_to_remove: removed_ids,
              # product_workspace_ids: [] TODO: causes issues if passed empty
            }
          end

          def extract_user_ids
            @group.agent_groups.where.not(id: nil).pluck(:user_id).map(&:to_s)
          end

          def extract_workspace_ids
            account_id = @group.account_id
            workspace_display_id = @group.workspace_id
            return [] if workspace_display_id.nil?

            Rails.logger.info "Extracting workspace ID for account_id: #{account_id.inspect}, display_id: #{workspace_display_id.inspect}"
            workspace = Workspace.find_by(account_id: account_id, display_id: workspace_display_id)
            Rails.logger.info "Workspace found with ID: #{workspace.id}"
            [workspace.id.to_s]
          end

          def sync_fid_product_group
            org_domain = @group.account.organisation_domain
            return if org_domain.blank?
            if @group.previously_new_record?
              create_fid_product_group(org_domain)
            else
              res = update_fid_product_group(org_domain)
              if res.nil? || res == false
                Rails.logger.info "[FID GroupSync] Update failed, attempting to create product group instead"
                create_fid_product_group(org_domain)
              end
            end
          rescue Exception => e
            Rails.logger.error "[FID GroupSync] Error while creating/updating product group - #{e.message}, org_domain: #{org_domain.inspect}"
          end

          def create_fid_product_group(org_domain)
            user_ids_to_add = extract_user_ids
            return create_fid_product_group_in_chunks(org_domain, user_ids_to_add)
          end

          def create_fid_product_group_in_chunks(org_domain, user_ids_to_add)
            total_users = user_ids_to_add.size
            processed = 0
            # Create product group with first 100 users
            initial_users = user_ids_to_add.first(USER_LIMIT)
            processed += initial_users.size
            payload = product_group_attributes.merge({ product_user_ids_to_add: initial_users })
            Rails.logger.info("[FID Product Group] Creating with chunk (#{processed}/#{total_users} users)  : Payload #{payload.inspect}")
            res = Freshid::V2::Models::Productgroup.create(payload, org_domain)
            if res.nil? || res == false
              Rails.logger.error "[FID GroupSync Create] Failed to create product group with params: #{payload.inspect}"
              return res
            end
            # Increment version after successful product group creation
            Users::Permissions::VersionManager.increment_if_successful(res)

            # Process remaining users in chunks of 100 using update calls
            remaining_users = user_ids_to_add.drop(USER_LIMIT)
            remaining_users.each_slice(USER_LIMIT) do |chunk|
              attrs = build_chunk_attributes(chunk, [])
              processed += chunk.size
              Rails.logger.info("[FID Product Group] Updating with chunk (#{processed}/#{total_users} users) : Payload #{attrs.inspect}")
              res = Freshid::V2::Models::Productgroup.new(product_group_identifier).update(attrs, org_domain)
              if res.nil? || res == false
                Rails.logger.error "[FID GroupSync Update] Failed to update product group with additional users. Identifier: #{product_group_identifier.inspect}, attributes: #{attrs.inspect}"
                return res
              end
              # Increment version after successful product group update (for each chunk)
              Users::Permissions::VersionManager.increment_if_successful(res)
            end
            true
          end
          def update_fid_product_group(org_domain)
            added_ids, removed_ids = compute_user_id_deltas
            # Check if chunking is needed for update
            limit_exceeded = added_ids.size > USER_LIMIT || removed_ids.size > USER_LIMIT
            return update_fid_product_group_in_chunks(org_domain, added_ids, removed_ids) if limit_exceeded
            # older behaviour for small batches
            res = Freshid::V2::Models::Productgroup.new(product_group_identifier).update(update_product_group_attributes, org_domain)
            Rails.logger.error "[FID GroupSync Update] Failed to update product group with identifier: #{product_group_identifier.inspect}, attributes: #{update_product_group_attributes.inspect}" if res.nil? || res == false
            # Increment version after successful product group update
            Users::Permissions::VersionManager.increment_if_successful(res)
            res
          end

          def update_fid_product_group_in_chunks(org_domain, added_ids, removed_ids)
            # Process both adds and removes in chunks of 100 in a single loop
            offset = 0
            while offset < added_ids.size || offset < removed_ids.size
              add_chunk = added_ids.slice(offset, USER_LIMIT) || []
              remove_chunk = removed_ids.slice(offset, USER_LIMIT) || []
              attrs = build_chunk_attributes(add_chunk, remove_chunk)
              Rails.logger.info("[FID Product Group] Updating chunk with #{add_chunk.size} adds and #{remove_chunk.size} removes")
              res = Freshid::V2::Models::Productgroup.new(product_group_identifier).update(attrs, org_domain)
              if res.nil? || res == false
                Rails.logger.error "[FID GroupSync Update] Failed to update product group chunk. Identifier: #{product_group_identifier.inspect}, attributes: #{attrs.inspect}"
                return res
              end
              # Increment version after successful product group update (for each chunk)
              Users::Permissions::VersionManager.increment_if_successful(res)
              offset += USER_LIMIT
            end
            true
          end

          def build_chunk_attributes(add_chunk, remove_chunk)
            {
              product_group_id: @group.id.to_s,
              product_account_id: @group.account_id.to_s,
              type: TYPE_AGENT,
              product_group: product_group_attributes,
              product_user_ids_to_add: add_chunk,
              product_user_ids_to_remove: remove_chunk
            }
          end

          def delete_fid_product_group
            org_domain = @group.account.organisation_domain
            fid_product_group = Freshid::V2::Models::Productgroup.get(product_group_identifier, org_domain)
            if fid_product_group.nil?
              Rails.logger.error("Product group not found for identifier: #{product_group_identifier} in org: #{org_domain}")
              return nil
            end
            res = Freshid::V2::Models::Productgroup.new(product_group_identifier).destroy(product_group_identifier, org_domain)
            Rails.logger.error "[FID GroupSync Delete] Failed to delete product group with identifier: #{product_group_identifier.inspect}" if res.nil? || res == false
            # Increment version after successful product group deletion
            Users::Permissions::VersionManager.increment_if_successful(res)
            res
          end

          def compute_user_id_deltas
            current_user_ids = extract_user_ids
            added_ids = current_user_ids - (@group.existing_user_ids || [])
            removed_ids = (@group.existing_user_ids || []) - current_user_ids
            [added_ids, removed_ids]
          end
        end
      end
    end
  end
end
