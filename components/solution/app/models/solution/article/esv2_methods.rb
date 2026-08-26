class Solution::Article
  module Esv2Methods
    extend ActiveSupport::Concern

    def to_esv2_json
      only_parameters = [:workspace_id, :title, :desc_un_html, :user_id, :status, :created_at, :updated_at, :account_id, :art_type, :folder_id, :language, :deleted ]
      json = {
        root: false,
        tailored_json: true,
        only: only_parameters,
        methods: [:group_folder_workspace_ids, :tag_names, :group_folder_group_ids, :folder_department_ids, :group_folder_requester_group_ids, :group_folder_department_ids, :folder_category_id, :folder_visibility, :applicable_to_workspace_ids, :portal_ids]
      }
      as_json(json).merge(attachments: attachment_names).to_json
    end

    # appending keywords inside tags array to handle search based on keyword
    def tag_names
      tags.map(&:name).concat(keywords)
    end

    delegate :category_id, :visibility, to: :folder, prefix: true

    delegate :applicable_to_workspace_ids, to: :folder

    def root_folder
      folder.root
    end

    def group_folder_group_ids
      group_ids = []
      if self.folder.visibility == Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:groups]
        group_ids += root_folder.group_accesses.pluck(:group_id) if root_folder.group_accesses
        group_ids += root_folder.managing_group_accesses.pluck(:group_id) if root_folder.managing_group_accesses
      end
      group_ids
    end

    def group_folder_requester_group_ids
      ((folder.visibility == Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:requester_groups]) && root_folder.requester_group_accesses) ?
        root_folder.requester_group_accesses.pluck(:permissible_id) : []
    end

    def group_folder_department_ids
      @dep_ids ||= ((folder.visibility == Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:departments]) && root_folder.department_accesses) ?
        root_folder.department_accesses.pluck(:permissible_id) : []
    end

    def group_folder_workspace_ids
      ((folder.visibility == Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:workspaces]) && root_folder.workspace_accesses) ?
        root_folder.workspace_accesses.pluck(:permissible_id) : []
    end

    alias_method :folder_department_ids, :group_folder_department_ids

    def related(limit = 10)
      search_key = "#{tag_names.join(' ')} #{title}"
      return [] if search_key.blank? || (search_key = search_key.gsub(/[\^\$]/, '')).blank?
      begin
        Search::RelatedArticleSearch.new(search_key, limit, id).call
      rescue Exception => e
        NewRelic::Agent.notice_error(e)
        []
      end
    end
  end
end
