module Mobile::Actions::Change

  PLANNING_MOB_JSON = {
    only: [:description],
    include: {
      attachments: {
        only: [:id, :content_content_type, :content_file_name, :content_file_size]
      }
    }
  }

  MOB_INDEX_JSON = {
    only: [:display_id, :id, :impact, :priority, :status, :risk, :subject, :updated_at, :created_at],
    methods: [:status_name, :impact_name, :priority_name, :human_display_id, :change_type_name, :risk_type, :owner_name, :group_name, :approval_status_name],
    include: {
      requester: {
        only: [:id, :name , :deleted]
      }
    },
    tailored_json: true
  }

  MOB_JSON = {
    only: [:display_id, :id, :owner_id, :impact, :priority, :status, :risk, :change_type, :subject, 
      :created_at, :updated_at, :deleted, :approval_status, :planned_start_date, :planned_end_date, :state_flow_id, :state_traversal],
    methods: [:status_name, :impact_name, :priority_name, :human_display_id, :updated_at, :risk_type, 
      :change_type_name, :approval_status_name, :description, :description_html, :change_window_meta],
    include: { 
      owner: {
        only: [:id, :name],
        methods: [:avatar_url]
      },
      requester: {
        only: [:id, :name, :deleted]
      },
      attachments: {
        only: [:id, :content_content_type, :content_file_name, :content_file_size]
      },
      change_reason: PLANNING_MOB_JSON,
      change_impact: PLANNING_MOB_JSON,
      change_plan: PLANNING_MOB_JSON,
      backout_plan: PLANNING_MOB_JSON
    },
    tailored_json: true
  }

  VIEW_TABS = [
    "incidents",
    "activities",
    "cis"
  ]
  
  #used in public approval json
  PUBLIC_APPROVABLE_DETAIL = {
    only: [:display_id, :priority, :approval_status, :planned_start_date,
      :planned_end_date,:subject, :created_at],
    methods: [:human_display_id,:status_name, :impact_name, :priority_name,:approval_status_name,
      :description, :description_html, :planning_fields],
    include: {
      requester: { only: [:name, :id], methods: [ :avatar_url] },
      change_reason: { only: [:description] },
      change_impact: { only: [:description] },
      change_plan:   { only: [:description] },
      backout_plan:  { only: [:description] }
    }
  }

  MOB_JSON_APPROVAL_LIST = {
    only: [ :id, :display_id, :subject, :priority],
    methods: [ :human_display_id],
    include: {
      requester: {
        only: [ :name, :id],
        methods: [ :avatar_url]
      }
    },
    tailored_json: true
  }
  
  PLANNING_DETAILS_JSON = {
    only:[],
    methods: :planning_fields,
    include:{},
    tailored_json: true
  }

  PLANNING_MOB_JSON_V2 = {
    only: [:description],
    methods:[:label, :name],
    include: {
      attachments: {
        only: [:id, :content_content_type, :content_file_name, :content_file_size]
      }
    }
  }

  PUBLIC_APPROVABLE_MOB_JSON = {
    only: [:display_id],
    methods: [ :human_display_id, :planning_fields ],
    include: {
      requester: {
        only: [ :name, :id],
        methods: [ :avatar_url]
      },
      attachments: {
        only: [ :content_file_name, :id, :content_content_type, :content_file_size ]
      },
    }
  }.deep_freeze

  def to_mob_json
    field_list = MOB_JSON.dup
    field_list[:only].concat([:workspace_id])
    result = as_json(field_list, false)
    planning_json = as_json(PLANNING_DETAILS_JSON, false)
    result["change"]["planning_fields"] = planning_json.dig("change", "planning_fields")
    result
  end

  def to_mob_json_index
    cloned_mobile_index_json = MOB_INDEX_JSON.clone
    cloned_mobile_index_json[:only] << :workspace_id
    as_json(cloned_mobile_index_json, false)
  end
  alias_method :to_mob_json_search, :to_mob_json_index

  def to_mob_json_approval_list
    as_json(MOB_JSON_APPROVAL_LIST)
  end
  
end
