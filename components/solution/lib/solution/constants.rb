# frozen_string_literal: true

module Solution::Constants

  COMMON_FIELDS = %w(title article_type user_id folder_id tags keywords status knowledge_cue_id workspace_id source).freeze

  ARTICLE_FIELDS = (COMMON_FIELDS + %w(description attachments review_date remarks cloud_files cloud_attachments send_for_approval outdate_child_articles language parent_id outdated translated_category_name translated_folder_name template_id)).freeze

  EXTERNAL_ARTICLE_FIELDS = (COMMON_FIELDS + %w(url)).freeze

  UPDATE_ARTICLE_FIELDS = { all: ARTICLE_FIELDS, admin_tasks: ['agent_id'] }.freeze

  ARTICLE_ATTRIBUTES_TO_BE_STRIPPED = %w(title).freeze

  SORT_BY_DIRECTIONS = %w(asc desc)
  SORT_BY_FIELDS = %w(status thumbs_up thumbs_down hits inserted_into_tickets author folder updated_at)
  FILTER_BY_FIELDS = %w(insights assigned_approvals untranslated trash).freeze
  MSP_ADDITIONAL_FILTER_BY_FIELDS = %w(included_workspaces excluded_workspaces).freeze

  CATEGORY_PERMITTED_FIELDS = [:name, :description, :visible_in_portals, :workspace_id, translations: {}].freeze

  FOLDERS_PERMITTED_FIELDS = [:category_id, :name, :description, :parent_id, :visibility, :group_ids, :requester_group_ids, :manage_by_group_ids, :department_ids, :workspace_ids, :workspace_id, :applicable_to_workspace_ids, :portal_access_mode, :portal_ids, approval_settings: [:approver_ids, :approval_type], translations: {}].freeze

  TITLE_MAX_LENGTH = 240
  TITLE_MIN_LENGTH = 3
  KEYWORD_MAX_LENGTH = 50
  KEYWORD_MIN_LENGTH = 2
  KEYWORDS_MAX_COUNT = 25
  BULK_RESTORE_LIMIT = 30

  ACTION_FEATURES = %w(send_for_approval generate).deep_freeze

  STATUSES = [
    [ :draft,     "solutions.status.draft",        1 ], 
    [ :published, "solutions.status.published",    2 ],
    [ :in_review, "solutions.status.in_review",    3 ],
    [ :edits_suggested, "solutions.status.edits_suggested",    4 ],
    [ :approved, "solutions.status.approved",    5 ]
  ]

  STATUS_OPTIONS = STATUSES.map { |i| [i[1], i[2]] }
  STATUS_NAMES_BY_KEY = Hash[STATUSES.map { |i| [i[2], i[1]] }]
  STATUS_KEYS_BY_TOKEN = Hash[STATUSES.map { |i| [i[0], i[2]] }]
  STATUS_TOKEN_BY_KEY = Hash[STATUSES.map { |i| [i[2], i[0]] }]

  TYPES = [
    [ :permanent,  "solutions.types.permanent",   1 ],
    [ :workaround, "solutions.types.workaround",  2 ]
  ]

  SOURCE_NAME = {
    agent_portal: 'Agent Portal',
    generative_ai: 'Freddy',
    problem: 'Problem'
  }.with_indifferent_access

  TYPE_OPTIONS = TYPES.map { |i| [i[1], i[2]] }
  TYPE_NAMES_BY_KEY = Hash[TYPES.map { |i| [i[2], i[1]] }]
  TYPE_KEYS_BY_TOKEN = Hash[TYPES.map { |i| [i[0], i[2]] }]
  TYPE_TOKEN_BY_KEY = Hash[TYPES.map { |i| [i[2], i[0]] }]

  SORT_FIELDS = [ 
    [ :created_desc,  'Date Created (Newest First)',    "created_at DESC" ],    
    [ :created_asc,   'Date Created (Oldest First)',    "created_at ASC"  ],    
    [ :updated_desc,  'Last Modified (Newest First)',   "updated_at DESC" ],   
    [ :updated_asc,   'Last Modified (Oldest First)',   "updated_at ASC"  ],    
    [ :title_asc,     'Title (a..z)',                   "title ASC"       ],   
    [ :title_desc,    'Title (z..a)',                   "title DESC"      ],    
 ]

 SORT_FIELD_OPTIONS = SORT_FIELDS.map { |i| [i[1], i[0]] }    
 SORT_SQL_BY_KEY = Hash[SORT_FIELDS.map { |i| [i[0], i[2]] }]

 # Solution folder visiblity constants moved to here

 VISIBILITY = [
    [ :anyone, "solutions.visibility.all", 1 ], 
    [ :logged_users, "solutions.visibility.logged_in_users", 2 ],
    [ :agents, "solutions.visibility.agents", 3 ],
    [ :departments, "itil.solutions.visibility.departments", 4],
    [ :groups, "itil.solutions.visibility.groups", 5],
    [ :requester_groups, "itil.solutions.visibility.requester_groups", 6],
    [ :workspaces, "itil.solutions.visibility.workspaces", 7]
  ]
  #VISIBILITY_OPTIONS = VISIBILITY.map { |i| [i[1], i[2]] }
  #VISIBILITY_NAMES_BY_KEY = Hash[VISIBILITY.map { |i| [i[2], i[1]] }] 
  VISIBILITY_KEYS_BY_TOKEN = Hash[VISIBILITY.map { |i| [i[0], i[2]] }]
  VISIBILITY_TOKEN_BY_KEYS = Hash[VISIBILITY.map { |i| [i[2], i[0]] }]
  VISIBILITY_NAME_BY_TOKEN = Hash[VISIBILITY.map { |i| [i[2], i[0].to_s.titleize] }]

  API_OPTIONS = {
    except:   [:account_id, :import_id, :additional_data],
    include:  {
      tags: { only: [:name] },
      attachments: {
        only: [:id, :content_content_type, :content_file_name, :content_file_size]
      },
      cloud_files: { only: [:id, :url, :application_id, :filename] },
      folder: {
        except: [:account_id,:import_id],
        include: { department_accesses: { only: [:permissible_id] } }
      }
    }
  }

  ALL_PORTALS_VISIBILITY_IDENTIFIER = [0]

  def self.visibility_options
    VISIBILITY.map { |i| [I18n.t(i[1]), i[2]] }
  end

  def self.visibility_names_by_key
     Hash[VISIBILITY.map { |i| [i[2], I18n.t(i[1])] }] 
  end

end
