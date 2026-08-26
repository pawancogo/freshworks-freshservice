# frozen_string_literal: true
class Solution::ArticleBlueprint < ApplicationBlueprint
  view :skeleton do
    fields  :position, :folder_id, :category_id, :thumbs_up, :thumbs_down, :modified_by, 
      :modified_at, :hits, :art_type, :inserted_into_tickets, :url, :workspace_id, :deleted
    field :get_tag_names, name: :tags
  end

  view :central_skeleton do
    fields :language
  end

  view :sas_email do
    fields :id, :title, :desc_un_html, :direct_url
    field :jwt_token do |article, options|
      article.external? ? nil : JWT.encode({ article_id: article.id, articles: options[:article_ids], ticket_id: options[:ticket_id], consumer: ArticleTicket::SUPPORTED_TYPES[:ml] }, Helpdesk::SECRET_2)
    end
  end

  # these associated skeleton fields are required for IRIS
  view :associated_skeleton do
    fields   :status, :user_id, :source, :source_name
    field :title do |article|
      CGI.unescapeHTML(article.title)
    end
    field :approval_status, if: ->(obj, _options) { feature?(:solution_approvals) }
  end

  view :central_skeleton do
    fields :status_token, :type_token, :approval_status_name, :review_date, :portal_ids
  end

  view :folders_entities do
    include_view :private_api
  end

  view :central_heavy_fields do
    fields :description, :desc_un_html, :group_folder_group_ids, :folder_department_ids,
           :group_folder_requester_group_ids, :group_folder_department_ids, :group_folder_workspace_ids, :applicable_to_workspace_ids
    field :tags do |article|
      article.get_tag_names.concat(article.keywords)
    end
    field :attachment_names, name: :attachments
    field :attachment_urls do |article|
      article.attachments_from_version.map(&:attachment_url_for_api)
    end
    field :folder_visibility do |article|
      article.folder.visibility
    end
  end

  view :public_api do
    excludes :hits, :desc_un_html, :art_type, :tags
    field :art_type, name: :article_type
    field :hits, name: :views
    field :desc_un_html, name: :description_text
    field :keywords
    field :review_date
    association :current_version, blueprint: Solution::ArticleVersionBlueprint, view: :public, name: :version
  end

  view :public_api_show do
    include_view :public_api
    field :get_tag_names, name: :tags
    field :accessible_in_portal?, name: :accessible_in_portal, if: ->(_obj, _options) { Account.current.esm_multiple_portals_itsm? }
    association :attachments_from_version, blueprint: Helpdesk::AttachmentBlueprint, view: :public_api, name: :attachments
    association :approvals, blueprint: Itil::ApprovalBlueprint, view: :public_api, if: ->(obj, _options) { feature?(:solution_approvals) }
    association :cloud_attachments_from_version, blueprint: Helpdesk::CloudFileBlueprint, view: :associated_skeleton, name: :cloud_files
  end

  view :channel_article_index do
    include_view :public_api
    field :get_tag_names, name: :tags
  end

  view :private_api do
    include_view :public_api
    # used for private API index and descriptions shouldn’t be included.
    excludes :description, :description_text
    field(:language) { |article| article.parent? ? Account.current.language : article.language }
    field :parent_id
    field :outdated
    field :expired?, name: :expired
    field :folder_name do |article| 
      article.folder.translated_name_for(language: article.language)
    end
    field :author do |article|
      {
        id: article.user_id,
        name: article.user&.name
      }
    end
    field :category_name do |article|
      article.folder.category.name
    end
    field :translated_folder_name do |article|
      article.folder.translated_name_for(language: article.language)
    end
    field :translated_category_name do |article|
      article.category.translated_name_for(language: article.language)
    end
    field :folder_has_parent do |article|
      article.folder.ancestry.present?
    end
    field :child_articles_count do |article|
      article.children.size if article.parent?
    end
  end

  # Temporary fix - need description and description text for rendering in ios
  view :private_api_mobile do
    include_view :private_api
    excludes :language, :parent_id, :outdated, :translated_folder_name, :translated_category_name
    field :description do |article|
      article.external? ? '' : article.description
    end
    field :desc_un_html, name: :description_text do |article|
      article.external? ? '' : article.desc_un_html
    end
  end

  view :private_api_show do
    include_view :public_api_show
    include_view :private_api # redundant but avoids redundant field declarations 
    excludes :agent_id
    field :modified_by do |article| 
      article.last_modified_user&.name
    end
    field :group_id do |article|
      article.folder.manage_by_group_ids
    end
    field :author_avatar_url do |article|
      article.user.avatar_url
    end
    transform Solution::ArticleTranslationsTransformer
    association :attachments_from_version, blueprint: Helpdesk::AttachmentBlueprint, view: :private_api, name: :attachments
    association :approvals, blueprint: Itil::ApprovalBlueprint, view: :private_api, if: ->(obj, _options) { feature?(:solution_approvals) }
  end

  view :private_problem_association do
    fields :id, :title, :description, :url, :workspace_id
    field :desc_un_html, name: :description_text
    field :art_type, name: :article_type
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :private_api
    association :cloud_files, blueprint: Helpdesk::CloudFileBlueprint, view: :private_api
  end

  view :private_search_index do
    include_view :private_problem_association
    field :published?, name: :is_published
    field :external?, name: :is_external
    field :category_name do |obj|
      obj.folder.category.translated_name_for(language: obj.language)
    end
    excludes :attachments, :cloud_files
  end

  view :private_ticket_search_index do
    include_view :private_search_index
    field :is_folder_visible do |obj, options|
      visible_folder_ids = options[:visible_folder_ids]
      visible_folder_ids.present? && visible_folder_ids.include?(obj.folder_id)
    end
    field :url do |obj, options|
      obj.external? ? obj.url : Rails.application.routes.url_helpers.support_solutions_article_url(obj, host: options[:portal_host])
    end
  end

  # defining this view so that we need not unnecessarily query tags, cloud files, attachments for
  # listing out articles sent for approval.
  view :current_user_approvals do
    include_view :private_api
    association :approvals, blueprint: Itil::ApprovalBlueprint, view: :public_api
  end

  view :translations do
    fields :id, :status, :outdated
  end

  view :channel_view do
    field :id
    field :title
    field :description do |solution|
      description = solution.desc_un_html || ''
      (description.length > 255) ? "#{description[0..252]}..." : description
    end
    field :external_article do |solution|
      solution.url.present?
    end
    field :show_read_more do |solution|
      solution.desc_un_html.length > 255 || solution.url.present?
    end
    field :direct_url, name: :url
  end

  view :service_bot_channel_view do
    include_view :channel_view
    field :url do |article|
      article.url || article.main_portal_url
    end
    field :show_read_more do |article|
      article.desc_un_html.length >= 255 ||
      article.url.present? ||
      article.attachments.present?
    end
  end

  view :popular do
    fields :id
    field :title do |article|
      CGI.unescapeHTML(article.title)
    end
    field :url, name: :external_url
    field :description do |article|
      article.clean_description.try(:[], 0..100)
    end
  end

  view :support do
    include_view :popular
  end

  view :support_index do
    include_view :support
    field :modified_at
  end

  view :support_show do
    fields :id,  :description, :modified_at
    field :title do |article|
      CGI.unescapeHTML(article.title)
    end
    association :folder, blueprint: Solution::FolderBlueprint, view: :support
    association :category, blueprint: Solution::CategoryBlueprint, view: :support do |article|
      article.folder.category
    end
    field(:voted_by_user) { |article| article.voted_by_user?(User.current) }
    association :attachments_from_version, blueprint: Helpdesk::AttachmentBlueprint, view: :support, name: :attachments
    association :cloud_attachments_from_version, blueprint: Helpdesk::CloudFileBlueprint, view: :public_api, name: :cloud_files
  end

  view :support_search do
    include_view :support
    field :description, name: :description_html
    field :desc_un_html
    field :folder_has_parent do |article|
      article.folder.ancestry.present?
    end
    field :category_name do |article|
      article.folder.category.translated_name_for(language: article.language)
    end
    field :folder_name do |article|
      article.folder.translated_name_for(language: article.language)
    end
  end
  view :freddy_acl do
    fields :id, :title
    field :desc_un_html, name: :description
  end

  view :response_suggester do
    fields :id, :title
    field :direct_url, name: :url
    field :published?, name: :is_published
  end
end
