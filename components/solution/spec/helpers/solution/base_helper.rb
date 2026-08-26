# frozen_string_literal: true

module Solution
  module BaseHelper
    def enable_approvals_feature
      @account.reset_feature_from_cache_variable
      @account.features.solution_approvals.create
    end

    def disable_approvals_feature
      @account.features.solution_approvals.destroy
      @account.reset_feature_from_cache_variable
    end

    def enable_kbase_multilingual_feature
      add_supported_language
      @account.reset_feature_from_cache_variable
      @account.features.kbase_multilingual.create
    end

    def disable_kbase_multilingual_feature
      remove_supported_language
      @account.features.kbase_multilingual.destroy
      @account.reset_feature_from_cache_variable
    end

    def add_supported_language
      supported_languages = %w(fr es)
      @account.account_additional_settings[:supported_languages] = supported_languages
      @account.account_additional_settings.save
    end

    def remove_supported_language
      @account.account_additional_settings[:supported_languages] = nil
      @account.account_additional_settings.save
    end

    def solution_category_pattern(category)
      result = {
        id: category.id,
        name: category.name,
        description: category.description,
        position: category.get_position,
        default_category: category.is_default,
        created_at: category.created_at,
        updated_at: category.updated_at,
        translations: category.translations,
        workspace_id: category.workspace_id,
        deleted: category.deleted
      }
      result[:visible_in_portals] = category.portal_solution_categories.pluck(:portal_id) if Account.current.msp_enabled?
      result[:untranslated_name] = category.name
      { category: result }
    end

    # rubocop:disable Metrics/AbcSize
    def solution_folder_pattern(folder, private_api = true, action = '')
      folder_hash = {
        folder: {
          id: folder.id,
          name: folder.name,
          description: folder.description,
          visibility: folder.visibility,
          category_id: folder.category_id,
          default_folder: folder.is_default,
          position: folder.position,
          created_at: folder.created_at,
          updated_at: folder.updated_at,
          parent_id: folder.parent_id
        }
      }
      if Account.current.features_included?(:solution_approvals) && private_api
        folder_hash[:folder][:approval_settings] = folder.approvals_for_private_api
      elsif Account.current.features_included?(:solution_approvals)
        folder_hash[:folder][:approval_settings] = folder.approval_settings
      end
      if private_api && action.eql?(:index)
        folder_hash[:folder][:translations] = folder.translations
        folder_hash[:folder][:category_name] = folder.category.name
        folder_hash = folder_public_api_values folder_hash, folder
      elsif private_api
        folder_hash[:folder][:translations] = folder.translations
        folder_hash = folder_private_api_values folder_hash, folder
      else
        folder_hash = folder_public_api_values folder_hash, folder
      end
      folder_hash
    end
    # rubocop:enable Metrics/AbcSize

    def solution_folder_pattern_index(folder, private_api = true)
      solution_folder_pattern(folder, private_api, :index).delete(:folder)
    end

    # rubocop:disable Metrics/AbcSize
    # rubocop:disable Metrics/MethodLength
    def solution_article_pattern(article, wrap_params = true)
      article_data = {
        description: article.description,
        id: article.id,
        title: article.title,
        position: article.position,
        folder_id: article.folder_id,
        status: article.status,
        category_id: article.folder.category_id,
        thumbs_up: article.thumbs_up,
        thumbs_down: article.thumbs_down,
        inserted_into_tickets: article.inserted_into_tickets,
        url: article.url,
        tags: article.tags.map { |x| x.name.downcase },
        article_type: article.art_type,
        user_id: article.user_id,
        modified_by: article.modified_by,
        modified_at: article.modified_at,
        views: article.hits,
        description_text: article.desc_un_html,
        keywords: article.keywords,
        created_at: article.created_at,
        updated_at: article.updated_at,
        review_date: article.review_date,
        expired: article.expired?,
        attachments: Helpdesk::AttachmentBlueprint.render_as_hash(article.attachments, view: :private_api),
        cloud_files: Helpdesk::CloudFileBlueprint.render_as_hash(article.cloud_files, view: :public_api),
        group_folder_group_ids: article.group_folder_group_ids,
        folder_department_ids: article.folder_department_ids,
        group_folder_requester_group_ids: article.group_folder_requester_group_ids,
        group_folder_department_ids: article.group_folder_department_ids,
        group_folder_workspace_ids: article.group_folder_workspace_ids,
        folder_visibility: article.folder_visibility,
        applicable_to_workspace_ids: article.applicable_to_workspace_ids,
        deleted: article.deleted
      }
      if Account.current.features_included?(:solution_approvals)
        article_data[:approvals] = Itil::ApprovalBlueprint.render_as_hash(article.approvals, view: :public_api)
        article_data[:approval_status] = article.approval_status
      end
      wrap_params ? { article: article_data } : article_data
    end
    # rubocop:enable Metrics/MethodLength
    # rubocop:enable Metrics/AbcSize

    def solution_article_pattern_index(article)
      solution_article_pattern(article, false).except(:tags, :approvals, :attachments, :cloud_files)
    end

    def solution_article_pattern_show(article)
      article_data = solution_article_pattern(article)
      article_data[:article][:folder_name] = article.folder.name
      article_data[:article][:author] = {
        id: article.user_id,
        name: article.user.name
      }
      article_data[:article].merge!(solution_article_multilingual_payload(article))
      article_data[:article][:category_name] = article.folder.category.name
      article_data[:article][:group_id] = article.folder.manage_by_group_ids
      article_data
    end

    def solution_child_article_pattern_show(article)
      article_data = solution_article_pattern_show(article)
      article_data[:article][:translations] = [{
          article.language => Solution::ArticleBlueprint.render_as_json(article, view: :translations)
        }]
      article_data
    end

    def solution_article_pattern_private_index(article)
      article_data = solution_article_pattern(article, false).except(:tags, :attachments, :approvals, :cloud_files, :description, :description_text)
      article_data[:folder_name] = article.folder.name
      article_data[:author] = {
        id: article.user_id,
        name: article.user.name
      }
      article_data[:category_name] = article.folder.category.name
      article_data.merge!(solution_article_multilingual_payload(article))
      article_data
    end

    def solution_article_pattern_mobile_private_index(article)
      article_data = solution_article_pattern(article, false).except(:tags, :attachments, :approvals, :cloud_files)
      article_data[:folder_name] = article.folder.name
      article_data[:author] = {
        id: article.user_id,
        name: article.user.name
      }
      article_data[:category_name] = article.folder.category.name
      if article.external?
        article_data[:description] = ''
        article_data[:description_text] = ''
      end
      article_data
    end

    def solution_article_multilingual_payload(article)
      {
        language: article.parent? ? Account.current.language : article.language,
        parent_id: article.parent_id,
        outdated: article.outdated,
        translated_folder_name: article.folder.translated_name_for(language: article.language),
        translated_category_name: article.category.translated_name_for(language: article.language)
      }
    end

    def v1_category_payload
      { solution_category: { name: 'API V1', description: 'API V1 Description' } }.to_json
    end

    def v2_category_payload
      { name: 'API V2', description: 'API V2 Description' }.to_json
    end

    def v1_folder_payload
      { solution_folder: { name: 'API V1', description: 'API V1 Description', visibility: 1 } }.to_json
    end

    def v2_folder_payload
      { name: 'API V2', description: 'API V2 Description', visibility: 1 }.to_json
    end

    def v1_article_payload(folder_id)
      { solution_article: { title: 'API V1', description: 'API V1 Description', status: 1, art_type: 1, folder_id: folder_id } }.to_json
    end

    def v2_article_payload
      { title: 'API V1', description: 'API V1 Description', status: 1, type: 1 }.to_json
    end

    def v1_article_update_payload
      { solution_article: { description: 'API V1 Description' } }.to_json
    end

    def v2_article_update_payload
      { description: 'API V1 Description' }.to_json
    end

    # rubocop:disable Metrics/AbcSize
    def folder_private_api_values(folder_hash, folder)
      folder_hash[:folder][:category_name] = folder.category.name
      folder_hash[:folder][:manage_by_group_ids] = folder.managing_groups ?
        folder.managing_groups.each_with_object([]) { |group, arr| arr << {id: group.id, name: group.name} } : []
      if folder.visible_to_departments?
        folder_hash[:folder][:department_ids] = folder.departments&.each_with_object([]) do |department, arr|
          arr << { id: department.id, name: department.name }
        end
      elsif folder.visible_to_groups?
        folder_hash[:folder][:group_ids] = folder.groups&.each_with_object([]) do |group, arr|
          arr << { id: group.id, name: group.name }
        end
      elsif folder.visible_to_requester_groups?
        folder_hash[:folder][:requester_group_ids] = folder.requester_groups&.each_with_object([]) do |group, arr|
          arr << { id: group.id, name: group.name }
        end
      end
      folder_hash
    end
    # rubocop:disable Metrics/AbcSize

    def folder_public_api_values(folder_hash, folder)
      folder_hash[:folder][:manage_by_group_ids] = folder.manage_by_group_ids
      if folder.visible_to_departments?
        folder_hash[:folder][:department_ids] = folder.visible_ids_for_api
      elsif folder.visible_to_groups?
        folder_hash[:folder][:group_ids] = folder.visible_ids_for_api
      elsif folder.visible_to_requester_groups?
        folder_hash[:folder][:requester_group_ids] = folder.visible_ids_for_api
      end
      folder_hash
    end
  end
end
