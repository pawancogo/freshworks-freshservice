# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# Note that this schema.rb definition is the authoritative source for your
# database schema. If you need to create the application database on another
# system, you should be using db:schema:load, not running all the migrations
# from scratch. The latter is a flawed and unsustainable approach (the more migrations
# you'll amass, the slower it'll run and the greater likelihood for issues).
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[6.1].define(version: 2026_05_27_120000) do

  create_table "account_additional_settings", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "email_cmds_delimeter"
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.string "ticket_id_delimiter", default: "#"
    t.boolean "pass_through_enabled", default: true
    t.string "bcc_email"
    t.text "supported_languages"
    t.integer "api_limit", default: 1000
    t.integer "date_format", default: 1
    t.text "additional_settings"
    t.string "currency_symbol", default: "$"
    t.text "secret_keys"
    t.json "flags"
    t.index ["account_id"], name: "index_account_id_on_account_additional_settings"
  end

  create_table "account_configurations", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.text "contact_info"
    t.text "billing_emails"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id"], name: "index_for_account_configurations_on_account_id"
  end

  create_table "accounts", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.string "full_domain"
    t.string "time_zone"
    t.string "helpdesk_name"
    t.bigint "ticket_display_id", default: 0
    t.string "google_domain"
    t.boolean "ssl_enabled", default: false
    t.boolean "premium", default: false
    t.bigint "problem_display_id", default: 0
    t.bigint "change_display_id", default: 0
    t.bigint "release_display_id", default: 0
    t.bigint "ci_display_id", default: 0
    t.integer "session_timeout"
    t.string "freshid_account_id"
    t.string "freshid_bundle_id"
    t.integer "mode", limit: 2, default: 1
    t.index ["full_domain"], name: "index_accounts_on_full_domain", unique: true
    t.index ["time_zone"], name: "index_accounts_on_time_zone"
  end

  create_table "achieved_quests", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "user_id"
    t.bigint "account_id"
    t.bigint "quest_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["quest_id", "account_id"], name: "index_achieved_quests_on_quest_id_and_account_id"
    t.index ["user_id", "account_id", "quest_id"], name: "index_achieved_quests_on_user_id_account_id_quest_id", unique: true
  end

  create_table "ad_user_field_mappings", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.string "name"
    t.string "description"
    t.boolean "is_default", default: false
    t.text "fields_map"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "is_default"], name: "index_ad_user_field_mappings_on_account_id_is_default"
  end

  create_table "addon_configurations", primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false
    t.bigint "non_recurring_addon", null: false
    t.boolean "auto_recharge_enabled"
    t.integer "recharge_quantity"
    t.json "config"
    t.datetime "created_at", precision: 6, null: false
    t.datetime "updated_at", precision: 6, null: false
    t.index ["account_id"], name: 'index_addon_configurations_on_account_id'
    t.index %w(account_id non_recurring_addon), name: "index_addon_configuration_acc_id_addon"
  end

  create_table "addresses", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "first_name"
    t.string "last_name"
    t.text "address1"
    t.text "address2"
    t.string "country"
    t.string "state"
    t.string "city"
    t.string "zip"
    t.bigint "account_id"
    t.bigint "addressable_id"
    t.string "addressable_type"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.json "additional_info"
    t.index ["account_id", "addressable_id", "addressable_type"], name: "index_addresses_on_account_id_addressable"
  end

  create_table "admin_canned_responses", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "title"
    t.text "content", limit: 4294967295, collation: "utf8mb4_bin"
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.text "content_html", limit: 4294967295, collation: "utf8mb4_bin"
    t.bigint "folder_id"
    t.integer "workspace_id"
    t.index ["account_id", "workspace_id", "folder_id", "title"], name: "index_ca_responses_on_account_id_ws_fid_title", length: { title: 20 }
  end

  create_table "admin_data_imports", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "import_type"
    t.boolean "status"
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "source"
    t.bigint "import_object"
    t.index ["account_id", "created_at"], name: "index_data_imports_on_account_id_and_created_at"
    t.index ["account_id", "import_object"], name: "index_data_imports_on_account_id_and_import_object"
  end

  create_table "admin_user_accesses", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "accessible_type"
    t.bigint "accessible_id"
    t.bigint "user_id"
    t.bigint "visibility"
    t.bigint "group_id"
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "workspace_id"
    t.index ["account_id", "accessible_type", "accessible_id"], name: "index_admin_user_accesses_on_account_id_and_acc_type_and_acc_id"
    t.index ["user_id"], name: "index_admin_user_accesses_on_user_id"
  end

  create_table "admin_users", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.string "password_salt"
    t.string "crypted_password"
    t.string "email"
    t.string "perishable_token"
    t.string "persistence_token"
    t.integer "role"
    t.boolean "active", default: false
    t.datetime "last_request_at"
    t.datetime "created_at"
    t.datetime "updated_at"
  end

  create_table "agent_groups", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "group_id", null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "account_id"
    t.boolean "observer", default: false
    t.string "privileges", default: "0"
    t.boolean "leader", default: false, null: false
    t.integer "workspace_id"
    t.index %w(account_id user_id group_id), name: 'index_agent_groups_on_account_id_user_id_group_id'
    t.index %w(account_id workspace_id user_id group_id), name: 'index_agent_groups_on_account_id_ws_id_user_id_group_id', unique: true
    t.index ["group_id", "user_id"], name: "agent_groups_group_user_ids"
  end

  create_table "agent_configs", id: { type: :bigint, unsigned: true }, charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "agent_id", null: false
    t.integer "config_id", limit: 1, null: false, unsigned: true
    t.integer "workspace_id"
    t.json "config"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index %w(account_id agent_id config_id workspace_id), name: "idx_agent_configs_unique", unique: true
  end

  create_table "agents", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "user_id"
    t.text "signature"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "ticket_permission", default: 1
    t.boolean "occasional", default: false
    t.string "google_viewer_id"
    t.text "signature_html"
    t.bigint "points"
    t.bigint "scoreboard_level_id"
    t.bigint "account_id"
    t.boolean "available", default: true
    t.datetime "active_since"
    t.bigint "scopes", default: 1
    t.integer "license_type", limit: 1, default: 1, null: false
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.integer "availability_mode", limit: 1, default: 2, null: false
    t.integer "agent_type", limit: 1, default: 1, null: false, unsigned: true
    t.index ["account_id", "api_name"], name: "index_agents_on_accid_apiname", unique: true
    t.index ["account_id", "user_id"], name: "index_agents_on_account_id_and_user_id"
  end

  create_table "ai_agent_channel_mappings", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "ai_agent_id", null: false
    t.integer "channel", limit: 1, null: false, unsigned: true
    t.string "channel_instance_id", null: false
    t.integer "status", limit: 1, default: 0, null: false
    t.json "additional_settings"
    t.json "launched_channels"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.index %w[account_id ai_agent_id channel channel_instance_id], name: "idx_ai_agent_channel_mappings_agent_channel_instance", unique: true
    t.index %w[account_id ai_agent_id], name: "idx_ai_agent_channel_mappings_account_ai_agent"
    t.index %w[account_id channel], name: "idx_ai_agent_channel_mappings_account_channel"
  end

  create_table "ai_agents", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "agent_id", null: false
    t.string "name", null: false
    t.integer "status", limit: 1, default: 1, unsigned: true
    t.integer "usage_state", limit: 1, default: 1, unsigned: true
    t.integer "agent_type", limit: 1, default: 1, unsigned: true
    t.json "additional_properties"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index %w[account_id status], name: "index_ai_agents_on_account_id_status"
    t.index %w[account_id agent_id], name: "index_ai_agents_on_account_id_agent_id", unique: true
  end

  create_table "app_business_rules", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "va_rule_id"
    t.bigint "application_id"
    t.bigint "installed_application_id"
    t.bigint "account_id"
    t.index ["account_id", "installed_application_id"], name: "index_on_installed_app_and_account_id"
    t.index ["account_id", "va_rule_id"], name: "index_on_va_rule_and_account_id"
  end

  create_table "applications", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.string "display_name"
    t.string "description"
    t.integer "listing_order"
    t.text "options"
    t.bigint "account_id", default: 0
    t.string "application_type", default: "freshplug", null: false
  end

  create_table "approval_module_mappings", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.integer "actionable_method", null: false
    t.string "actionable_type"
    t.bigint "actionable_id"
    t.bigint "actionable_data"
    t.integer "approval_status", limit: 1
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "workspace_id"
    t.index ["account_id", "actionable_id", "actionable_type"], name: "index_approval_module_mappings_on_account_actionable"
  end

  create_table "article_tickets", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "article_id"
    t.bigint "ticket_id"
    t.bigint "account_id"
    t.integer "mapping_type", limit: 1, default: 1
    t.index ["account_id", "article_id"], name: "index_create_article_tickets_on_account_id_article_id"
  end

  create_table "asset_assignment_activities", id: :bigint, unsigned: true, options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "asset_id", null: false
    t.bigint "assignment_activity_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index %w(account_id asset_id), name: "index_assignment_activities_on_account_id_and_asset_id"
  end

  create_table 'asset_assignment_histories', id: :bigint, unsigned: true, options: 'ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci', force: :cascade do |t|
    t.bigint 'account_id', null: false
    t.bigint 'assigned_by', unsigned: true
    t.bigint 'unassigned_by', unsigned: true
    t.datetime 'assigned_on'
    t.datetime 'assigned_till'
    t.bigint 'asset_id', null: false
    t.bigint 'user_id', null: false
    t.datetime 'created_at'
    t.datetime 'updated_at'
    t.bigint 'assigned_by_source_id', null: false, unsigned: true
    t.bigint 'unassigned_by_source_id', unsigned: true
    t.index %w(account_id asset_id), name: 'index_assignment_history_on_account_id_and_asset_id'
    t.index %w(account_id user_id), name: 'index_assignment_history_on_account_id_and_user_id'
  end

  create_table "asset_candidates", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "source_id", null: false
    t.integer "source_type", limit: 1, null: false
    t.string "discovered_asset_name"
    t.bigint "asset_id"
    t.boolean "deleted", default: false, null: false
    t.integer "workspace_id", default: 2, null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.json "meta"
    t.index ["account_id", "asset_id"], name: "index_asset_candidate_on_account_id_and_asset_id"
    t.index ["account_id", "source_id", "discovered_asset_name"], name: "index_asset_candidate_on_account_id_source_id_asset_name", unique: true
    t.index ["account_id", "source_id", "source_type"], name: "index_asset_candidate_on_account_id_source_id_source_type"
  end

  create_table "assignment_policies", primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint 'id', null: false, unsigned: true, auto_increment: true
    t.string "name"
    t.text "description"
    t.bigint "account_id", null: false
    t.text "data"
    t.integer "position"
    t.boolean "active", default: true
    t.boolean "deactivated", default: false
    t.integer "module_type", limit: 1, null: false
    t.integer "workspace_id", default: 2
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index %W(account_id  module_type name workspace_id), name: "index_on_acc_id_module_type_name_ws_id", unique: true
    t.index %W(account_id workspace_id module_type api_name), name: "index_assignment_policies_on_pt_accid_apiname", unique: true
  end

  create_table "authorizations", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "provider"
    t.string "uid"
    t.bigint "user_id"
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.text "freshid_tokens"
    t.index ["account_id", "uid", "provider"], name: "index_authorizations_on_account_id_uid_and_provider"
    t.index ["account_id", "user_id"], name: "index_authorizations_on_account_id_and_user_id"
  end

  create_table "board_columns", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "board_id"
    t.bigint "column_id"
    t.bigint "account_id"
    t.text "card_order"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "board_id", "column_id"], name: "index_board_columns_on_account_id_board_id_and_column_id", unique: true
    t.index ["account_id"], name: "index_board_columns_on_account_id"
  end

  create_table "bulk_import_job_records", primary_key: %w[id account_id], charset: "utf8mb4", collation: "utf8mb4_unicode_ci", options: "ENGINE=InnoDB\n/*!50100 PARTITION BY HASH (`account_id`)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.string "job_id", null: false
    t.bigint "account_id", null: false, unsigned: true
    t.integer "record_index", null: false
    t.integer "status", limit: 1
    t.bigint "created_entity_id"
    t.integer "created_entity_type"
    t.integer "error_code"
    t.text "error_message"
    t.json "error_details"
    t.datetime "created_at", null: false
    t.datetime "updated_at"
    t.index %w[account_id job_id record_index], name: "index_bulk_import_job_records_unique", unique: true
    t.index %w[job_id account_id status], name: "index_bulk_import_job_records_job_id_account_id_status"
  end

  create_table "bulk_import_jobs", primary_key: %w[id account_id], charset: "utf8mb4", collation: "utf8mb4_unicode_ci", options: "ENGINE=InnoDB\n/*!50100 PARTITION BY HASH (`account_id`)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.string "job_id", null: false
    t.bigint "account_id", null: false
    t.integer "entity_type", null: false
    t.integer "status", limit: 1, default: 1, null: false
    t.integer "total_records", default: 0, null: false
    t.integer "processed_records", default: 0, null: false
    t.integer "failed_records", default: 0, null: false
    t.integer "successful_records", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "completed_at"
    t.index %w[job_id account_id], name: "index_bulk_import_jobs_job_id_account_id", unique: true
  end

  create_table "business_calendars", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.text "business_time_data"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.text "holiday_data"
    t.integer "version", default: 1
    t.string "name"
    t.string "description"
    t.string "time_zone"
    t.boolean "is_default", default: false
    t.integer "position", limit: 2, unsigned: true
    t.text "condition_data"
    t.boolean "deleted", default: false
    t.integer "workspace_id", default: 2
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.index ["account_id", "workspace_id", "api_name"], name: "index_business_calendars_on_accid_apiname", unique: true
    t.index ["account_id", "name", "workspace_id"], name: "index_on_acc_id&name&ws_id", unique: true
    t.index ["account_id", "position"], name: "index_business_calendars_on_position"
    t.index ["account_id"], name: "index_business_calendars_on_account_id"
  end

  create_table "business_calendar_policies", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.string "description"
    t.integer "position", limit: 2, null: false
    t.json "data"
    t.integer "module_type", limit: 1, null: false
    t.bigint "business_calendar_id", null: false
    t.bigint "account_id", null: false
    t.integer "workspace_id", default: 2, null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.index ["account_id", "name", "module_type", "workspace_id"], name: "index_on_account_id_name_module_type_workspace_id", unique: true
    t.index %w(account_id workspace_id module_type api_name), name: 'index_business_calendar_policies_on_accid_wsid_mod_apiname', unique: true
  end

  create_table "business_rules", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name", null: false
    t.integer "module_type", limit: 3
    t.string "description", limit: 1024
    t.bigint "item_id"
    t.integer "user_type", limit: 3, null: false
    t.integer "form_type", limit: 3, null: false
    t.integer "rule_type", limit: 3, null: false
    t.integer "state", limit: 3, null: false
    t.integer "position", limit: 2, null: false
    t.integer "flags", limit: 2, null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "workspace_id", default: 2
    t.json "rule_data"
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.index %w(account_id workspace_id module_type api_name), name: "index_business_rules_on_accid_wsid_mod_apiname", unique: true
    t.index ["account_id", "workspace_id", "module_type", "name"], name: "index_business_rules_mapping_accid_wsid_modtype_name", unique: true
  end

  create_table "ca_folders", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.boolean "is_default", default: false
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "folder_type"
    t.boolean "deleted", default: false
    t.integer "workspace_id"
    t.index ["account_id", "workspace_id", "folder_type"], name: "index_ca_folders_on_account_id_ws_folder_type"
  end

  create_table "cab_agenda", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "change_window_id", null: false
    t.bigint "change_id", null: false
    t.string "comments", limit: 1000
    t.integer "position", limit: 1, null: false, unsigned: true
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "change_window_id"], name: "index_cab_agenda_on_account_id_and_change_window_id"
  end

  create_table "catalog_additional_items", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "item_id"
    t.bigint "additional_item_id"
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.boolean "mandatory", default: false
    t.integer "position", limit: 2, default: 1, null: false, unsigned: true
    t.index ["account_id", "item_id"], name: "index_catalog_additional_items_account_catalog_item"
  end

  create_table "catalog_categories", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name", collation: "utf8mb4_bin"
    t.text "description", collation: "utf8mb4_bin"
    t.bigint "account_id"
    t.integer "visibility", default: 1
    t.string "ancestry"
    t.integer "ancestry_depth", default: 0
    t.integer "position"
    t.integer "global_position", default: 0, null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "ref_id"
    t.integer "group_visibility", default: 1
    t.integer "agent_group_visibility", limit: 1, default: 1
    t.integer "workspace_id", default: 2
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.index %w(account_id ancestry_depth workspace_id global_position), name: "idx_cc_acc_depth_ws_gp"
    t.index %w(account_id ancestry_depth workspace_id name), name: "idx_cc_acc_depth_ws_name"
    t.index %w(account_id visibility workspace_id ancestry), name: "idx_cc_acc_vis_ws_ancestry"
    t.index ["account_id", "workspace_id", "api_name"], name: "index_catalog_categories_on_accid_wsid_apiname", unique: true
    t.index ["account_id", "visibility"], name: "index_catalog_categories_on_account_id_visibility"
    t.index ["account_id", "workspace_id", "name"], name: "index_catalog_categories_on_acc_ws_name", unique: true, length: {name: 80}
    t.index ["group_visibility", "account_id"], name: "index_catalog_categories_on_account_gp_visibility"
  end

  create_table "catalog_group_visibilities", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "item_id"
    t.bigint "group_id"
    t.bigint "category_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "group_type", limit: 1, default: 1, null: false
    t.index ["account_id", "item_id", "group_id"], name: "index_catalog_group_visibilities_on_account_id_item_id_group_id"
    t.index ["category_id", "account_id"], name: "index_on_category_id_account"
    t.index %w(account_id item_id group_id group_type), name: "idx_acc_item_group_grp_type"
  end

  create_table "catalog_item_fields", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false
    t.string "name"
    t.string "label"
    t.text "description"
    t.bigint "item_id"
    t.string "column_name"
    t.string "field_type"
    t.string "col_type"
    t.integer "position"
    t.boolean "required", default: false
    t.boolean "visible_in_portal", default: false
    t.boolean "deleted", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.text "field_options"
    t.index ["account_id", "field_type", "position"], name: "index_catalog_item_fields_on_account_field_type_position"
    t.index ["item_id", "account_id", "name"], name: "index_catalog_item_fields_on_account_item_and_name", unique: true, length: { name: 100 }
  end

  create_table "catalog_item_picklist_values", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "pickable_id"
    t.string "pickable_type"
    t.integer "position"
    t.string "value"
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "pickable_id", "pickable_type"], name: "index_catalog_item_picklist_values_account_field"
  end

  create_table "catalog_items", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.string "name", collation: "utf8mb4_unicode_ci"
    t.text "description", collation: "utf8mb4_bin"
    t.string "short_description", collation: "utf8mb4_bin"
    t.bigint "category_id"
    t.bigint "account_id", null: false
    t.bigint "display_id"
    t.bigint "product_id"
    t.decimal "cost", precision: 10, scale: 2
    t.boolean "cost_visibility", default: false
    t.integer "quantity"
    t.boolean "quantity_visibility", default: false
    t.integer "delivery_time"
    t.boolean "delivery_time_visibility", default: false
    t.integer "visibility"
    t.boolean "deleted", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.string "icon_name"
    t.integer "group_visibility", default: 1
    t.boolean "attachment_visibility", default: false
    t.boolean "package", default: false
    t.boolean "create_child", default: false
    t.text "configs", size: :medium
    t.integer "item_type", limit: 1, default: 1
    t.bigint "ci_type_id"
    t.integer "version"
    t.string "service_form_id"
    t.binary "serialized_form", limit: 16777215
    t.boolean "botified", default: false
    t.integer "agent_group_visibility", limit: 1, default: 1
    t.integer "workspace_id", default: 2
    t.boolean "has_checklist", default: false, null: false
    t.bigint "template_id"
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.index ["account_id", "workspace_id", "api_name"], name: "index_catalog_items_on_accid_wsid_apiname", unique: true
    t.index ["account_id", "deleted", "visibility", "group_visibility"], name: "index_catalog_items_on_account_deleted_visibility_grp_vis"
    t.index ["account_id", "deleted", "visibility"], name: "index_catalog_items_on_account_deleted_visibility"
    t.index ["account_id", "display_id"], name: "index_catalog_items_on_account_id_display_id"
    t.index ["category_id", "account_id", "name"], name: "index_on_account_category_name", length: { name: 80 }
    t.index ["group_visibility", "account_id"], name: "index_catalog_items_on_account_gp_visibility"
    t.index ['account_id', 'template_id'], name: "index_catalog_items_on_account_id_template_id"
    t.index %w(account_id workspace_id visibility deleted), name: "idx_acc_wrokspace_visib_del"
  end

  create_table "catalog_nested_fields", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "item_field_id"
    t.string "name"
    t.string "label"
    t.string "description"
    t.string "column_name"
    t.integer "level"
    t.boolean "deleted", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "item_field_id", "name"], name: "index_catalog_nested_fields_on_account_id_item_field_id_name", unique: true, length: { name: 100 }
    t.index ["item_field_id", "account_id"], name: "index_catalog_nested_fields_on_field_and_account_id"
  end

  create_table "catalog_requested_item_additional_values", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false
    t.bigint "requested_item_id", null: false
    t.string "string_ri_51"
    t.string "string_ri_52"
    t.string "string_ri_53"
    t.string "string_ri_54"
    t.string "string_ri_55"
    t.string "string_ri_56"
    t.string "string_ri_57"
    t.string "string_ri_58"
    t.string "string_ri_59"
    t.string "string_ri_60"
    t.string "string_ri_61"
    t.string "string_ri_62"
    t.string "string_ri_63"
    t.string "string_ri_64"
    t.string "string_ri_65"
    t.string "string_ri_66"
    t.string "string_ri_67"
    t.string "string_ri_68"
    t.string "string_ri_69"
    t.string "string_ri_70"
    t.string "string_ri_71"
    t.string "string_ri_72"
    t.string "string_ri_73"
    t.string "string_ri_74"
    t.string "string_ri_75"
    t.string "string_ri_76"
    t.string "string_ri_77"
    t.string "string_ri_78"
    t.string "string_ri_79"
    t.string "string_ri_80"
    t.string "string_ri_81"
    t.string "string_ri_82"
    t.string "string_ri_83"
    t.string "string_ri_84"
    t.string "string_ri_85"
    t.string "string_ri_86"
    t.string "string_ri_87"
    t.string "string_ri_88"
    t.string "string_ri_89"
    t.string "string_ri_90"
    t.string "string_ri_91"
    t.string "string_ri_92"
    t.string "string_ri_93"
    t.string "string_ri_94"
    t.string "string_ri_95"
    t.string "string_ri_96"
    t.string "string_ri_97"
    t.string "string_ri_98"
    t.string "string_ri_99"
    t.string "string_ri_100"
    t.string "string_ri_101"
    t.string "string_ri_102"
    t.string "string_ri_103"
    t.string "string_ri_104"
    t.string "string_ri_105"
    t.string "string_ri_106"
    t.string "string_ri_107"
    t.string "string_ri_108"
    t.string "string_ri_109"
    t.string "string_ri_110"
    t.string "string_ri_111"
    t.string "string_ri_112"
    t.string "string_ri_113"
    t.string "string_ri_114"
    t.string "string_ri_115"
    t.string "string_ri_116"
    t.string "string_ri_117"
    t.string "string_ri_118"
    t.string "string_ri_119"
    t.string "string_ri_120"
    t.boolean "boolean_ri_26", default: false, null: false
    t.boolean "boolean_ri_27", default: false, null: false
    t.boolean "boolean_ri_28", default: false, null: false
    t.boolean "boolean_ri_29", default: false, null: false
    t.boolean "boolean_ri_30", default: false, null: false
    t.boolean "boolean_ri_31", default: false, null: false
    t.boolean "boolean_ri_32", default: false, null: false
    t.boolean "boolean_ri_33", default: false, null: false
    t.boolean "boolean_ri_34", default: false, null: false
    t.boolean "boolean_ri_35", default: false, null: false
    t.boolean "boolean_ri_36", default: false, null: false
    t.boolean "boolean_ri_37", default: false, null: false
    t.boolean "boolean_ri_38", default: false, null: false
    t.boolean "boolean_ri_39", default: false, null: false
    t.boolean "boolean_ri_40", default: false, null: false
    t.boolean "boolean_ri_41", default: false, null: false
    t.boolean "boolean_ri_42", default: false, null: false
    t.boolean "boolean_ri_43", default: false, null: false
    t.boolean "boolean_ri_44", default: false, null: false
    t.boolean "boolean_ri_45", default: false, null: false
    t.boolean "boolean_ri_46", default: false, null: false
    t.boolean "boolean_ri_47", default: false, null: false
    t.boolean "boolean_ri_48", default: false, null: false
    t.boolean "boolean_ri_49", default: false, null: false
    t.boolean "boolean_ri_50", default: false, null: false
    t.boolean "boolean_ri_51", default: false, null: false
    t.boolean "boolean_ri_52", default: false, null: false
    t.boolean "boolean_ri_53", default: false, null: false
    t.boolean "boolean_ri_54", default: false, null: false
    t.boolean "boolean_ri_55", default: false, null: false
    t.boolean "boolean_ri_56", default: false, null: false
    t.boolean "boolean_ri_57", default: false, null: false
    t.boolean "boolean_ri_58", default: false, null: false
    t.boolean "boolean_ri_59", default: false, null: false
    t.boolean "boolean_ri_60", default: false, null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "requested_item_id"], name: "index_catalog_requested_item_additional_values_on_account_item", unique: true
  end

  create_table "catalog_requested_item_additional_value_exts", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "requested_item_id", null: false
    t.bigint "account_id", null: false
    t.text "richtext_ri_01", size: :medium
    t.text "richtext_ri_02", size: :medium
    t.text "richtext_ri_03", size: :medium
    t.text "richtext_ri_04", size: :medium
    t.text "richtext_ri_05", size: :medium
    t.text "richtext_ri_06", size: :medium
    t.text "richtext_ri_07", size: :medium
    t.text "richtext_ri_08", size: :medium
    t.text "richtext_ri_09", size: :medium
    t.text "richtext_ri_10", size: :medium
    t.json "formulas"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index %w(account_id requested_item_id), name: "index_catalog_req_item_add_values_ext_on_account_item", unique: true
  end

  create_table "catalog_requested_item_ms_values", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "requested_item_id"
    t.bigint "account_id", null: false
    t.json "multi_dropdown_data"
    t.index ["account_id", "requested_item_id"], name: "index_catalog_requested_item_ms_values_ticket_id_account_id"
  end

  create_table "catalog_requested_item_values", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "requested_item_id"
    t.bigint "account_id", null: false
    t.string "string_ri_01"
    t.string "string_ri_02"
    t.string "string_ri_03"
    t.string "string_ri_04"
    t.string "string_ri_05"
    t.string "string_ri_06"
    t.string "string_ri_07"
    t.string "string_ri_08"
    t.string "string_ri_09"
    t.string "string_ri_10"
    t.string "string_ri_11"
    t.string "string_ri_12"
    t.string "string_ri_13"
    t.string "string_ri_14"
    t.string "string_ri_15"
    t.string "string_ri_16"
    t.string "string_ri_17"
    t.string "string_ri_18"
    t.string "string_ri_19"
    t.string "string_ri_20"
    t.string "string_ri_21"
    t.string "string_ri_22"
    t.string "string_ri_23"
    t.string "string_ri_24"
    t.string "string_ri_25"
    t.string "string_ri_26"
    t.string "string_ri_27"
    t.string "string_ri_28"
    t.string "string_ri_29"
    t.string "string_ri_30"
    t.string "string_ri_31"
    t.string "string_ri_32"
    t.string "string_ri_33"
    t.string "string_ri_34"
    t.string "string_ri_35"
    t.string "string_ri_36"
    t.string "string_ri_37"
    t.string "string_ri_38"
    t.string "string_ri_39"
    t.string "string_ri_40"
    t.string "string_ri_41"
    t.string "string_ri_42"
    t.string "string_ri_43"
    t.string "string_ri_44"
    t.string "string_ri_45"
    t.string "string_ri_46"
    t.string "string_ri_47"
    t.string "string_ri_48"
    t.string "string_ri_49"
    t.string "string_ri_50"
    t.text "text_ri_01", collation: "utf8mb4_bin"
    t.text "text_ri_02", collation: "utf8mb4_bin"
    t.text "text_ri_03", collation: "utf8mb4_bin"
    t.text "text_ri_04", collation: "utf8mb4_bin"
    t.text "text_ri_05", collation: "utf8mb4_bin"
    t.text "text_ri_06", collation: "utf8mb4_bin"
    t.text "text_ri_07", collation: "utf8mb4_bin"
    t.text "text_ri_08", collation: "utf8mb4_bin"
    t.text "text_ri_09", collation: "utf8mb4_bin"
    t.text "text_ri_10", collation: "utf8mb4_bin"
    t.integer "integer_ri_01"
    t.integer "integer_ri_02"
    t.integer "integer_ri_03"
    t.integer "integer_ri_04"
    t.integer "integer_ri_05"
    t.integer "integer_ri_06"
    t.integer "integer_ri_07"
    t.integer "integer_ri_08"
    t.integer "integer_ri_09"
    t.integer "integer_ri_10"
    t.bigint "bigint_ri_01"
    t.bigint "bigint_ri_02"
    t.bigint "bigint_ri_03"
    t.bigint "bigint_ri_04"
    t.bigint "bigint_ri_05"
    t.bigint "bigint_ri_06"
    t.bigint "bigint_ri_07"
    t.bigint "bigint_ri_08"
    t.bigint "bigint_ri_09"
    t.bigint "bigint_ri_10"
    t.decimal "decimal_ri_01", precision: 10, scale: 2
    t.decimal "decimal_ri_02", precision: 10, scale: 2
    t.decimal "decimal_ri_03", precision: 10, scale: 2
    t.decimal "decimal_ri_04", precision: 10, scale: 2
    t.decimal "decimal_ri_05", precision: 10, scale: 2
    t.decimal "decimal_ri_06", precision: 10, scale: 2
    t.decimal "decimal_ri_07", precision: 10, scale: 2
    t.decimal "decimal_ri_08", precision: 10, scale: 2
    t.decimal "decimal_ri_09", precision: 10, scale: 2
    t.decimal "decimal_ri_10", precision: 10, scale: 2
    t.datetime "datetime_ri_01"
    t.datetime "datetime_ri_02"
    t.datetime "datetime_ri_03"
    t.datetime "datetime_ri_04"
    t.datetime "datetime_ri_05"
    t.datetime "datetime_ri_06"
    t.datetime "datetime_ri_07"
    t.datetime "datetime_ri_08"
    t.datetime "datetime_ri_09"
    t.datetime "datetime_ri_10"
    t.boolean "boolean_ri_01", default: false
    t.boolean "boolean_ri_02", default: false
    t.boolean "boolean_ri_03", default: false
    t.boolean "boolean_ri_04", default: false
    t.boolean "boolean_ri_05", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.boolean "boolean_ri_06", default: false
    t.boolean "boolean_ri_07", default: false
    t.boolean "boolean_ri_08", default: false
    t.boolean "boolean_ri_09", default: false
    t.boolean "boolean_ri_10", default: false
    t.boolean "boolean_ri_11", default: false
    t.boolean "boolean_ri_12", default: false
    t.boolean "boolean_ri_13", default: false
    t.boolean "boolean_ri_14", default: false
    t.boolean "boolean_ri_15", default: false
    t.boolean "boolean_ri_16", default: false
    t.boolean "boolean_ri_17", default: false
    t.boolean "boolean_ri_18", default: false
    t.boolean "boolean_ri_19", default: false
    t.boolean "boolean_ri_20", default: false
    t.boolean "boolean_ri_21", default: false
    t.boolean "boolean_ri_22", default: false
    t.boolean "boolean_ri_23", default: false
    t.boolean "boolean_ri_24", default: false
    t.boolean "boolean_ri_25", default: false
    t.index ["account_id", "requested_item_id"], name: "index_catalog_requested_item_values_on_account_item", unique: true
  end

  create_table "catalog_requested_items", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "service_request_id"
    t.bigint "item_id"
    t.bigint "account_id", null: false
    t.boolean "is_parent"
    t.integer "stage"
    t.integer "quantity", default: 1
    t.datetime "created_at"
    t.datetime "updated_at"
    t.string "remarks"
    t.datetime "from_date"
    t.datetime "to_date"
    t.bigint "location_id"
    t.integer "item_type", limit: 1, default: 1
    t.string "checklist_id"
    t.integer "checklist_status", limit: 1, default: 0
    t.index ["account_id", "service_request_id"], name: "index_catalog_requested_items_on_account_service_request"
    t.index ["item_id", "account_id"], name: "index_catalog_requested_items_on_item_and_account"
    t.index %w(account_id item_id created_at), name: 'index_catalog_requested_items_acc_id_item_id_created_at'
  end

  create_table "chatbot_settings", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "portal_id"
    t.string "bot_name"
    t.string "greeting_msg"
    t.text "config_data"
    t.string "bot_hash"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "rts_account_id"
    t.string "rts_key"
    t.index %w[account_id portal_id], name: "index_chatbot_settings_on_account_id_and_portal_id"
  end

  create_table "cloud_services", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.string "name"
    t.integer "service_type", limit: 1
    t.text "options"
    t.datetime "last_audit_time"
    t.integer "status_code"
    t.boolean "disabled", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "service_type", "name"], name: "index_cloud_services_on_account_id_service_type_and_name", length: { name: 80 }
  end

  create_table "cmdb_application_categories", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "name"], name: "index_cmdb_app_categories_on_account_id_name", unique: true, length: { name: 150 }
  end

  create_table "cmdb_application_field_data", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "application_id", null: false
    t.bigint "application_form_id", null: false
    t.bigint "account_id", null: false
    t.decimal "cf_decimal01", precision: 10, scale: 2
    t.decimal "cf_decimal02", precision: 10, scale: 2
    t.decimal "cf_decimal03", precision: 10, scale: 2
    t.decimal "cf_decimal04", precision: 10, scale: 2
    t.decimal "cf_decimal05", precision: 10, scale: 2
    t.decimal "cf_decimal06", precision: 10, scale: 2
    t.decimal "cf_decimal07", precision: 10, scale: 2
    t.decimal "cf_decimal08", precision: 10, scale: 2
    t.decimal "cf_decimal09", precision: 10, scale: 2
    t.decimal "cf_decimal10", precision: 10, scale: 2
    t.bigint "cf_bigint01"
    t.bigint "cf_bigint02"
    t.bigint "cf_bigint03"
    t.bigint "cf_bigint04"
    t.bigint "cf_bigint05"
    t.bigint "cf_bigint06"
    t.bigint "cf_bigint07"
    t.bigint "cf_bigint08"
    t.bigint "cf_bigint09"
    t.bigint "cf_bigint10"
    t.bigint "cf_bigint11"
    t.bigint "cf_bigint12"
    t.bigint "cf_bigint13"
    t.bigint "cf_bigint14"
    t.bigint "cf_bigint15"
    t.bigint "cf_bigint16"
    t.bigint "cf_bigint17"
    t.bigint "cf_bigint18"
    t.bigint "cf_bigint19"
    t.bigint "cf_bigint20"
    t.integer "cf_number01"
    t.integer "cf_number02"
    t.integer "cf_number03"
    t.integer "cf_number04"
    t.integer "cf_number05"
    t.integer "cf_number06"
    t.integer "cf_number07"
    t.integer "cf_number08"
    t.integer "cf_number09"
    t.integer "cf_number10"
    t.integer "cf_number11"
    t.integer "cf_number12"
    t.integer "cf_number13"
    t.integer "cf_number14"
    t.integer "cf_number15"
    t.integer "cf_number16"
    t.integer "cf_number17"
    t.integer "cf_number18"
    t.integer "cf_number19"
    t.integer "cf_number20"
    t.datetime "cf_date01"
    t.datetime "cf_date02"
    t.datetime "cf_date03"
    t.datetime "cf_date04"
    t.datetime "cf_date05"
    t.datetime "cf_date06"
    t.datetime "cf_date07"
    t.datetime "cf_date08"
    t.datetime "cf_date09"
    t.datetime "cf_date10"
    t.boolean "cf_boolean01", default: false
    t.boolean "cf_boolean02", default: false
    t.boolean "cf_boolean03", default: false
    t.boolean "cf_boolean04", default: false
    t.boolean "cf_boolean05", default: false
    t.boolean "cf_boolean06", default: false
    t.boolean "cf_boolean07", default: false
    t.boolean "cf_boolean08", default: false
    t.boolean "cf_boolean09", default: false
    t.boolean "cf_boolean10", default: false
    t.index ["account_id", "application_id"], name: "index_cmdb_app_field_data_on_account_id_and_app_id"
  end

  create_table "cmdb_application_insights", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "application_id", null: false
    t.integer "type_id", limit: 1, null: false
    t.boolean "reviewed", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "type_id"], name: "index_cmdb_application_insights_on_account_id_and_type_id"
  end

  create_table "cmdb_application_installations", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false
    t.bigint "application_id", null: false
    t.bigint "config_item_id", null: false
    t.string "application_version"
    t.datetime "installed_date"
    t.string "installation_path"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "source", limit: 1, default: 2, null: false
    t.datetime "first_used"
    t.datetime "last_used"
    t.bigint "usage_data", default: 0, null: false
    t.date "last_discovery_date"
    t.index ["account_id", "application_id"], name: "index_cmdb_app_installations_on_account_id_application_id"
    t.index ["account_id", "config_item_id", "application_id"], name: "index_cmdb_app_installations_on_acc_id_item_id_and_app_id", unique: true
    t.index %w(account_id application_id created_at), name: "idx_account_id_app_id_created_at", order: { created_at: :desc }
  end

  create_table "cmdb_application_text_field_data", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "application_id", null: false
    t.bigint "application_form_id", null: false
    t.bigint "account_id", null: false
    t.binary "blob", limit: 16777215
    t.index ["account_id", "application_id"], name: "index_cmdb_app_text_field_data_on_account_id_and_app_id"
  end

  create_table "cmdb_application_user_additional_data", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false
    t.bigint "application_user_id", null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.json "data"
    t.string "df_string_01"
    t.string "df_string_02"
    t.string "df_string_03"
    t.string "df_string_04"
    t.string "df_string_05"
    t.string "df_string_06"
    t.string "df_string_07"
    t.string "df_string_08"
    t.string "df_string_09"
    t.string "df_string_10"
    t.string "df_string_11"
    t.string "df_string_12"
    t.string "df_string_13"
    t.string "df_string_14"
    t.string "df_string_15"
    t.string "df_string_16"
    t.string "df_string_17"
    t.string "df_string_18"
    t.string "df_string_19"
    t.string "df_string_20"
    t.integer "df_integer_01"
    t.integer "df_integer_02"
    t.integer "df_integer_03"
    t.integer "df_integer_04"
    t.integer "df_integer_05"
    t.integer "df_integer_06"
    t.integer "df_integer_07"
    t.integer "df_integer_08"
    t.integer "df_integer_09"
    t.integer "df_integer_10"
    t.integer "df_integer_11"
    t.integer "df_integer_12"
    t.integer "df_integer_13"
    t.integer "df_integer_14"
    t.integer "df_integer_15"
    t.integer "df_integer_16"
    t.integer "df_integer_17"
    t.integer "df_integer_18"
    t.integer "df_integer_19"
    t.integer "df_integer_20"
    t.bigint "df_bigint_01"
    t.bigint "df_bigint_02"
    t.bigint "df_bigint_03"
    t.bigint "df_bigint_04"
    t.bigint "df_bigint_05"
    t.bigint "df_bigint_06"
    t.bigint "df_bigint_07"
    t.bigint "df_bigint_08"
    t.bigint "df_bigint_09"
    t.bigint "df_bigint_10"
    t.json "df_string_array_01"
    t.json "df_string_array_02"
    t.json "df_string_array_03"
    t.json "df_string_array_04"
    t.json "df_string_array_05"
    t.index ["account_id", "application_user_id"], name: "index_on_account_id_and_application_user_id", unique: true
  end

  create_table "cmdb_application_users", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false
    t.bigint "application_id", null: false
    t.bigint "user_id", null: false
    t.bigint "contract_id"
    t.datetime "allocated_date"
    t.datetime "first_used"
    t.datetime "last_used"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "usage_data", default: 0, null: false
    t.date "last_discovery_date"
    t.boolean "staleness", default: false, null: false
    t.bigint "wf_event_id"
    t.index ["account_id", "application_id", "user_id"], name: "index_cmdb_application_users_on_account_id_app_id_user_id", unique: true
    t.index %w[wf_event_id account_id], name: "index_cmdb_application_users_on_account_id_and_wf_event_id"
  end

  create_table "cmdb_applications", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false
    t.string "name"
    t.bigint "manufacturer_id"
    t.integer "status_id", limit: 1
    t.bigint "category_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.mediumtext "additional_data"
    t.integer "application_type", limit: 1, default: 1, null: false
    t.bigint "user_id"
    t.boolean "deleted", default: false
    t.bigint "directory_ref_id"
    t.bigint "created_by"
    t.string "instance_identifier", default: "", null: false
    t.date "last_users_discovery_date"
    t.boolean "insights_enabled", default: true, null: false
    t.integer "minimum_usage_threshold", limit: 1, default: 30, null: false
    t.string "alias_name"
    t.string "config_id", default: "", null: false
    t.string "config_name", default: "", null: false
    t.integer "author_type", limit: 1, default: 0, null: false
    t.date "last_installations_discovery_date"
    t.boolean "is_synced_to_central", default: true, null: false
    t.integer "workspace_id", default: 2
    t.decimal "contract_value", precision: 12, scale: 2
    t.integer "users_count", default: 0
    t.integer "installations_count", default: 0
    t.boolean "allow_status_change", default: true, null: false
    t.string "device42_id"
    t.index ["account_id", "alias_name"], name: "index_cmdb_applications_on_account_id_alias_name", length: { alias_name: 150 }
    t.index ["account_id", "deleted"], name: "index_cmdb_application_on_account_id_and_deleted"
    t.index ["account_id", "directory_ref_id"], name: "index_cmdb_applications_on_account_id_directory_ref_id"
    t.index %w(account_id device42_id), name: 'index_cmdb_applications_on_account_id_and_device42_id', unique: true
    t.index ["account_id", "name", "instance_identifier", "config_id", "author_type"], name: "index_cmdb_applications_on_accid_name_instid_confid_authortype", unique: true, length: { name: 150, instance_identifier: 150, config_id: 150 }
    t.index ["account_id", "status_id"], name: "index_cmdb_applications_on_account_id_status_id"
    t.index ["account_id", "workspace_id"], name: "index_cmdb_applications_on_account_workspace"
    t.index ["account_id", "created_at"], name: "index_cmdb_applications_on_account_id_created_at"
  end

  create_table "cmdb_blacklisted_software", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.text "software_data_set", limit: 16777215
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id"], name: "index_on_account_id", unique: true
  end

  create_table "cmdb_ci_level_0_fields", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "config_item_id"
    t.bigint "account_id", null: false
    t.string "string_ci_01"
    t.string "string_ci_02"
    t.string "string_ci_03"
    t.string "string_ci_04"
    t.string "string_ci_05"
    t.string "string_ci_06"
    t.string "string_ci_07"
    t.string "string_ci_08"
    t.string "string_ci_09"
    t.string "string_ci_10"
    t.string "string_ci_11"
    t.string "string_ci_12"
    t.string "string_ci_13"
    t.string "string_ci_14"
    t.string "string_ci_15"
    t.string "string_ci_16"
    t.string "string_ci_17"
    t.string "string_ci_18"
    t.string "string_ci_19"
    t.string "string_ci_20"
    t.string "string_ci_21"
    t.string "string_ci_22"
    t.string "string_ci_23"
    t.string "string_ci_24"
    t.string "string_ci_25"
    t.string "string_ci_26"
    t.string "string_ci_27"
    t.string "string_ci_28"
    t.string "string_ci_29"
    t.string "string_ci_30"
    t.string "string_ci_31"
    t.string "string_ci_32"
    t.string "string_ci_33"
    t.string "string_ci_34"
    t.string "string_ci_35"
    t.string "string_ci_36"
    t.string "string_ci_37"
    t.string "string_ci_38"
    t.string "string_ci_39"
    t.string "string_ci_40"
    t.string "string_ci_41"
    t.string "string_ci_42"
    t.string "string_ci_43"
    t.string "string_ci_44"
    t.string "string_ci_45"
    t.string "string_ci_46"
    t.string "string_ci_47"
    t.string "string_ci_48"
    t.string "string_ci_49"
    t.string "string_ci_50"
    t.text "text_ci_01"
    t.text "text_ci_02"
    t.text "text_ci_03"
    t.text "text_ci_04"
    t.text "text_ci_05"
    t.text "text_ci_06"
    t.text "text_ci_07"
    t.text "text_ci_08"
    t.text "text_ci_09"
    t.text "text_ci_10"
    t.integer "integer_ci_01"
    t.integer "integer_ci_02"
    t.integer "integer_ci_03"
    t.integer "integer_ci_04"
    t.integer "integer_ci_05"
    t.bigint "bigint_ci_01"
    t.bigint "bigint_ci_02"
    t.bigint "bigint_ci_03"
    t.bigint "bigint_ci_04"
    t.bigint "bigint_ci_05"
    t.bigint "bigint_ci_06"
    t.bigint "bigint_ci_07"
    t.bigint "bigint_ci_08"
    t.bigint "bigint_ci_09"
    t.bigint "bigint_ci_10"
    t.decimal "decimal_ci_01", precision: 10, scale: 2
    t.decimal "decimal_ci_02", precision: 10, scale: 2
    t.decimal "decimal_ci_03", precision: 10, scale: 2
    t.decimal "decimal_ci_04", precision: 10, scale: 2
    t.decimal "decimal_ci_05", precision: 10, scale: 2
    t.decimal "decimal_ci_06", precision: 10, scale: 2
    t.decimal "decimal_ci_07", precision: 10, scale: 2
    t.decimal "decimal_ci_08", precision: 10, scale: 2
    t.decimal "decimal_ci_09", precision: 10, scale: 2
    t.decimal "decimal_ci_10", precision: 10, scale: 2
    t.datetime "datetime_ci_01"
    t.datetime "datetime_ci_02"
    t.datetime "datetime_ci_03"
    t.datetime "datetime_ci_04"
    t.datetime "datetime_ci_05"
    t.datetime "datetime_ci_06"
    t.datetime "datetime_ci_07"
    t.datetime "datetime_ci_08"
    t.datetime "datetime_ci_09"
    t.datetime "datetime_ci_10"
    t.boolean "boolean_ci_01", default: false
    t.boolean "boolean_ci_02", default: false
    t.boolean "boolean_ci_03", default: false
    t.boolean "boolean_ci_04", default: false
    t.boolean "boolean_ci_05", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "ci_type_id"
    t.bigint "roots_ref_id"
    t.string 'string_ci_51'
    t.string 'string_ci_52'
    t.string 'string_ci_53'
    t.string 'string_ci_54'
    t.string 'string_ci_55'
    t.bigint 'lf_bigint_ci_01'
    t.bigint 'lf_bigint_ci_02'
    t.bigint 'lf_bigint_ci_03'
    t.bigint 'lf_bigint_ci_04'
    t.bigint 'lf_bigint_ci_05'
    t.bigint 'lf_bigint_ci_06'
    t.bigint 'lf_bigint_ci_07'
    t.index ["bigint_ci_03", "account_id"], name: "index_level_0_fields_on_bigint_ci_03"
    t.index ["config_item_id", "account_id"], name: "index_cmdb_ci_level_0_fields_on_ci_id_account_id", unique: true
    t.index ["string_ci_02", "account_id"], name: "index_level_0_fields_on_string_ci_02"
    t.index %w[account_id roots_ref_id string_ci_02], name: "index_level_0_fields_on_account_id_roots_ref_id_string_ci_02"
  end

  create_table "cmdb_ci_level_1_fields", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "config_item_id"
    t.bigint "account_id", null: false
    t.string "string_ci_01"
    t.string "string_ci_02"
    t.string "string_ci_03"
    t.string "string_ci_04"
    t.string "string_ci_05"
    t.string "string_ci_06"
    t.string "string_ci_07"
    t.string "string_ci_08"
    t.string "string_ci_09"
    t.string "string_ci_10"
    t.string "string_ci_11"
    t.string "string_ci_12"
    t.string "string_ci_13"
    t.string "string_ci_14"
    t.string "string_ci_15"
    t.string "string_ci_16"
    t.string "string_ci_17"
    t.string "string_ci_18"
    t.string "string_ci_19"
    t.string "string_ci_20"
    t.string "string_ci_21"
    t.string "string_ci_22"
    t.string "string_ci_23"
    t.string "string_ci_24"
    t.string "string_ci_25"
    t.string "string_ci_26"
    t.string "string_ci_27"
    t.string "string_ci_28"
    t.string "string_ci_29"
    t.string "string_ci_30"
    t.string "string_ci_31"
    t.string "string_ci_32"
    t.string "string_ci_33"
    t.string "string_ci_34"
    t.string "string_ci_35"
    t.string "string_ci_36"
    t.string "string_ci_37"
    t.string "string_ci_38"
    t.string "string_ci_39"
    t.string "string_ci_40"
    t.string "string_ci_41"
    t.string "string_ci_42"
    t.string "string_ci_43"
    t.string "string_ci_44"
    t.string "string_ci_45"
    t.string "string_ci_46"
    t.string "string_ci_47"
    t.string "string_ci_48"
    t.string "string_ci_49"
    t.string "string_ci_50"
    t.text "text_ci_01"
    t.text "text_ci_02"
    t.text "text_ci_03"
    t.text "text_ci_04"
    t.text "text_ci_05"
    t.text "text_ci_06"
    t.text "text_ci_07"
    t.text "text_ci_08"
    t.text "text_ci_09"
    t.text "text_ci_10"
    t.integer "integer_ci_01"
    t.integer "integer_ci_02"
    t.integer "integer_ci_03"
    t.integer "integer_ci_04"
    t.integer "integer_ci_05"
    t.bigint "bigint_ci_01"
    t.bigint "bigint_ci_02"
    t.bigint "bigint_ci_03"
    t.bigint "bigint_ci_04"
    t.bigint "bigint_ci_05"
    t.bigint "bigint_ci_06"
    t.bigint "bigint_ci_07"
    t.bigint "bigint_ci_08"
    t.bigint "bigint_ci_09"
    t.bigint "bigint_ci_10"
    t.decimal "decimal_ci_01", precision: 10, scale: 2
    t.decimal "decimal_ci_02", precision: 10, scale: 2
    t.decimal "decimal_ci_03", precision: 10, scale: 2
    t.decimal "decimal_ci_04", precision: 10, scale: 2
    t.decimal "decimal_ci_05", precision: 10, scale: 2
    t.decimal "decimal_ci_06", precision: 10, scale: 2
    t.decimal "decimal_ci_07", precision: 10, scale: 2
    t.decimal "decimal_ci_08", precision: 10, scale: 2
    t.decimal "decimal_ci_09", precision: 10, scale: 2
    t.decimal "decimal_ci_10", precision: 10, scale: 2
    t.datetime "datetime_ci_01"
    t.datetime "datetime_ci_02"
    t.datetime "datetime_ci_03"
    t.datetime "datetime_ci_04"
    t.datetime "datetime_ci_05"
    t.datetime "datetime_ci_06"
    t.datetime "datetime_ci_07"
    t.datetime "datetime_ci_08"
    t.datetime "datetime_ci_09"
    t.datetime "datetime_ci_10"
    t.boolean "boolean_ci_01", default: false
    t.boolean "boolean_ci_02", default: false
    t.boolean "boolean_ci_03", default: false
    t.boolean "boolean_ci_04", default: false
    t.boolean "boolean_ci_05", default: false
    t.bigint "ref_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.string 'string_ci_51'
    t.string 'string_ci_52'
    t.string 'string_ci_53'
    t.string 'string_ci_54'
    t.string 'string_ci_55'
    t.string 'string_ci_56'
    t.bigint 'lf_bigint_ci_01'
    t.bigint 'lf_bigint_ci_02'
    t.bigint 'lf_bigint_ci_03'
    t.bigint 'lf_bigint_ci_04'
    t.bigint 'lf_bigint_ci_05'
    t.bigint 'lf_bigint_ci_06'
    t.bigint 'lf_bigint_ci_07'
    t.index ["account_id", "string_ci_50", "ref_id"], name: "index_cmdb_ci_level_1_fields_on_account_id_string_ci_50_ref_id", unique: true
    t.index ["account_id", "string_ci_50"], name: "index_cmdb_ci_level_1_fields_on_account_id_string_ci_50"
    t.index ["config_item_id", "account_id"], name: "index_cmdb_ci_level_1_fields_on_ci_id_account_id", unique: true
    t.index  %w(string_ci_51 account_id), name: "index_cmdb_ci_level_1_fields_on_string_ci_51_account_id", unique: true
  end

  create_table "cmdb_ci_level_2_fields", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "config_item_id"
    t.bigint "account_id", null: false
    t.string "string_ci_01"
    t.string "string_ci_02"
    t.string "string_ci_03"
    t.string "string_ci_04"
    t.string "string_ci_05"
    t.string "string_ci_06"
    t.string "string_ci_07"
    t.string "string_ci_08"
    t.string "string_ci_09"
    t.string "string_ci_10"
    t.string "string_ci_11"
    t.string "string_ci_12"
    t.string "string_ci_13"
    t.string "string_ci_14"
    t.string "string_ci_15"
    t.string "string_ci_16"
    t.string "string_ci_17"
    t.string "string_ci_18"
    t.string "string_ci_19"
    t.string "string_ci_20"
    t.string "string_ci_21"
    t.string "string_ci_22"
    t.string "string_ci_23"
    t.string "string_ci_24"
    t.string "string_ci_25"
    t.string "string_ci_26"
    t.string "string_ci_27"
    t.string "string_ci_28"
    t.string "string_ci_29"
    t.string "string_ci_30"
    t.string "string_ci_31"
    t.string "string_ci_32"
    t.string "string_ci_33"
    t.string "string_ci_34"
    t.string "string_ci_35"
    t.string "string_ci_36"
    t.string "string_ci_37"
    t.string "string_ci_38"
    t.string "string_ci_39"
    t.string "string_ci_40"
    t.string "string_ci_41"
    t.string "string_ci_42"
    t.string "string_ci_43"
    t.string "string_ci_44"
    t.string "string_ci_45"
    t.string "string_ci_46"
    t.string "string_ci_47"
    t.string "string_ci_48"
    t.string "string_ci_49"
    t.string "string_ci_50"
    t.text "text_ci_01"
    t.text "text_ci_02"
    t.text "text_ci_03"
    t.text "text_ci_04"
    t.text "text_ci_05"
    t.text "text_ci_06"
    t.text "text_ci_07"
    t.text "text_ci_08"
    t.text "text_ci_09"
    t.text "text_ci_10"
    t.integer "integer_ci_01"
    t.integer "integer_ci_02"
    t.integer "integer_ci_03"
    t.integer "integer_ci_04"
    t.integer "integer_ci_05"
    t.bigint "bigint_ci_01"
    t.bigint "bigint_ci_02"
    t.bigint "bigint_ci_03"
    t.bigint "bigint_ci_04"
    t.bigint "bigint_ci_05"
    t.bigint "bigint_ci_06"
    t.bigint "bigint_ci_07"
    t.bigint "bigint_ci_08"
    t.bigint "bigint_ci_09"
    t.bigint "bigint_ci_10"
    t.decimal "decimal_ci_01", precision: 10, scale: 2
    t.decimal "decimal_ci_02", precision: 10, scale: 2
    t.decimal "decimal_ci_03", precision: 10, scale: 2
    t.decimal "decimal_ci_04", precision: 10, scale: 2
    t.decimal "decimal_ci_05", precision: 10, scale: 2
    t.decimal "decimal_ci_06", precision: 10, scale: 2
    t.decimal "decimal_ci_07", precision: 10, scale: 2
    t.decimal "decimal_ci_08", precision: 10, scale: 2
    t.decimal "decimal_ci_09", precision: 10, scale: 2
    t.decimal "decimal_ci_10", precision: 10, scale: 2
    t.datetime "datetime_ci_01"
    t.datetime "datetime_ci_02"
    t.datetime "datetime_ci_03"
    t.datetime "datetime_ci_04"
    t.datetime "datetime_ci_05"
    t.datetime "datetime_ci_06"
    t.datetime "datetime_ci_07"
    t.datetime "datetime_ci_08"
    t.datetime "datetime_ci_09"
    t.datetime "datetime_ci_10"
    t.boolean "boolean_ci_01", default: false
    t.boolean "boolean_ci_02", default: false
    t.boolean "boolean_ci_03", default: false
    t.boolean "boolean_ci_04", default: false
    t.boolean "boolean_ci_05", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint 'lf_bigint_ci_01'
    t.bigint 'lf_bigint_ci_02'
    t.bigint 'lf_bigint_ci_03'
    t.bigint 'lf_bigint_ci_04'
    t.bigint 'lf_bigint_ci_05'
    t.bigint 'lf_bigint_ci_06'
    t.bigint 'lf_bigint_ci_07'
    t.index ["account_id", "string_ci_01"], name: "index_cmdb_ci_level_2_fields_on_account_id_string_ci_01"
    t.index ["config_item_id", "account_id"], name: "index_cmdb_ci_level_2_fields_on_ci_id_account_id", unique: true
  end

  create_table "cmdb_ci_level_3_fields", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "config_item_id"
    t.bigint "account_id", null: false
    t.string "string_ci_01"
    t.string "string_ci_02"
    t.string "string_ci_03"
    t.string "string_ci_04"
    t.string "string_ci_05"
    t.string "string_ci_06"
    t.string "string_ci_07"
    t.string "string_ci_08"
    t.string "string_ci_09"
    t.string "string_ci_10"
    t.string "string_ci_11"
    t.string "string_ci_12"
    t.string "string_ci_13"
    t.string "string_ci_14"
    t.string "string_ci_15"
    t.string "string_ci_16"
    t.string "string_ci_17"
    t.string "string_ci_18"
    t.string "string_ci_19"
    t.string "string_ci_20"
    t.string "string_ci_21"
    t.string "string_ci_22"
    t.string "string_ci_23"
    t.string "string_ci_24"
    t.string "string_ci_25"
    t.string "string_ci_26"
    t.string "string_ci_27"
    t.string "string_ci_28"
    t.string "string_ci_29"
    t.string "string_ci_30"
    t.string "string_ci_31"
    t.string "string_ci_32"
    t.string "string_ci_33"
    t.string "string_ci_34"
    t.string "string_ci_35"
    t.string "string_ci_36"
    t.string "string_ci_37"
    t.string "string_ci_38"
    t.string "string_ci_39"
    t.string "string_ci_40"
    t.string "string_ci_41"
    t.string "string_ci_42"
    t.string "string_ci_43"
    t.string "string_ci_44"
    t.string "string_ci_45"
    t.string "string_ci_46"
    t.string "string_ci_47"
    t.string "string_ci_48"
    t.string "string_ci_49"
    t.string "string_ci_50"
    t.text "text_ci_01"
    t.text "text_ci_02"
    t.text "text_ci_03"
    t.text "text_ci_04"
    t.text "text_ci_05"
    t.text "text_ci_06"
    t.text "text_ci_07"
    t.text "text_ci_08"
    t.text "text_ci_09"
    t.text "text_ci_10"
    t.integer "integer_ci_01"
    t.integer "integer_ci_02"
    t.integer "integer_ci_03"
    t.integer "integer_ci_04"
    t.integer "integer_ci_05"
    t.bigint "bigint_ci_01"
    t.bigint "bigint_ci_02"
    t.bigint "bigint_ci_03"
    t.bigint "bigint_ci_04"
    t.bigint "bigint_ci_05"
    t.bigint "bigint_ci_06"
    t.bigint "bigint_ci_07"
    t.bigint "bigint_ci_08"
    t.bigint "bigint_ci_09"
    t.bigint "bigint_ci_10"
    t.decimal "decimal_ci_01", precision: 10, scale: 2
    t.decimal "decimal_ci_02", precision: 10, scale: 2
    t.decimal "decimal_ci_03", precision: 10, scale: 2
    t.decimal "decimal_ci_04", precision: 10, scale: 2
    t.decimal "decimal_ci_05", precision: 10, scale: 2
    t.decimal "decimal_ci_06", precision: 10, scale: 2
    t.decimal "decimal_ci_07", precision: 10, scale: 2
    t.decimal "decimal_ci_08", precision: 10, scale: 2
    t.decimal "decimal_ci_09", precision: 10, scale: 2
    t.decimal "decimal_ci_10", precision: 10, scale: 2
    t.datetime "datetime_ci_01"
    t.datetime "datetime_ci_02"
    t.datetime "datetime_ci_03"
    t.datetime "datetime_ci_04"
    t.datetime "datetime_ci_05"
    t.datetime "datetime_ci_06"
    t.datetime "datetime_ci_07"
    t.datetime "datetime_ci_08"
    t.datetime "datetime_ci_09"
    t.datetime "datetime_ci_10"
    t.boolean "boolean_ci_01", default: false
    t.boolean "boolean_ci_02", default: false
    t.boolean "boolean_ci_03", default: false
    t.boolean "boolean_ci_04", default: false
    t.boolean "boolean_ci_05", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint 'lf_bigint_ci_01'
    t.bigint 'lf_bigint_ci_02'
    t.bigint 'lf_bigint_ci_03'
    t.bigint 'lf_bigint_ci_04'
    t.bigint 'lf_bigint_ci_05'
    t.bigint 'lf_bigint_ci_06'
    t.bigint 'lf_bigint_ci_07'
    t.index ["account_id"], name: "index_cmdb_ci_level_3_fields_on_account_id"
    t.index ["config_item_id", "account_id"], name: "index_cmdb_ci_level_3_fields_on_ci_id_account_id", unique: true
  end

  create_table "cmdb_ci_level_4_fields", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "config_item_id"
    t.bigint "account_id", null: false
    t.string "string_ci_01"
    t.string "string_ci_02"
    t.string "string_ci_03"
    t.string "string_ci_04"
    t.string "string_ci_05"
    t.string "string_ci_06"
    t.string "string_ci_07"
    t.string "string_ci_08"
    t.string "string_ci_09"
    t.string "string_ci_10"
    t.string "string_ci_11"
    t.string "string_ci_12"
    t.string "string_ci_13"
    t.string "string_ci_14"
    t.string "string_ci_15"
    t.string "string_ci_16"
    t.string "string_ci_17"
    t.string "string_ci_18"
    t.string "string_ci_19"
    t.string "string_ci_20"
    t.string "string_ci_21"
    t.string "string_ci_22"
    t.string "string_ci_23"
    t.string "string_ci_24"
    t.string "string_ci_25"
    t.string "string_ci_26"
    t.string "string_ci_27"
    t.string "string_ci_28"
    t.string "string_ci_29"
    t.string "string_ci_30"
    t.string "string_ci_31"
    t.string "string_ci_32"
    t.string "string_ci_33"
    t.string "string_ci_34"
    t.string "string_ci_35"
    t.string "string_ci_36"
    t.string "string_ci_37"
    t.string "string_ci_38"
    t.string "string_ci_39"
    t.string "string_ci_40"
    t.string "string_ci_41"
    t.string "string_ci_42"
    t.string "string_ci_43"
    t.string "string_ci_44"
    t.string "string_ci_45"
    t.string "string_ci_46"
    t.string "string_ci_47"
    t.string "string_ci_48"
    t.string "string_ci_49"
    t.string "string_ci_50"
    t.text "text_ci_01"
    t.text "text_ci_02"
    t.text "text_ci_03"
    t.text "text_ci_04"
    t.text "text_ci_05"
    t.text "text_ci_06"
    t.text "text_ci_07"
    t.text "text_ci_08"
    t.text "text_ci_09"
    t.text "text_ci_10"
    t.integer "integer_ci_01"
    t.integer "integer_ci_02"
    t.integer "integer_ci_03"
    t.integer "integer_ci_04"
    t.integer "integer_ci_05"
    t.bigint "bigint_ci_01"
    t.bigint "bigint_ci_02"
    t.bigint "bigint_ci_03"
    t.bigint "bigint_ci_04"
    t.bigint "bigint_ci_05"
    t.bigint "bigint_ci_06"
    t.bigint "bigint_ci_07"
    t.bigint "bigint_ci_08"
    t.bigint "bigint_ci_09"
    t.bigint "bigint_ci_10"
    t.decimal "decimal_ci_01", precision: 10, scale: 2
    t.decimal "decimal_ci_02", precision: 10, scale: 2
    t.decimal "decimal_ci_03", precision: 10, scale: 2
    t.decimal "decimal_ci_04", precision: 10, scale: 2
    t.decimal "decimal_ci_05", precision: 10, scale: 2
    t.decimal "decimal_ci_06", precision: 10, scale: 2
    t.decimal "decimal_ci_07", precision: 10, scale: 2
    t.decimal "decimal_ci_08", precision: 10, scale: 2
    t.decimal "decimal_ci_09", precision: 10, scale: 2
    t.decimal "decimal_ci_10", precision: 10, scale: 2
    t.datetime "datetime_ci_01"
    t.datetime "datetime_ci_02"
    t.datetime "datetime_ci_03"
    t.datetime "datetime_ci_04"
    t.datetime "datetime_ci_05"
    t.datetime "datetime_ci_06"
    t.datetime "datetime_ci_07"
    t.datetime "datetime_ci_08"
    t.datetime "datetime_ci_09"
    t.datetime "datetime_ci_10"
    t.boolean "boolean_ci_01", default: false
    t.boolean "boolean_ci_02", default: false
    t.boolean "boolean_ci_03", default: false
    t.boolean "boolean_ci_04", default: false
    t.boolean "boolean_ci_05", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint 'lf_bigint_ci_01'
    t.bigint 'lf_bigint_ci_02'
    t.bigint 'lf_bigint_ci_03'
    t.bigint 'lf_bigint_ci_04'
    t.bigint 'lf_bigint_ci_05'
    t.bigint 'lf_bigint_ci_06'
    t.bigint 'lf_bigint_ci_07'
    t.index ["account_id"], name: "index_cmdb_ci_level_4_fields_on_account_id"
    t.index ["config_item_id", "account_id"], name: "index_cmdb_ci_level_4_fields_on_ci_id_account_id", unique: true
  end

  create_table "cmdb_ci_relationships", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "relationship_id"
    t.bigint "account_id", null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "primary_id"
    t.string "primary_type"
    t.bigint "secondary_id"
    t.string "secondary_type"
    t.boolean "is_manual", default: true
    t.boolean "deleted", default: false
    t.string "sync_trace_id"
    t.index ["account_id", "primary_id", "primary_type"], name: "index_cmdb_ci_relationships_on_account_and_primary"
    t.index ["account_id", "secondary_id", "secondary_type"], name: "index_cmdb_ci_relationships_on_account_and_secondary"
    t.index %w(account_id deleted id), name: "idx_acc_id_del_id_desc", order: { id: :desc }
  end

  create_table "cmdb_ci_type_field_values", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "state_id"
    t.string "name"
    t.boolean "deleted", default: false
    t.boolean "is_default", default: false
    t.bigint "account_id"
    t.bigint "ci_type_field_id"
    t.integer "position"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.string "api_name", limit: 512
    t.bigint "created_by"
    t.bigint "updated_by"
    t.index ["account_id", "api_name"], name: "index_cmdb_ci_type_field_values_on_accid_apiname", unique: true
    t.index ["account_id", "ci_type_field_id", "state_id"], name: "index_cmdb_ci_type_field_values_on_account_ci_type_status"
    t.index ["account_id", "name", "ci_type_field_id"], name: "index_cmdb_ci_type_field_values_on_account_name_ci_type", unique: true
  end

  create_table "cmdb_ci_type_fields", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.string "label"
    t.text "description"
    t.boolean "active", default: true
    t.string "field_type"
    t.integer "position"
    t.boolean "required", default: false
    t.text "field_options"
    t.string "table_name"
    t.string "column_name"
    t.bigint "ci_type_id", default: 0
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.string "col_type"
    t.boolean "deleted", default: false
    t.boolean "is_unique", default: false, null: false
    t.string "api_name", limit: 512
    t.bigint "created_by"
    t.bigint "updated_by"
    t.index %w(account_id ci_type_id api_name), name: 'index_cmdb_ci_type_fields_on_accid_citype_apiname', unique: true
    t.index ["account_id", "field_type", "position"], name: "index_cmdb_ci_type_fields_on_account_id_field_type_and_position"
    t.index ["ci_type_id", "account_id", "name"], name: "index_cmdb_ci_type_fields_on_account_id_and_name", unique: true
  end

  create_table "cmdb_ci_types", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.string "description"
    t.bigint "parent_ci_type"
    t.boolean "is_default", default: false
    t.bigint "account_id"
    t.string "ancestry"
    t.integer "ancestry_depth", default: 0
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "ref_id"
    t.string "label"
    t.boolean "disabled", default: false
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.index ["account_id", "api_name"], name: "index_cmdb_ci_types_on_accid_apiname", unique: true
    t.index ["account_id", "name"], name: "index_cmdb_ci_types_on_account_id_and_name", unique: true
    t.index ["account_id", "ref_id"], name: "index_cmdb_ci_types_on_account_id_ref_id", unique: true
    t.index ["ancestry", "account_id"], name: "index_cmdb_ci_types_on_ancestry_and_account_id"
  end

  create_table "cmdb_components", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.integer "component_type"
    t.bigint "account_id", null: false
    t.text "data_set", limit: 16777215
    t.bigint "config_item_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "component_type"], name: "index_cmdb_components_on_account_id_component_type"
    t.index ["account_id", "config_item_id"], name: "index_cmdb_components_on_account_and_config_item"
  end

  create_table "cmdb_config_items", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.string "name"
    t.text "description"
    t.bigint "ci_type_id"
    t.integer "impact"
    t.bigint "account_id", null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "user_id"
    t.bigint "department_id"
    t.bigint "group_id"
    t.datetime "assigned_on"
    t.bigint "agent_id"
    t.bigint "author_id"
    t.string "author_type"
    t.boolean "deleted", default: false
    t.boolean "disabled", default: false
    t.bigint "display_id"
    t.boolean "trashed", default: false
    t.boolean "expiry_notified", default: false
    t.bigint "location_id"
    t.string "alias_name"
    t.bigint "roots_ref_id"
    t.bigint "depreciation_id"
    t.decimal "salvage", precision: 10, scale: 2
    t.integer "usage_type", limit: 1, default: 1
    t.string "asset_tag"
    t.bigint "wf_event_id"
    t.date "end_of_life"
    t.boolean "is_discovery_enabled", default: true
    t.integer "workspace_id", default: 2
    t.string "last_updated_source"
    t.bigint "last_updated_source_id"
    t.string "api_name", limit: 512
    t.string "identifier_hash", limit: 32
    t.bigint "created_by"
    t.bigint "updated_by"
    t.json "meta"
    t.string "device42_id"
    t.index %w(account_id workspace_id api_name), name: "index_cmdb_config_items_on_accid_workspace_apiname", unique: true
    t.index ["account_id", "asset_tag"], name: "index_cmdb_config_items_on_account_id_and_asset_tag", length: { asset_tag: 50 }
    t.index ["account_id", "ci_type_id", "name"], name: "index_cmdb_config_items_on_account_id_and_ci_type_id"
    t.index ["account_id", "deleted", "disabled"], name: "index_cmdb_config_items_on_account_id_deleted_and_disabled"
    t.index ["account_id", "display_id"], name: "index_cmdb_config_items_on_account_id_and_display_id", unique: true
    t.index ["account_id", "group_id"], name: "index_cmdb_config_items_on_account_id_and_group_id"
    t.index ["account_id", "name"], name: "index_cmdb_config_items_on_account_id_and_name"
    t.index ["account_id", "roots_ref_id"], name: "index_cmdb_config_items_account_id_and_roots_ref_id"
    t.index ["account_id", "user_id"], name: "index_cmdb_config_items_on_account_id_and_user_id"
    t.index ["account_id", "workspace_id"], name: "index_cmdb_config_items_on_account_id_and_workspace_id"
    t.index %w[account_id workspace_id deleted disabled display_id], name: "idx_ci_items_on_acnt_id_wrkspace_id_del_disable_disp_desc", order: { display_id: :desc }
    t.index ["agent_id", "account_id"], name: "index_cmdb_config_items_on_agent_id_and_account_id"
    t.index ["department_id", "account_id"], name: "index_cmdb_config_items_on_account_id_and_department_id"
    t.index ["location_id", "account_id"], name: "index_cmdb_config_items_on_location_id_and_account_id"
    t.index %w(account_id identifier_hash), name: "index_cmdb_config_items_on_account_id_and_identifier_hash", unique: true
    t.index %w(account_id device42_id), name: "index_cmdb_config_items_on_account_id_and_device42_id", unique: true
    t.index %w(account_id created_at display_id), name: "idx_acid_creat_disid"
    t.index %w[wf_event_id account_id], name: "index_cmdb_config_items_on_account_id_and_wf_event_id"
  end

  create_table "cmdb_contract_items", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "contract_id"
    t.bigint "item_id"
    t.integer 'item_type', limit: 1, default: 1, null: false, unsigned: true
    t.bigint "account_id", null: false
    t.datetime "added_on"
    t.datetime "removed_on"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index %w(account_id contract_id item_type item_id), name: 'acc_id_contract_id_item_type_item_id', unique: true
    t.index ["account_id", "item_id"], name: "index_cmdb_contract_items_on_account_id_and_item_id"
    t.index ["contract_id", "account_id"], name: "index_cmdb_contract_items_on_contract_id_and_account_id"
  end

  create_table "cmdb_contract_renewal_items", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "account_id", null: false
    t.bigint "renewal_id", null: false
    t.string "name"
    t.integer "item_count"
    t.decimal "cost", precision: 12, scale: 2
    t.integer "pricing_model", limit: 1
    t.text "comments"
    t.integer "allocation_type", limit: 1, default: 0
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "renewal_id"], name: "index_cmdb_contract_renewal_items_on_account_id_renewal_id"
  end

  create_table "cmdb_contract_renewals", primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "account_id"
    t.bigint "contract_id"
    t.bigint "requester_id"
    t.bigint "approver_id"
    t.integer "license_count"
    t.integer "status", limit: 1
    t.integer "history_type", limit: 1
    t.integer "renewal_type", limit: 1
    t.decimal "cost", precision: 12, scale: 2
    t.text "comments"
    t.datetime "start_date"
    t.datetime "end_date"
    t.datetime "approval_processed_at"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "delegatee_id"
    t.text "license_key"
    t.index ["account_id", "history_type"], name: "index_renewals_on_account_id_and_history_type"
    t.index ["approver_id", "delegatee_id", "account_id"], name: "index_renewals_on_approver_delegatee_account"
    t.index ["contract_id", "account_id"], name: "index_renewals_on_contract_id_and_account_id"
    t.index ["status", "account_id"], name: "index_renewals_on_status_and_account_id"
  end

  create_table "cmdb_contract_type_field_choices", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "contract_type_field_id"
    t.string "value"
    t.integer "position", limit: 2
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "contract_type_field_id", "position"], name: "index_contract_field_choices_on_account_field_id_position"
  end

  create_table "cmdb_contract_type_field_data", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "contract_type_id"
    t.bigint "contract_renewal_id"
    t.string "cf_str01"
    t.string "cf_str02"
    t.string "cf_str03"
    t.string "cf_str04"
    t.string "cf_str05"
    t.string "cf_str06"
    t.string "cf_str07"
    t.string "cf_str08"
    t.string "cf_str09"
    t.string "cf_str10"
    t.string "cf_str11"
    t.string "cf_str12"
    t.string "cf_str13"
    t.string "cf_str14"
    t.string "cf_str15"
    t.string "cf_str16"
    t.string "cf_str17"
    t.string "cf_str18"
    t.string "cf_str19"
    t.string "cf_str20"
    t.string "cf_str21"
    t.string "cf_str22"
    t.string "cf_str23"
    t.string "cf_str24"
    t.string "cf_str25"
    t.string "cf_str26"
    t.string "cf_str27"
    t.string "cf_str28"
    t.string "cf_str29"
    t.string "cf_str30"
    t.string "cf_str31"
    t.string "cf_str32"
    t.string "cf_str33"
    t.string "cf_str34"
    t.string "cf_str35"
    t.string "cf_str36"
    t.string "cf_str37"
    t.string "cf_str38"
    t.string "cf_str39"
    t.string "cf_str40"
    t.string "cf_str41"
    t.string "cf_str42"
    t.string "cf_str43"
    t.string "cf_str44"
    t.string "cf_str45"
    t.string "cf_str46"
    t.string "cf_str47"
    t.string "cf_str48"
    t.string "cf_str49"
    t.string "cf_str50"
    t.text "cf_text01"
    t.text "cf_text02"
    t.text "cf_text03"
    t.text "cf_text04"
    t.text "cf_text05"
    t.text "cf_text06"
    t.text "cf_text07"
    t.text "cf_text08"
    t.text "cf_text09"
    t.text "cf_text10"
    t.bigint "cf_int01"
    t.bigint "cf_int02"
    t.bigint "cf_int03"
    t.bigint "cf_int04"
    t.bigint "cf_int05"
    t.bigint "cf_int06"
    t.bigint "cf_int07"
    t.bigint "cf_int08"
    t.bigint "cf_int09"
    t.bigint "cf_int10"
    t.datetime "cf_date01"
    t.datetime "cf_date02"
    t.datetime "cf_date03"
    t.datetime "cf_date04"
    t.datetime "cf_date05"
    t.datetime "cf_date06"
    t.datetime "cf_date07"
    t.datetime "cf_date08"
    t.datetime "cf_date09"
    t.datetime "cf_date10"
    t.boolean "cf_boolean01", default: false
    t.boolean "cf_boolean02", default: false
    t.boolean "cf_boolean03", default: false
    t.boolean "cf_boolean04", default: false
    t.boolean "cf_boolean05", default: false
    t.boolean "cf_boolean06", default: false
    t.boolean "cf_boolean07", default: false
    t.boolean "cf_boolean08", default: false
    t.boolean "cf_boolean09", default: false
    t.boolean "cf_boolean10", default: false
    t.decimal "cf_decimal01", precision: 10, scale: 2
    t.decimal "cf_decimal02", precision: 10, scale: 2
    t.decimal "cf_decimal03", precision: 10, scale: 2
    t.decimal "cf_decimal04", precision: 10, scale: 2
    t.decimal "cf_decimal05", precision: 10, scale: 2
    t.decimal "cf_decimal06", precision: 10, scale: 2
    t.decimal "cf_decimal07", precision: 10, scale: 2
    t.decimal "cf_decimal08", precision: 10, scale: 2
    t.decimal "cf_decimal09", precision: 10, scale: 2
    t.decimal "cf_decimal10", precision: 10, scale: 2
    t.string "df_str01"
    t.string "df_str02"
    t.string "df_str03"
    t.string "df_str04"
    t.string "df_str05"
    t.text "df_text01"
    t.text "df_text02"
    t.bigint "df_big_int01"
    t.bigint "df_big_int02"
    t.bigint "df_big_int03"
    t.bigint "df_big_int04"
    t.bigint "df_big_int05"
    t.integer "df_int01"
    t.integer "df_int02"
    t.datetime "df_date01"
    t.datetime "df_date02"
    t.boolean "df_boolean01", default: false
    t.boolean "df_boolean02", default: false
    t.decimal "df_decimal01", precision: 10, scale: 2
    t.decimal "df_decimal02", precision: 10, scale: 2
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "contract_renewal_id"], name: "index_contract_field_data_on_account_contract_renewal_id"
  end

  create_table "cmdb_contract_type_fields", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "contract_type_id"
    t.string "name"
    t.string "column_name"
    t.string "label"
    t.integer "field_type", limit: 2
    t.integer "position", limit: 1
    t.boolean "deleted", default: false
    t.boolean "required", default: false
    t.boolean "visible_in_renewal", default: false
    t.text "field_options"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "contract_type_id", "name"], name: "index_contract_fields_on_type_account_name", unique: true, length: { name: 80 }
  end

  create_table "cmdb_contract_types", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.text "description"
    t.boolean "is_default", default: false
    t.bigint "account_id"
    t.integer "contract_type_id", limit: 2
    t.datetime "created_at"
    t.datetime "updated_at"
    t.boolean "approval_required", default: true
    t.boolean "allow_edit_contract", default: false
    t.index ["account_id", "contract_type_id"], name: "index_contract_types_on_account_id_and_contract_type_id"
    t.index ["name", "account_id"], name: "index_contract_types_on_name_and_account_id", unique: true, length: { name: 80 }
  end

  create_table "cmdb_contracts", primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.string "name"
    t.string "contract_id"
    t.bigint "product_id"
    t.bigint "vendor_id"
    t.integer "contract_type"
    t.boolean "notify_expiry", default: false
    t.boolean "expiry_notified", default: false
    t.bigint "account_id"
    t.bigint "notify_before"
    t.text "to_emails"
    t.integer "license_type"
    t.bigint "display_id"
    t.text "description"
    t.text "description_html"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "application_id"
    t.bigint "group_id"
    t.boolean "auto_renew", default: false, null: false
    t.integer "billing_cycle", default: 0, null: false
    t.integer "workspace_id", default: 2
    t.bigint "d42_vendor_id"
    t.bigint "d42_application_id"
    t.index ["account_id", "application_id"], name: "index_cmdb_contracts_on_account_id_application_id"
    t.index %w(account_id d42_vendor_id), name: 'index_cmdb_contracts_on_account_id_d42_vendor_id'
    t.index %w(account_id d42_application_id), name: 'index_cmdb_contracts_on_account_id_d42_application_id'
    t.index ["account_id", "contract_type"], name: "index_cmdb_contracts_on_account_id_and_contract_type"
    t.index ["account_id", "display_id"], name: "account_id_display_id"
    t.index ["account_id", "group_id"], name: "index_cmdb_contracts_on_account_id_and_group_id"
    t.index ["account_id", "license_type"], name: "index_cmdb_contracts_on_account_id_and_license_type"
    t.index ["account_id", "workspace_id"], name: "index_cmdb_contracts_on_account_workspace"
    t.index %w(account_id contract_id), name: "idx_account_id_contract_id"
  end

  create_table "cmdb_expenses", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.integer "expense_type"
    t.decimal "cost", precision: 10, scale: 2
    t.text "description"
    t.datetime "expense_date"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "item_id"
    t.integer "item_type", limit: 1, default: 1, null: false
    t.index ["account_id", "item_type", "item_id"], name: "index_cmdb_expenses_on_account_id_item_type_and_item_id"
  end

  create_table "cmdb_finance_depreciations", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.text "description"
    t.integer "depreciation_type"
    t.integer "months"
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.index ["account_id", "api_name"], name: "index_cmdb_finance_depreciations_on_accid_apiname", unique: true
    t.index ["account_id", "name"], name: "index_cmdb_depreciations_on_account_id_and_name", unique: true
  end

  create_table "cmdb_locations", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.string "ancestry"
    t.integer "ancestry_depth", default: 0
    t.bigint "user_id"
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.string "email"
    t.string "contact_name", limit: 511
    t.string "phone"
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.integer "workspace_id"
    t.index %w[account_id ancestry name], name: "index_cmdb_locations_on_account_id_ancestry_and_name"
    t.index %w[account_id api_name], name: "index_cmdb_locations_on_accid_apiname"
    t.index %w[account_id workspace_id ancestry name], name: "index_cmdb_locations_on_accid_wkspId_ancestry_name", unique: true
    t.index %w[account_id workspace_id api_name], name: "index_cmdb_locations_on_accid_wkspId_apiname", unique: true
  end

  create_table "cmdb_nested_fields", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "ci_type_field_id"
    t.string "name"
    t.string "label"
    t.string "description"
    t.string "table_name"
    t.string "column_name"
    t.integer "level"
    t.boolean "deleted", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.string "api_name", limit: 512
    t.bigint "created_by"
    t.bigint "updated_by"
    t.index ["account_id", "api_name"], name: "index_cmdb_nested_fields_on_accid_apiname", unique: true
    t.index ["account_id", "name"], name: "index_cmdb_nested_fields_on_account_id_and_name", unique: true
    t.index ["ci_type_field_id", "account_id"], name: "index_cmdb_nested_fields_on_field_and_account_id"
  end

  create_table "cmdb_picklist_values", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "pickable_id"
    t.string "pickable_type"
    t.integer "position"
    t.string "value"
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "pickable_type", "pickable_id"], name: "index_on_cmdb_picklist_account_id_and_pickable"
    t.index %w[account_id pickable_id pickable_type value], name: "index_cmdb_picklist_values_on_account_pickable_value_type", unique: true
  end

  create_table "cmdb_relationship_types", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "forward_relationship"
    t.string "backward_relationship"
    t.text "description"
    t.bigint "account_id"
    t.boolean "is_default", default: false
    t.text "additional_info"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.string "api_name", limit: 512
    t.bigint "created_by"
    t.bigint "updated_by"
    t.index ["account_id", "api_name"], name: "index_cmdb_relationship_types_on_accid_apiname", unique: true
    t.index ["account_id"], name: "index_cmdb_relationship_types_on_account_id"
  end

  create_table "cmdb_requests", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "item_id"
    t.string "requestable_type"
    t.bigint "requestable_id"
    t.bigint "account_id", null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.datetime "from_date"
    t.datetime "to_date"
    t.bigint "bigint_cr_01"
    t.integer "integer_cr_01"
    t.integer "item_type", limit: 1, default: 1, null: false
    t.integer "added_by", limit: 1, default: 0, null: false
    t.index ["account_id", "requestable_type", "item_id", "from_date"], name: "index_on_account_id_requestable_type_item_id_and_from_date"
    t.index ["account_id", "requestable_type", "requestable_id"], name: "index_cmdb_requests_on_account_id_and_requestable"
    t.index ["item_id", "account_id"], name: "index_cmdb_requests_on_account_id_and_item_id"
    t.index ["account_id", "requestable_type", "requestable_id", "item_type", "item_id"], name: "index_cmdb_requests_on_account_id_requestable_and_item", unique: true
  end

  create_table "device42_cmdb_requests", primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "item_id"
    t.string "requestable_type", null: false
    t.bigint "requestable_id", null: false
    t.bigint "account_id", null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.datetime "from_date"
    t.datetime "to_date"
    t.bigint "requested_item_id"
    t.integer "quantity"
    t.integer "item_type", limit: 1, default: 1, null: false
    t.integer "added_by", limit: 1, default: 0, null: false
    t.index %w(account_id requestable_type requestable_id item_type item_id), name: "index_device42_cmdb_requests_on_account_id_requestable_and_item", unique: true
  end

  create_table "cmdb_software", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false
    t.bigint "config_item_id", null: false
    t.text "software_data_set", limit: 16777215
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "config_item_id"], name: "index_on_account_and_ci_id", unique: true
  end

  create_table "cmdb_source_mappings", primary_key: %w(id account_id item_type), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY KEY (account_id,item_type)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "account_id", null: false
    t.bigint "item_id", null: false
    t.integer "source_id", limit: 2, null: false
    t.integer "item_type", limit: 1, default: 1, null: false
    t.string "source_account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "item_type", "item_id", "source_id"], name: "index_cmdb_source_mappings_on_acc_id_item_type_item_id_src_id", unique: true
  end

  create_table "cmdb_virtual_machines", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "config_item_id"
    t.text "data_set", limit: 16777215
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "config_item_id"], name: "index_cmdb_virtual_machines_on_account_and_config_item"
  end

  create_table "collab_settings", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.string "key"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "group_collab", limit: 1, default: 0
    t.index ["account_id"], name: "index_collab_settings_on_account_id"
  end

  create_table "communication_channels", id: :bigint, unsigned: true, options: "ENGINE=InnoDB DEFAULT CHARSET=utf8", force: :cascade do |t|
    t.bigint "communication_id", null: false, unsigned: true
    t.bigint "account_id", null: false, unsigned: true
    t.integer "workspace_id", default: 2
    t.integer "channel_type", limit: 1, null: false, unsigned: true
    t.json "notifiers"
    t.json "meta_info"
    t.string "remote_integratable_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "is_deleted", default: false
    t.datetime "deleted_at"
    t.bigint "deleted_by"
    t.index ["account_id", "communication_id", "remote_integratable_id"], name: "idx_acc_id_commn_id_rem_integ_id_rem_integ_id"
  end

  create_table "communications", id: :bigint, unsigned: true, options: "ENGINE=InnoDB DEFAULT CHARSET=utf8", force: :cascade do |t|
    t.bigint "account_id", null: false, unsigned: true
    t.integer "workspace_id", default: 2
    t.bigint "object_id", null: false, unsigned: true
    t.integer "object_type", limit: 1, null: false, unsigned: true
    t.bigint "sender_id", null: false, unsigned: true
    t.string "sender_email"
    t.string "subject"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "object_type", "object_id"], name: "index_communications_on_acc_id_object_type_object_id"
  end

  create_table 'communication_artifacts', id: :bigint, unsigned: true, options: 'ENGINE=InnoDB DEFAULT CHARSET=utf8',
  force: :cascade do |t|
    t.bigint 'account_id', null: false, unsigned: true
    t.bigint 'communication_id', null: false, unsigned: true
    t.integer 'workspace_id', default: 2
    t.string 'artifact_id', null: false
    t.datetime 'recording_start_time', null: false
    t.datetime 'recording_end_time', null: false
    t.integer 'artifact_type', limit: 2, default: 1, null: false, unsigned: true
    t.datetime 'created_at', null: false
    t.datetime 'updated_at', null: false
    t.index %w[account_id communication_id], name: 'idx_comm_artifacts_on_acc_id_communication_id'
    t.index %w[communication_id artifact_id], name: 'idx_comm_artifacts_unique_artifact_per_comm', unique: true
  end

  create_table "configs", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.text "config"
    t.integer "config_type", limit: 1, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "workspace_id", default: 2
    t.bigint "created_by"
    t.bigint "updated_by"
    t.index ["account_id", "config_type", "workspace_id"], name: "index_on_acc_id_ctype_ws", unique: true
  end

  create_table "contact_field_choices", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "contact_field_id"
    t.string "value"
    t.integer "position"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "display_id", limit: 3
    t.string "api_name", limit: 512
    t.bigint "created_by"
    t.bigint "updated_by"
    t.index ["account_id", "api_name"], name: "index_cf_choices_on_accid_apiname", unique: true
    t.index ["account_id", "contact_field_id", "position"], name: "idx_cf_choices_on_account_id_and_contact_field_id_and_position"
    t.index ["account_id", "display_id"], name: "idx_cf_choices_on_account_id_and_display_id", unique: true
  end

  create_table "contact_field_data", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "account_id", default: 0, null: false
    t.bigint "contact_form_id"
    t.bigint "user_id"
    t.integer "health"
    t.string "priority"
    t.string "user_external_id"
    t.string "cf_str01"
    t.string "cf_str02"
    t.string "cf_str03"
    t.string "cf_str04"
    t.string "cf_str05"
    t.string "cf_str06"
    t.string "cf_str07"
    t.string "cf_str08"
    t.string "cf_str09"
    t.string "cf_str10"
    t.string "cf_str11"
    t.string "cf_str12"
    t.string "cf_str13"
    t.string "cf_str14"
    t.string "cf_str15"
    t.string "cf_str16"
    t.string "cf_str17"
    t.string "cf_str18"
    t.string "cf_str19"
    t.string "cf_str20"
    t.string "cf_str21"
    t.string "cf_str22"
    t.string "cf_str23"
    t.string "cf_str24"
    t.string "cf_str25"
    t.string "cf_str26"
    t.string "cf_str27"
    t.string "cf_str28"
    t.string "cf_str29"
    t.string "cf_str30"
    t.string "cf_str31"
    t.string "cf_str32"
    t.string "cf_str33"
    t.string "cf_str34"
    t.string "cf_str35"
    t.string "cf_str36"
    t.string "cf_str37"
    t.string "cf_str38"
    t.string "cf_str39"
    t.string "cf_str40"
    t.string "cf_str41"
    t.string "cf_str42"
    t.string "cf_str43"
    t.string "cf_str44"
    t.string "cf_str45"
    t.string "cf_str46"
    t.string "cf_str47"
    t.string "cf_str48"
    t.string "cf_str49"
    t.string "cf_str50"
    t.string "cf_str51"
    t.string "cf_str52"
    t.string "cf_str53"
    t.string "cf_str54"
    t.string "cf_str55"
    t.string "cf_str56"
    t.string "cf_str57"
    t.string "cf_str58"
    t.string "cf_str59"
    t.string "cf_str60"
    t.string "cf_str61"
    t.string "cf_str62"
    t.string "cf_str63"
    t.string "cf_str64"
    t.string "cf_str65"
    t.string "cf_str66"
    t.string "cf_str67"
    t.string "cf_str68"
    t.string "cf_str69"
    t.string "cf_str70"
    t.string "cf_str71"
    t.string "cf_str72"
    t.string "cf_str73"
    t.string "cf_str74"
    t.string "cf_str75"
    t.string "cf_str76"
    t.text "cf_text01"
    t.text "cf_text02"
    t.text "cf_text03"
    t.text "cf_text04"
    t.text "cf_text05"
    t.text "cf_text06"
    t.text "cf_text07"
    t.text "cf_text08"
    t.text "cf_text09"
    t.text "cf_text10"
    t.bigint "cf_int01"
    t.bigint "cf_int02"
    t.bigint "cf_int03"
    t.bigint "cf_int04"
    t.bigint "cf_int05"
    t.bigint "cf_int06"
    t.bigint "cf_int07"
    t.bigint "cf_int08"
    t.bigint "cf_int09"
    t.bigint "cf_int10"
    t.bigint "cf_int11"
    t.bigint "cf_int12"
    t.bigint "cf_int13"
    t.bigint "cf_int14"
    t.bigint "cf_int15"
    t.bigint "cf_int16"
    t.bigint "cf_int17"
    t.bigint "cf_int18"
    t.bigint "cf_int19"
    t.bigint "cf_int20"
    t.datetime "cf_date01"
    t.datetime "cf_date02"
    t.datetime "cf_date03"
    t.datetime "cf_date04"
    t.datetime "cf_date05"
    t.datetime "cf_date06"
    t.datetime "cf_date07"
    t.datetime "cf_date08"
    t.datetime "cf_date09"
    t.datetime "cf_date10"
    t.boolean "cf_boolean01"
    t.boolean "cf_boolean02"
    t.boolean "cf_boolean03"
    t.boolean "cf_boolean04"
    t.boolean "cf_boolean05"
    t.boolean "cf_boolean06"
    t.boolean "cf_boolean07"
    t.boolean "cf_boolean08"
    t.boolean "cf_boolean09"
    t.boolean "cf_boolean10"
    t.decimal "cf_decimal01", precision: 10, scale: 2
    t.decimal "cf_decimal02", precision: 10, scale: 2
    t.decimal "cf_decimal03", precision: 10, scale: 2
    t.decimal "cf_decimal04", precision: 10, scale: 2
    t.decimal "cf_decimal05", precision: 10, scale: 2
    t.decimal "cf_decimal06", precision: 10, scale: 2
    t.decimal "cf_decimal07", precision: 10, scale: 2
    t.decimal "cf_decimal08", precision: 10, scale: 2
    t.decimal "cf_decimal09", precision: 10, scale: 2
    t.decimal "cf_decimal10", precision: 10, scale: 2
    t.bigint "long_uc01"
    t.bigint "long_uc02"
    t.bigint "long_uc03"
    t.bigint "long_uc04"
    t.bigint "long_uc05"
    t.integer "int_uc01"
    t.integer "int_uc02"
    t.integer "int_uc03"
    t.integer "int_uc04"
    t.integer "int_uc05"
    t.string "string_uc07"
    t.string "string_uc08"
    t.string "string_uc09"
    t.string "string_uc10"
    t.string "string_uc11"
    t.string "string_uc12"
    t.datetime "datetime_uc01"
    t.datetime "datetime_uc02"
    t.boolean "boolean_uc01", default: false
    t.boolean "boolean_uc02", default: false
    t.boolean "boolean_uc03", default: false
    t.boolean "boolean_uc04", default: false
    t.boolean "boolean_uc05", default: false
    t.text "text_uc02"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.datetime "cf_date11"
    t.datetime "cf_date12"
    t.datetime "cf_date13"
    t.datetime "cf_date14"
    t.datetime "cf_date15"
    t.datetime "cf_date16"
    t.datetime "cf_date17"
    t.datetime "cf_date18"
    t.datetime "cf_date19"
    t.datetime "cf_date20"
    t.text "cf_text11"
    t.text "cf_text12"
    t.text "cf_text13"
    t.text "cf_text14"
    t.text "cf_text15"
    t.json "cf_text_blob"
    t.json "text_blob_ref"
    t.index ["account_id", "contact_form_id"], name: "index_contact_field_data_on_account_id_and_contact_form_id"
    t.index ["account_id", "int_uc01"], name: "index_contact_field_data_on_account_id_and_int_uc01"
    t.index ["account_id", "long_uc01"], name: "index_contact_field_data_on_account_id_and_long_uc01"
    t.index ["account_id", "priority"], name: "index_contact_field_data_on_account_id_and_priority", length: { priority: 20 }
    t.index ["account_id", "user_external_id"], name: "index_contact_field_data_on_account_id_and_user_external_id", length: { user_external_id: 30 }
    t.index ["account_id", "user_id"], name: "index_contact_field_data_on_account_id_and_user_id"
    t.index ["id"], name: "index_contact_field_data_id"
  end

  create_table "contact_fields", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "contact_form_id"
    t.string "name"
    t.string "column_name"
    t.string "label"
    t.string "label_in_portal"
    t.integer "field_type"
    t.integer "position"
    t.boolean "deleted", default: false
    t.boolean "required_for_agent", default: false
    t.boolean "visible_in_portal", default: false
    t.boolean "editable_in_portal", default: false
    t.boolean "editable_in_signup", default: false
    t.boolean "required_in_portal", default: false
    t.text "field_options"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.boolean "required_for_admin", default: false
    t.boolean "editable_by_admin", default: true
    t.boolean "visible_in_agent_portal", default: false
    t.boolean "editable_in_agent_portal", default: false
    t.boolean "required_in_agent_portal", default: false
    t.integer "field_group", limit: 1, default: 1
    t.bigint 'user_field_group_id'
    t.bigint "created_by"
    t.bigint "updated_by"
    t.string "api_name"
    t.string "old_column_name"
    t.index ["account_id", "contact_form_id", "field_type"], name: "idx_contact_field_account_id_and_contact_form_id_and_field_type"
    t.index ["account_id", "contact_form_id", "name"], name: "index_contact_fields_on_account_id_and_contact_form_id_and_name", length: { name: 20 }
    t.index ["account_id", "contact_form_id", "position"], name: "idx_contact_field_account_id_and_contact_form_id_and_position"
    t.index %w[account_id contact_form_id api_name], name: "index_contact_fields_on_account_id_form_id_and_api_name", unique: true
  end

  create_table "contact_forms", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "parent_id"
    t.boolean "active", default: false
    t.text "form_options"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "active", "parent_id"], name: "index_contact_forms_on_account_id_and_active_and_parent_id"
  end

  create_table "user_field_groups", primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false
    t.string "name", null: false
    t.string "label", null: false
    t.bigint "form_id", null: false
    t.boolean "default", default: false
    t.integer "visibility"
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index %w[account_id form_id api_name], name: "index_user_field_groups_on_acc_form_id_api_name", unique: true
    t.index %w[account_id form_id name], name: "index_user_field_groups_on_acc_form_id_name", unique: true
    t.index %w[account_id form_id label], name: "index_user_field_groups_on_acc_form_id_label", unique: true
  end

  create_table 'dynamic_role_permissions', primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint 'id', null: false, unsigned: true, auto_increment: true
    t.bigint 'account_id', null: false
    t.string 'resource_type', null: false
    t.bigint 'resource_id', null: false
    t.integer 'privilege', null: false
    t.bigint 'role_id', null: false
    t.datetime 'created_at'
    t.datetime 'updated_at'
    t.index %w(account_id resource_type resource_id privilege role_id), name: 'index_on_acc_res_type_res_id_priv_role_id', unique: true
  end

  create_table "conversion_metrics", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.string "referrer"
    t.string "landing_url"
    t.string "first_referrer"
    t.string "first_landing_url"
    t.string "country"
    t.string "language"
    t.string "search_engine"
    t.string "keywords"
    t.string "device"
    t.string "browser"
    t.string "os"
    t.float "offset"
    t.boolean "is_dst"
    t.integer "visits"
    t.text "session_json"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "referrer_type"
    t.integer "spam_score", limit: 1, default: 0
    t.index ["account_id"], name: "index_conversion_metrics_on_account_id"
  end

  create_table "dashboard_widgets", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name", null: false
    t.integer "widget_type", limit: 1, null: false
    t.text "grid_config"
    t.bigint "dashboard_id", null: false
    t.bigint "filter_id"
    t.integer "module_type", limit: 1, null: false
    t.text "config_data"
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "dashboard_id"], name: "index_account_id_dashboard_id"
    t.index ["account_id", "filter_id"], name: "index_account_id_filter_id"
  end

  create_table "dashboards", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "name", limit: 100, default: "My Dashboard", null: false
    t.boolean "is_shared", default: false
    t.bigint "updated_by"
    t.index ["account_id", "user_id"], name: "index_dashboards_on_account_id_and_user_id"
  end

  create_table "data_exports", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.integer "status"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "source", default: 1
    t.bigint "user_id"
    t.string "token"
    t.text "last_error"
    t.text "meta"
    t.json "options"
    t.index ["account_id", "source", "token"], name: "index_data_exports_on_account_id_source_and_token"
    t.index ["account_id", "user_id", "source"], name: "index_data_exports_on_account_id_user_id_and_source"
  end

  create_table "data_migrations", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false
    t.integer "migration_type", null: false
    t.bigint "created_by", null: false
    t.integer "status", null: false
    t.json "data"
    t.json "config"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "migration_type", "status"], name: "index_account_id_migration_type_status"
  end

  create_table "day_pass_configs", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.integer "available_passes"
    t.boolean "auto_recharge"
    t.integer "recharge_quantity"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id"], name: "index_day_pass_configs_on_account_id"
  end

  create_table "day_pass_purchases", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.integer "paid_with"
    t.string "payment_type"
    t.bigint "payment_id"
    t.integer "status"
    t.integer "quantity_purchased"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.string "status_message"
    t.integer "source"
    t.bigint "performed_by"
  end

  create_table "day_pass_usages", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "user_id"
    t.text "usage_info"
    t.datetime "granted_on"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "user_id"], name: "index_day_pass_usages_on_account_id_and_user_id"
  end

  create_table "deleted_customers", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "full_domain"
    t.bigint "account_id"
    t.string "admin_name"
    t.string "admin_email"
    t.text "account_info"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "status", default: 0
  end

  create_table "department_form_field_data", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "department_id", null: false
    t.bigint "department_form_id", null: false
    t.bigint "account_id", null: false
    t.string "cf_str01"
    t.string "cf_str02"
    t.string "cf_str03"
    t.string "cf_str04"
    t.string "cf_str05"
    t.string "cf_str06"
    t.string "cf_str07"
    t.string "cf_str08"
    t.string "cf_str09"
    t.string "cf_str10"
    t.string "cf_str11"
    t.string "cf_str12"
    t.string "cf_str13"
    t.string "cf_str14"
    t.string "cf_str15"
    t.string "cf_str16"
    t.string "cf_str17"
    t.string "cf_str18"
    t.string "cf_str19"
    t.string "cf_str20"
    t.string "cf_str21"
    t.string "cf_str22"
    t.string "cf_str23"
    t.string "cf_str24"
    t.string "cf_str25"
    t.string "cf_str26"
    t.string "cf_str27"
    t.string "cf_str28"
    t.string "cf_str29"
    t.string "cf_str30"
    t.string "cf_str31"
    t.string "cf_str32"
    t.string "cf_str33"
    t.string "cf_str34"
    t.string "cf_str35"
    t.string "cf_str36"
    t.string "cf_str37"
    t.string "cf_str38"
    t.string "cf_str39"
    t.string "cf_str40"
    t.string "cf_str41"
    t.string "cf_str42"
    t.string "cf_str43"
    t.string "cf_str44"
    t.string "cf_str45"
    t.string "cf_str46"
    t.string "cf_str47"
    t.string "cf_str48"
    t.string "cf_str49"
    t.string "cf_str50"
    t.bigint "cf_int01"
    t.bigint "cf_int02"
    t.bigint "cf_int03"
    t.bigint "cf_int04"
    t.bigint "cf_int05"
    t.bigint "cf_int06"
    t.bigint "cf_int07"
    t.bigint "cf_int08"
    t.bigint "cf_int09"
    t.bigint "cf_int10"
    t.bigint "cf_int11"
    t.bigint "cf_int12"
    t.bigint "cf_int13"
    t.bigint "cf_int14"
    t.bigint "cf_int15"
    t.bigint "cf_int16"
    t.bigint "cf_int17"
    t.bigint "cf_int18"
    t.bigint "cf_int19"
    t.bigint "cf_int20"
    t.datetime "cf_date01"
    t.datetime "cf_date02"
    t.datetime "cf_date03"
    t.datetime "cf_date04"
    t.datetime "cf_date05"
    t.datetime "cf_date06"
    t.datetime "cf_date07"
    t.datetime "cf_date08"
    t.datetime "cf_date09"
    t.datetime "cf_date10"
    t.boolean "cf_boolean01"
    t.boolean "cf_boolean02"
    t.boolean "cf_boolean03"
    t.boolean "cf_boolean04"
    t.boolean "cf_boolean05"
    t.boolean "cf_boolean06"
    t.boolean "cf_boolean07"
    t.boolean "cf_boolean08"
    t.boolean "cf_boolean09"
    t.boolean "cf_boolean10"
    t.text "cf_text01"
    t.text "cf_text02"
    t.text "cf_text03"
    t.text "cf_text04"
    t.text "cf_text05"
    t.text "cf_text06"
    t.text "cf_text07"
    t.text "cf_text08"
    t.text "cf_text09"
    t.text "cf_text10"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "department_id"], name: "index_department_form_field_data_on_account_id_and_department_id"
  end

  create_table "department_forms", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name"
    t.integer "version", limit: 2
    t.boolean "active", default: false
    t.boolean "deleted", default: false
    t.string "service_form_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.binary "serialized_form", limit: 16777215
    t.index ["account_id"], name: "index_department_forms_on_account_id"
  end

  create_table "discovery_configurations", id: :bigint, unsigned: true, options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "key", null: false
    t.string "value", null: false
    t.integer "entry_type", null: false
    t.index %w[key entry_type], name: "index_discovery_configurations_on_key_and_entry_type", unique: true
  end

  create_table "dkim_configs", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "email_domain", null: false
    t.integer "status", limit: 1, default: 0, null: false, unsigned: true
    t.integer "selector", limit: 1, unsigned: true
    t.datetime "created_at"
    t.datetime "updated_at"
    t.json "dkim_config"
    t.index ["account_id", "email_domain"], name: "index_dkim_configs_on_account_id_and_domain", unique: true
  end

  create_table "domain_mappings", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "portal_id"
    t.string "domain", null: false
    t.index ["account_id", "portal_id"], name: "index_domain_mappings_on_account_id_and_portal_id", unique: true
    t.index ["domain"], name: "index_domain_mappings_on_domain", unique: true
  end

  create_table "dynamic_notification_templates", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "email_notification_id"
    t.integer "category"
    t.integer "language"
    t.text "description"
    t.text "subject"
    t.boolean "outdated"
    t.boolean "active"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "email_notification_id", "category"], name: "index_dynamic_notn_on_acc_and_notification_id_and_category"
  end

  create_table "email_configs", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.string "to_email"
    t.string "reply_email"
    t.bigint "group_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.boolean "primary_role", default: false
    t.boolean "active", default: false
    t.string "activator_token"
    t.string "name"
    t.bigint "product_id"
    t.bigint "department_id"
    t.integer "category", limit: 1
    t.text "oauth_config"
    t.bigint "dkim_config_id"
    t.integer "workspace_id"
    t.index ["account_id", "reply_email"], name: "index_email_configs_on_account_id_and_reply_email", unique: true
    t.index ["account_id", "to_email"], name: "index_email_configs_on_account_id_and_to_email", unique: true
    t.index ["department_id", "account_id", "workspace_id"], name: "index_email_configs_on_department_id_and_acc_and_ws"
  end

  create_table "email_notification_agents", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "email_notification_id"
    t.bigint "user_id"
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "email_notification_id"], name: "index_email_notification_agents_on_acc_and_email_notification_id"
  end

  create_table "email_notifications", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|    t.bigint "id", null: false, auto_increment: true
    t.bigint "account_id", null: false
    t.boolean "requester_notification"
    t.text "requester_template"
    t.boolean "agent_notification"
    t.text "agent_template"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "notification_type"
    t.text "requester_subject_template"
    t.text "agent_subject_template"
    t.integer "version", default: 1
    t.boolean "outdated_requester_content", default: false
    t.boolean "outdated_agent_content", default: false
    t.text "options"
    t.integer "workspace_id"
    t.index %w[account_id notification_type workspace_id], name: "index_email_notifications_on_acc_and_notification_type_and_ws", unique: true
    t.index %w[account_id workspace_id], name: "idx_email_notifications_on_account_id_and_workspace_id"
  end

  create_table "es_enabled_accounts", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.boolean "imported", default: true
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id"], name: "index_es_enabled_accounts_on_account_id"
  end

  create_table "failed_etl_msgs", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "msg_id"
    t.integer "failure_type"
    t.text "body"
    t.text "exception"
  end

  create_table "features", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "type", null: false
    t.bigint "account_id", null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "type"], name: "index_features_on_account_id_and_type", unique: true
  end

  create_table 'feedbacks', id: { type: :bigint, unsigned: true }, charset: 'utf8', collation: 'utf8_unicode_ci', force: :cascade do |t|
    t.bigint 'account_id', null: false
    t.bigint 'user_id', null: false
    t.bigint 'parent_context_id'
    t.bigint 'context_id', null: false
    t.datetime 'created_at', default: -> { 'CURRENT_TIMESTAMP' }, null: false
    t.datetime 'updated_at', default: -> { 'CURRENT_TIMESTAMP' }, null: false
    t.integer 'feature_type', limit: 1, null: false
    t.integer 'parent_context_type', limit: 1, default: 0
    t.integer 'sentiment', limit: 1, null: false
    t.index %w[account_id user_id parent_context_id context_id feature_type], name: 'index_account_id_user_id'
  end

  create_table "flexifield_def_entries", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "flexifield_def_id", null: false
    t.string "flexifield_name", null: false
    t.string "flexifield_alias", null: false
    t.string "flexifield_tooltip"
    t.integer "flexifield_order"
    t.string "flexifield_coltype"
    t.string "flexifield_defVal"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "import_id"
    t.bigint "account_id"
    t.integer "workspace_id", default: 2
    t.index ["account_id", "flexifield_alias"], name: "index_FFDef_entries_on_account_id_and_flexifield_alias"
    t.index ["flexifield_def_id", "flexifield_name", "workspace_id"], name: "index_ffde_name_ws_id", unique: true
    t.index ["flexifield_def_id", "flexifield_order"], name: "idx_ffde_ordering"
  end

  create_table "flexifield_defs", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name", null: false
    t.bigint "account_id"
    t.string "module"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "product_id"
    t.boolean "active", default: true
    t.index ["name", "account_id"], name: "idx_ffd_onceperdef", unique: true
  end

  create_table "flexifield_picklist_vals", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "flexifield_def_entry_id", null: false
    t.string "value"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "position"
  end

  create_table "flexifields", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "flexifield_def_id"
    t.bigint "flexifield_set_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.string "ffs_01", limit: 136
    t.string "ffs_02", limit: 136
    t.string "ffs_03", limit: 136
    t.string "ffs_04", limit: 136
    t.string "ffs_05", limit: 136
    t.string "ffs_06", limit: 136
    t.string "ffs_07", limit: 136
    t.string "ffs_08", limit: 136
    t.string "ffs_09", limit: 136
    t.string "ffs_10", limit: 136
    t.string "ffs_11", limit: 136
    t.string "ffs_12", limit: 136
    t.string "ffs_13", limit: 136
    t.string "ffs_14", limit: 136
    t.string "ffs_15", limit: 136
    t.string "ffs_16", limit: 136
    t.string "ffs_17", limit: 136
    t.string "ffs_18", limit: 136
    t.string "ffs_19", limit: 136
    t.string "ffs_20", limit: 136
    t.string "ffs_21", limit: 136
    t.string "ffs_22", limit: 136
    t.string "ffs_23", limit: 136
    t.string "ffs_24", limit: 136
    t.string "ffs_25", limit: 136
    t.string "ffs_26", limit: 136
    t.string "ffs_27", limit: 136
    t.string "ffs_28", limit: 136
    t.string "ffs_29", limit: 136
    t.string "ffs_30", limit: 136
    t.bigint "ff_int01"
    t.bigint "ff_int02"
    t.bigint "ff_int03"
    t.bigint "ff_int04"
    t.bigint "ff_int05"
    t.bigint "ff_int06"
    t.bigint "ff_int07"
    t.bigint "ff_int08"
    t.bigint "ff_int09"
    t.bigint "ff_int10"
    t.datetime "ff_date01"
    t.datetime "ff_date02"
    t.datetime "ff_date03"
    t.datetime "ff_date04"
    t.datetime "ff_date05"
    t.datetime "ff_date06"
    t.datetime "ff_date07"
    t.datetime "ff_date08"
    t.datetime "ff_date09"
    t.datetime "ff_date10"
    t.datetime "ff_date11"
    t.datetime "ff_date12"
    t.datetime "ff_date13"
    t.datetime "ff_date14"
    t.datetime "ff_date15"
    t.datetime "ff_date16"
    t.datetime "ff_date17"
    t.datetime "ff_date18"
    t.datetime "ff_date19"
    t.datetime "ff_date20"
    t.datetime "ff_date21"
    t.datetime "ff_date22"
    t.datetime "ff_date23"
    t.datetime "ff_date24"
    t.datetime "ff_date25"
    t.boolean "ff_boolean01"
    t.boolean "ff_boolean02"
    t.boolean "ff_boolean03"
    t.boolean "ff_boolean04"
    t.boolean "ff_boolean05"
    t.boolean "ff_boolean06"
    t.boolean "ff_boolean07"
    t.boolean "ff_boolean08"
    t.boolean "ff_boolean09"
    t.boolean "ff_boolean10"
    t.bigint "account_id", null: false
    t.decimal "ff_decimal01", precision: 10, scale: 2
    t.decimal "ff_decimal02", precision: 10, scale: 2
    t.decimal "ff_decimal03", precision: 10, scale: 2
    t.decimal "ff_decimal04", precision: 10, scale: 2
    t.decimal "ff_decimal05", precision: 10, scale: 2
    t.decimal "ff_decimal06", precision: 10, scale: 2
    t.decimal "ff_decimal07", precision: 10, scale: 2
    t.decimal "ff_decimal08", precision: 10, scale: 2
    t.decimal "ff_decimal09", precision: 10, scale: 2
    t.decimal "ff_decimal10", precision: 10, scale: 2
    t.bigint "ff_int11"
    t.bigint "ff_int12"
    t.bigint "ff_int13"
    t.bigint "ff_int14"
    t.bigint "ff_int15"
    t.bigint "ff_int16"
    t.bigint "ff_int17"
    t.bigint "ff_int18"
    t.bigint "ff_int19"
    t.bigint "ff_int20"
    t.string "ffs_31", limit: 136
    t.string "ffs_32", limit: 136
    t.string "ffs_33", limit: 136
    t.string "ffs_34", limit: 136
    t.string "ffs_35", limit: 136
    t.string "ffs_36", limit: 136
    t.string "ffs_37", limit: 136
    t.string "ffs_38", limit: 136
    t.string "ffs_39", limit: 136
    t.string "ffs_40", limit: 136
    t.string "ffs_41", limit: 136
    t.string "ffs_42", limit: 136
    t.string "ffs_43", limit: 136
    t.string "ffs_44", limit: 136
    t.string "ffs_45", limit: 136
    t.string "ffs_46", limit: 136
    t.string "ffs_47", limit: 136
    t.string "ffs_48", limit: 136
    t.string "ffs_49", limit: 136
    t.string "ffs_50", limit: 136
    t.string "ffs_51", limit: 136
    t.string "ffs_52", limit: 136
    t.string "ffs_53", limit: 136
    t.string "ffs_54", limit: 136
    t.string "ffs_55", limit: 136
    t.string "ffs_56", limit: 136
    t.string "ffs_57", limit: 136
    t.string "ffs_58", limit: 136
    t.string "ffs_59", limit: 136
    t.string "ffs_60", limit: 136
    t.string "ffs_61", limit: 136
    t.string "ffs_62", limit: 136
    t.string "ffs_63", limit: 136
    t.string "ffs_64", limit: 136
    t.string "ffs_65", limit: 136
    t.string "ffs_66", limit: 136
    t.string "ffs_67", limit: 136
    t.string "ffs_68", limit: 136
    t.string "ffs_69", limit: 136
    t.string "ffs_70", limit: 136
    t.string "ffs_71", limit: 136
    t.string "ffs_72", limit: 136
    t.string "ffs_73", limit: 136
    t.string "ffs_74", limit: 136
    t.string "ffs_75", limit: 136
    t.string "ffs_76", limit: 136
    t.string "ffs_77", limit: 136
    t.string "ffs_78", limit: 136
    t.string "ffs_79", limit: 136
    t.string "ffs_80", limit: 136
    t.string "ffs_81", limit: 136
    t.string "ffs_82", limit: 136
    t.string "ffs_83", limit: 136
    t.string "ffs_84", limit: 136
    t.string "ffs_85", limit: 136
    t.string "ffs_86", limit: 136
    t.string "ffs_87", limit: 136
    t.string "ffs_88", limit: 136
    t.string "ffs_89", limit: 136
    t.string "ffs_90", limit: 136
    t.string "ffs_91", limit: 136
    t.string "ffs_92", limit: 136
    t.string "ffs_93", limit: 136
    t.string "ffs_94", limit: 136
    t.string "ffs_95", limit: 136
    t.string "ffs_96", limit: 136
    t.string "ffs_97", limit: 136
    t.string "ffs_98", limit: 136
    t.string "ffs_99", limit: 136
    t.string "ffs_100", limit: 136
    t.string "ffs_101", limit: 136
    t.string "ffs_102", limit: 136
    t.string "ffs_103", limit: 136
    t.string "ffs_104", limit: 136
    t.string "ffs_105", limit: 136
    t.string "ffs_106", limit: 136
    t.string "ffs_107", limit: 136
    t.string "ffs_108", limit: 136
    t.string "ffs_109", limit: 136
    t.string "ffs_110", limit: 136
    t.string "ffs_111", limit: 136
    t.string "ffs_112", limit: 136
    t.string "ffs_113", limit: 136
    t.string "ffs_114", limit: 136
    t.string "ffs_115", limit: 136
    t.string "ffs_116", limit: 136
    t.string "ffs_117", limit: 136
    t.string "ffs_118", limit: 136
    t.string "ffs_119", limit: 136
    t.string "ffs_120", limit: 136
    t.string "ffs_121", limit: 136
    t.string "ffs_122", limit: 136
    t.string "ffs_123", limit: 136
    t.string "ffs_124", limit: 136
    t.string "ffs_125", limit: 136
    t.string "ffs_126", limit: 136
    t.string "ffs_127", limit: 136
    t.string "ffs_128", limit: 136
    t.string "ffs_129", limit: 136
    t.string "ffs_130", limit: 136
    t.string "ffs_131", limit: 136
    t.string "ffs_132", limit: 136
    t.string "ffs_133", limit: 136
    t.string "ffs_134", limit: 136
    t.string "ffs_135", limit: 136
    t.string "ffs_136", limit: 136
    t.string "ffs_137", limit: 136
    t.string "ffs_138", limit: 136
    t.string "ffs_139", limit: 136
    t.string "ffs_140", limit: 136
    t.string "ffs_141", limit: 136
    t.string "ffs_142", limit: 136
    t.string "ffs_143", limit: 136
    t.string "ffs_144", limit: 136
    t.string "ffs_145", limit: 136
    t.string "ffs_146", limit: 136
    t.string "ffs_147", limit: 136
    t.string "ffs_148"
    t.string "ffs_149"
    t.string "ffs_150"
    t.index ["account_id", "flexifield_set_id"], name: "index_flexifields_on_flexifield_def_id_and_flexifield_set_id"
  end

  create_table "form_templates", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.string "name"
    t.text "description"
    t.integer "template_type", limit: 2
    t.text "template_data", limit: 16777215
    t.text "data_description_html", limit: 16777215
    t.bigint "parent_template_id", default: 0
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "workspace_id", default: 2
    t.index %w(account_id template_type parent_template_id name workspace_id), name: "index_form_templates_on_accid&type&parenttemplate&name&ws_id", unique: true
  end

  create_table "form_ticket_field_values", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "form_id"
    t.bigint "ticket_field_id"
    t.string "value"
    t.bigint "position"
    t.datetime "created_at"
    t.datetime "updated_at"
  end

  create_table "formserv_module_configurations", charset: "utf8mb3", collation: "utf8mb3_unicode_ci", force: :cascade do |t|
    t.string "module_name", null: false
    t.bigint "account_id", null: false
    t.integer "write_mode", default: 0
    t.integer "read_mode", default: 0
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index %w[account_id module_name], name: "index_on_account_id_and_module_name", unique: true
  end

  create_table "freshworks_supports", primary_key: %w(id account_id), charset: "utf8", collation: "utf8_unicode_ci", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false
    t.text "role_configuration"
    t.datetime "access_end_date", null: false
    t.boolean "active", default: false
    t.bigint "created_by"
    t.bigint "updated_by"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id"], name: "index_freshworks_supports_on_account_id", unique: true
  end

  create_table "global_blacklisted_ips", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.text "ip_list"
    t.datetime "created_at"
    t.datetime "updated_at"
  end

  create_table "google_accounts", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.string "email"
    t.string "token"
    t.string "secret"
    t.bigint "account_id"
    t.string "sync_group_id"
    t.string "sync_group_name", default: "Freshdesk Contacts", null: false
    t.bigint "sync_tag_id"
    t.integer "sync_type", default: 0, null: false
    t.datetime "last_sync_time", default: "1970-01-01 00:00:00", null: false
    t.string "last_sync_status"
    t.boolean "overwrite_existing_user", default: true, null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "installed_application_id", default: 0, null: false
    t.string "sync_token"
    t.index ["account_id", "installed_application_id"], name: "index_google_accounts_on_account_id_installed_application_id"
  end

  create_table "google_contacts", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "user_id"
    t.string "google_id"
    t.bigint "google_account_id"
    t.bigint "account_id"
    t.string "etag"
    t.index ["account_id", "user_id"], name: "index_google_contacts_on_account_id_and_user_id"
  end

  create_table "google_domains", primary_key: "account_id", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "domain", null: false
    t.string "oauth_token"
    t.index ["domain"], name: "index_google_domains_on_domain", unique: true
  end

  create_table "group_accesses", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "group_id", null: false
    t.bigint "access_id", null: false
    t.bigint "account_id", null: false
    t.datetime "created_at"
    t.index ["access_id"], name: "index_group_accesses_on_access_id"
    t.index ["account_id"], name: "index_group_accesses_on_account_id"
    t.index ["group_id"], name: "index_group_accesses_on_group_id"
  end

  create_table "groups", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.text "description"
    t.bigint "account_id"
    t.boolean "email_on_assign"
    t.bigint "escalate_to"
    t.integer "assign_time"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "import_id"
    t.integer "ticket_assign_type", default: 0
    t.bigint "business_calendar_id"
    t.string "type", default: "Group"
    t.boolean "observer_notification", default: false
    t.boolean "restricted", default: false, null: false
    t.bigint "ocs_schedule_id"
    t.boolean "approval_required", default: false, null: false
    t.string "business_function"
    t.integer "workspace_id"
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.index %w(account_id type workspace_id api_name), name: 'index_groups_on_accid_type_ws_apiname', unique: true
    t.index ["account_id", "type", "name"], name: "index_groups_on_account_type", unique: true
  end

  create_table "helpdesk_accesses", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "accessible_type"
    t.bigint "accessible_id"
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "access_type", default: 0
    t.index ["account_id", "accessible_type", "accessible_id"], name: "index_helpdesk_accesses_on_accessibles"
  end

  create_table "helpdesk_activities", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "account_id", null: false
    t.text "description"
    t.bigint "notable_id"
    t.string "notable_type"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "user_id"
    t.text "activity_data"
    t.text "short_descr"
    t.index ["account_id", "notable_type", "notable_id"], name: "index_helpdesk_activities_on_notables"
  end

  create_table "helpdesk_attachments", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.text "description"
    t.string "content_file_name", collation: "utf8mb4_bin"
    t.string "content_content_type"
    t.bigint "content_file_size", unsigned: true
    t.integer "content_updated_at"
    t.bigint "attachable_id"
    t.string "attachable_type"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "uploaded_by"
    t.bigint "account_id", null: false
    t.string "parent_type"
    t.index %w(account_id attachable_id attachable_type parent_type), name: 'index_helpdesk_attachments_on_account_attachable_parent'
    t.index ["account_id", "attachable_id", "attachable_type"], name: "index_helpdesk_attachments_on_attachable_id", length: { attachable_type: 14 }
    t.index %w(account_id attachable_type created_at), name: "idx_account_id_attachable_type_created_at", length: { attachable_type: 35 }
  end

  create_table "attachment_mappings", primary_key: %w(id account_id), charset: "utf8", collation: "utf8_unicode_ci", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false, unsigned: true
    t.bigint "attachment_id", null: false
    t.bigint "ticket_id", null: false
    t.datetime "created_at"
    t.datetime "updated_at"
  end

  create_table "helpdesk_authorizations", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "role_token"
    t.integer "user_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["role_token"], name: "index_helpdesk_authorizations_on_role_token"
    t.index ["user_id"], name: "index_helpdesk_authorizations_on_user_id"
  end

  create_table "helpdesk_dropboxes", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.text "url"
    t.bigint "account_id", null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "droppable_id"
    t.string "droppable_type"
    t.bigint "application_id"
    t.string "filename", limit: 260
    t.index ["account_id", "droppable_id", "droppable_type"], name: "index_helpdesk_dropboxes_on_droppable_id"
  end

  create_table "helpdesk_issues", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "title"
    t.text "description"
    t.integer "user_id"
    t.integer "owner_id"
    t.integer "status", default: 1
    t.boolean "deleted", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "ticket_issues_count"
  end

  create_table "helpdesk_major_minor_tickets", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "major_ticket_id"
    t.bigint "minor_ticket_id"
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "major_ticket_id"], name: "index_on_account_id_and_major_ticket_id"
    t.index ["minor_ticket_id", "account_id"], name: "index_on_minor_ticket_id_and_account_id"
  end

  create_table "helpdesk_nested_ticket_fields", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "ticket_field_id"
    t.string "name"
    t.string "label"
    t.string "label_in_portal"
    t.string "description"
    t.bigint "flexifield_def_entry_id"
    t.integer "level"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.string "api_name", limit: 512
    t.bigint "created_by"
    t.bigint "updated_by"
    t.boolean "deleted", default: false
    t.string "prefered_ff_col"
    t.integer "workspace_id", default: 2
    t.integer "state", limit: 1, default: 1
    t.index ["account_id", "workspace_id", "name"], name: "index_helpdesk_nested_tf_on_acc_id_and_ws_and_name", unique: true
    t.index ["account_id", "workspace_id", "api_name"], name: "index_helpdesk_nested_tf_on_accid_ws_apiname", unique: true
  end

  create_table "helpdesk_note_bodies", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "note_id"
    t.text "body", limit: 16777215, collation: "utf8mb4_bin"
    t.text "body_html", limit: 16777215, collation: "utf8mb4_bin"
    t.text "full_text", limit: 16777215, collation: "utf8mb4_bin"
    t.text "full_text_html", limit: 16777215, collation: "utf8mb4_bin"
    t.bigint "account_id", null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.text "raw_text", limit: 16777215
    t.text "raw_html", limit: 16777215
    t.text "meta_info", limit: 16777215
    t.integer "version"
    t.index ["account_id", "note_id"], name: "index_note_bodies_on_account_id_and_note_id", unique: true
  end

  create_table "helpdesk_notes", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "user_id"
    t.integer "source", default: 0
    t.boolean "incoming", default: false
    t.boolean "private", default: true
    t.datetime "created_at"
    t.datetime "updated_at"
    t.boolean "deleted", default: false
    t.bigint "notable_id"
    t.string "notable_type"
    t.bigint "account_id", null: false
    t.json "meta_info"
    t.index ["account_id", "notable_type", "notable_id"], name: "index_helpdesk_notes_on_notables"
    t.index %w(account_id notable_type notable_id deleted created_at), name: "idx_account_id_notable_type_notable_id_deleted_created_at"
  end

  create_table "helpdesk_permissible_domains", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "domain"
    t.bigint "account_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "workspace_id"
    t.bigint "entity_id"
    t.index ["account_id", "domain"], name: "index_helpdesk_permissible_domains_on_account_id_and_domain", length: { domain: 20 }
    t.index %w[account_id workspace_id domain], name: "index_helpdesk_permissible_domains_on_accid_wkspId_domain"
    t.index %w[account_id entity_id domain], name: "index_helpdesk_permissible_domains_on_acc_id_entity_id_domain"
  end

  create_table "helpdesk_picklist_values", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "pickable_id"
    t.string "pickable_type"
    t.integer "position"
    t.string "value"
    t.string "api_name", limit: 512
    t.bigint "created_by"
    t.bigint "updated_by"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "account_id"
    t.integer "display_id", limit: 3
    t.index ["account_id", "display_id"], name: "helpdesk_picklist_values_on_account_id_display_id", unique: true
    t.index ["account_id", "pickable_type", "pickable_id", "api_name"], name: "index_accid_ptype_pid_apiname", unique: true
    t.index ["account_id", "pickable_type", "pickable_id"], name: "index_on_picklist_account_id_and_pickabke_type_and_pickable_id"
    t.index ["account_id", "pickable_type", "pickable_id", "value"], name: "index_account_id_pickable_type_pickable_id_value", unique: true
  end

  create_table "helpdesk_picklist_ws_mapping", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "field_id"
    t.integer "workspace_id"
    t.text "choice_options"
    t.index ["account_id", "field_id", "workspace_id"], name: "index_mapping_on_acc&field_and_ws", unique: true
  end

  create_table "helpdesk_reminders", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "body"
    t.boolean "deleted", default: false
    t.bigint "user_id"
    t.bigint "ticket_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "account_id"
    t.index ["ticket_id"], name: "index_helpdesk_reminders_on_ticket_id"
    t.index ["user_id"], name: "index_helpdesk_reminders_on_user_id"
  end

  create_table "helpdesk_schema_less_notes", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "note_id"
    t.bigint "account_id", null: false
    t.string "from_email"
    t.text "to_emails"
    t.text "cc_emails"
    t.text "bcc_emails"
    t.bigint "long_nc01"
    t.bigint "long_nc02"
    t.bigint "long_nc03"
    t.bigint "long_nc04"
    t.bigint "long_nc05"
    t.bigint "long_nc06"
    t.bigint "long_nc07"
    t.bigint "long_nc08"
    t.bigint "long_nc09"
    t.bigint "long_nc10"
    t.integer "int_nc01"
    t.integer "int_nc02"
    t.integer "int_nc03"
    t.integer "int_nc04"
    t.integer "int_nc05"
    t.string "string_nc01"
    t.string "string_nc02"
    t.string "string_nc03"
    t.string "string_nc04"
    t.string "string_nc05"
    t.string "string_nc06"
    t.string "string_nc07"
    t.string "string_nc08"
    t.string "string_nc09"
    t.string "string_nc10"
    t.string "string_nc11"
    t.string "string_nc12"
    t.string "string_nc13"
    t.string "string_nc14"
    t.string "string_nc15"
    t.datetime "datetime_nc01"
    t.datetime "datetime_nc02"
    t.datetime "datetime_nc03"
    t.datetime "datetime_nc04"
    t.datetime "datetime_nc05"
    t.boolean "boolean_nc01", default: false
    t.boolean "boolean_nc02", default: false
    t.boolean "boolean_nc03", default: false
    t.boolean "boolean_nc04", default: false
    t.boolean "boolean_nc05", default: false
    t.text "text_nc01"
    t.text "text_nc02"
    t.text "text_nc03"
    t.text "text_nc04"
    t.text "text_nc05"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "note_id"], name: "index_helpdesk_schema_less_notes_on_account_id_note_id", unique: true
    t.index ["account_id", "string_nc01"], name: "index_helpdesk_schema_less_notes_on_account_id_string_nc01", length: { string_nc01: 10 }
    t.index ["account_id", "string_nc02"], name: "index_helpdesk_schema_less_notes_on_account_id_string_nc02", length: { string_nc02: 10 }
    t.index ["int_nc01", "account_id"], name: "index_helpdesk_schema_less_notes_on_int_nc01_account_id"
    t.index ["int_nc02", "account_id"], name: "index_helpdesk_schema_less_notes_on_int_nc02_account_id"
    t.index ["long_nc01", "account_id"], name: "index_helpdesk_schema_less_notes_on_long_nc01_account_id"
    t.index ["long_nc02", "account_id"], name: "index_helpdesk_schema_less_notes_on_long_nc02_account_id"
  end

  create_table "helpdesk_schema_less_tickets", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "account_id", null: false
    t.bigint "ticket_id"
    t.bigint "product_id"
    t.text "to_emails"
    t.bigint "long_tc01"
    t.bigint "long_tc02"
    t.bigint "long_tc03"
    t.bigint "long_tc04"
    t.bigint "long_tc05"
    t.bigint "long_tc06"
    t.bigint "long_tc07"
    t.bigint "long_tc08"
    t.bigint "long_tc09"
    t.bigint "long_tc10"
    t.integer "int_tc01"
    t.integer "int_tc02"
    t.integer "int_tc03"
    t.integer "int_tc04"
    t.integer "int_tc05"
    t.string "string_tc01"
    t.string "string_tc02"
    t.string "string_tc03"
    t.string "string_tc04"
    t.string "string_tc05"
    t.string "string_tc06"
    t.string "string_tc07"
    t.string "string_tc08"
    t.string "string_tc09"
    t.string "string_tc10"
    t.string "string_tc11"
    t.string "string_tc12"
    t.string "string_tc13"
    t.string "string_tc14"
    t.string "string_tc15"
    t.datetime "datetime_tc01"
    t.datetime "datetime_tc02"
    t.datetime "datetime_tc03"
    t.datetime "datetime_tc04"
    t.datetime "datetime_tc05"
    t.boolean "boolean_tc01", default: false
    t.boolean "boolean_tc02", default: false
    t.boolean "boolean_tc03", default: false
    t.boolean "boolean_tc04", default: false
    t.boolean "boolean_tc05", default: false
    t.text "text_tc01", limit: 16777215
    t.text "text_tc02"
    t.text "text_tc03"
    t.text "text_tc04"
    t.text "text_tc05"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "product_id"], name: "index_helpdesk_schema_less_tickets_on_ticket_id_and_product_id"
    t.index ["int_tc01", "account_id"], name: "index_helpdesk_schema_less_tickets_on_ticket_id_and_int_01"
    t.index ["int_tc02", "account_id"], name: "index_helpdesk_schema_less_tickets_on_ticket_id_and_int_02"
    t.index ["long_tc01", "account_id"], name: "index_helpdesk_schema_less_tickets_on_ticket_id_and_long_01"
    t.index ["long_tc02", "account_id"], name: "index_helpdesk_schema_less_tickets_on_ticket_id_and_long_02"
    t.index %w[long_tc09 account_id], name: "index_helpdesk_schema_less_tickets_on_account_id_and_longtc09"
    t.index ["long_tc10", "account_id"], name: "index_schema_less_tickets_on_account_id_and_long_tc10"
    t.index %w[string_tc01 account_id], name: "index_helpdesk_schema_less_tickets_on_ticket_id_and_string_01", unique: true, length: { string_tc01: 15 }
    t.index ["string_tc02", "account_id"], name: "index_helpdesk_schema_less_tickets_on_ticket_id_and_string_02", length: { string_tc02: 10 }
    t.index ["ticket_id", "account_id"], name: "index_helpdesk_schema_less_tickets_on_account_id_ticket_id", unique: true
    t.index %w(account_id long_tc06), name: "idx_accont_id_long_tc06"
  end

  create_table "helpdesk_section_fields", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "section_id"
    t.bigint "base_field_id"
    t.string "base_field_type"
    t.bigint "position"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "section_id", "position"], name: "index_section_fields_on_acc_id_and_sec_id_and_position"
  end

  create_table "helpdesk_sections", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "form_id"
    t.string "label"
    t.bigint "field_id"
    t.integer "field_type", limit: 1
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "field_id", "field_type"], name: "index_sections_on_acc_id_and_field_id_and_field_type"
    t.index ['account_id', 'api_name', 'field_id', 'field_type'], name: "index_sections_on_accid_apiname_fid_ftype"
  end

  create_table "helpdesk_shared_attachments", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "shared_attachable_type"
    t.bigint "shared_attachable_id"
    t.bigint "attachment_id"
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "shared_attachable_id", "shared_attachable_type"], name: "index_helpdesk_shared_attachments_on_attachable_id", length: { shared_attachable_type: 15 }
    t.index ["account_id", "shared_attachable_id"], name: "index_helpdesk_attachement_shared_id_share_id"
  end

  create_table "helpdesk_subscriptions", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "user_id"
    t.bigint "ticket_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "account_id"
    t.integer "share_type", limit: 1, default: 1, null: false, unsigned: true
    t.index ["account_id", "ticket_id", "share_type"], name: "index_helpdesk_subscriptions_on_account_id_ticket_id_share_type"
    t.index ["account_id", "user_id", "share_type"], name: "index_helpdesk_subscriptions_on_account_id_user_id_share_type"
  end

  create_table "helpdesk_tag_uses", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "tag_id", null: false
    t.string "taggable_type"
    t.bigint "taggable_id"
    t.bigint "account_id", null: false
    t.integer "workspace_id", default: 2
    t.datetime 'created_at'
    t.datetime 'updated_at'
    t.index %w(account_id tag_id workspace_id), name: 'index_on_account_id_tag_id_workspace_id'
    t.index ["account_id", "taggable_id", "taggable_type"], name: "index_helpdesk_tag_uses_on_account_id_taggable"
    t.index ["account_id", "workspace_id", "taggable_id", "taggable_type"], name: "index_helpdesk_tag_uses_on_accid_wsid_taggable"
    t.index %w(account_id tag_id workspace_id taggable_type), name: "idx_acc_tag_wrospace_id_tagable_type"
    t.index %w(account_id workspace_id tag_id taggable_id taggable_type), name: "index_helpdesk_tag_uses_on_accid_wsid_tagid_taggable", unique: true
  end

  create_table 'helpdesk_tags', primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint 'id', null: false, auto_increment: true
    t.string "name"
    t.integer "tag_uses_count"
    t.bigint "account_id"
    t.datetime 'created_at'
    t.datetime 'updated_at'
    t.boolean "deleted", default: false
    t.index ["account_id", "name"], name: "index_helpdesk_tags_on_account_id_and_name", unique: true
  end

  create_table "helpdesk_ticket_additional_data", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "ticket_id", null: false
    t.bigint "account_id", null: false
    t.bigint "lf_bigint_01"
    t.bigint "lf_bigint_02"
    t.bigint "lf_bigint_03"
    t.bigint "lf_bigint_04"
    t.bigint "lf_bigint_05"
    t.bigint "lf_bigint_06"
    t.bigint "lf_bigint_07"
    t.bigint "lf_bigint_08"
    t.bigint "lf_bigint_09"
    t.bigint "lf_bigint_10"
    t.bigint "lf_bigint_11"
    t.bigint "lf_bigint_12"
    t.bigint "lf_bigint_13"
    t.bigint "lf_bigint_14"
    t.bigint "lf_bigint_15"
    t.bigint "lf_bigint_16"
    t.bigint "lf_bigint_17"
    t.bigint "lf_bigint_18"
    t.bigint "lf_bigint_19"
    t.bigint "lf_bigint_20"
    t.bigint "lf_bigint_21"
    t.bigint "lf_bigint_22"
    t.bigint "lf_bigint_23"
    t.bigint "lf_bigint_24"
    t.bigint "lf_bigint_25"
    t.bigint "lf_bigint_26"
    t.bigint "lf_bigint_27"
    t.bigint "lf_bigint_28"
    t.bigint "lf_bigint_29"
    t.bigint "lf_bigint_30"
    t.bigint "gf_lf_bigint_01"
    t.bigint "gf_lf_bigint_02"
    t.bigint "gf_lf_bigint_03"
    t.bigint "gf_lf_bigint_04"
    t.bigint "gf_lf_bigint_05"
    t.bigint "gf_lf_bigint_06"
    t.bigint "gf_lf_bigint_07"
    t.bigint "gf_lf_bigint_08"
    t.bigint "gf_lf_bigint_09"
    t.bigint "gf_lf_bigint_10"
    t.text "gf_text_01"
    t.text "gf_text_02"
    t.text "gf_text_03"
    t.text "gf_text_04"
    t.text "gf_text_05"
    t.text "gf_text_06"
    t.text "gf_text_07"
    t.text "gf_text_08"
    t.text "gf_text_09"
    t.text "gf_text_10"
    t.bigint "gf_int_01"
    t.bigint "gf_int_02"
    t.bigint "gf_int_03"
    t.bigint "gf_int_04"
    t.bigint "gf_int_05"
    t.bigint "gf_int_06"
    t.bigint "gf_int_07"
    t.bigint "gf_int_08"
    t.bigint "gf_int_09"
    t.bigint "gf_int_10"
    t.decimal "gf_decimal_01", precision: 10, scale: 2
    t.decimal "gf_decimal_02", precision: 10, scale: 2
    t.decimal "gf_decimal_03", precision: 10, scale: 2
    t.decimal "gf_decimal_04", precision: 10, scale: 2
    t.decimal "gf_decimal_05", precision: 10, scale: 2
    t.decimal "gf_decimal_06", precision: 10, scale: 2
    t.decimal "gf_decimal_07", precision: 10, scale: 2
    t.decimal "gf_decimal_08", precision: 10, scale: 2
    t.decimal "gf_decimal_09", precision: 10, scale: 2
    t.decimal "gf_decimal_10", precision: 10, scale: 2
    t.string "gf_string_01"
    t.string "gf_string_02"
    t.string "gf_string_03"
    t.string "gf_string_04"
    t.string "gf_string_05"
    t.string "gf_string_06"
    t.string "gf_string_07"
    t.string "gf_string_08"
    t.string "gf_string_09"
    t.string "gf_string_10"
    t.string "gf_string_11"
    t.string "gf_string_12"
    t.string "gf_string_13"
    t.string "gf_string_14"
    t.string "gf_string_15"
    t.string "gf_string_16"
    t.string "gf_string_17"
    t.string "gf_string_18"
    t.string "gf_string_19"
    t.string "gf_string_20"
    t.string "gf_string_21"
    t.string "gf_string_22"
    t.string "gf_string_23"
    t.string "gf_string_24"
    t.string "gf_string_25"
    t.string "gf_string_26"
    t.string "gf_string_27"
    t.string "gf_string_28"
    t.string "gf_string_29"
    t.string "gf_string_30"
    t.datetime "gf_date_01"
    t.datetime "gf_date_02"
    t.datetime "gf_date_03"
    t.datetime "gf_date_04"
    t.datetime "gf_date_05"
    t.datetime "gf_date_06"
    t.datetime "gf_date_07"
    t.datetime "gf_date_08"
    t.datetime "gf_date_09"
    t.datetime "gf_date_10"
    t.boolean "gf_boolean_01", default: false
    t.boolean "gf_boolean_02", default: false
    t.boolean "gf_boolean_03", default: false
    t.boolean "gf_boolean_04", default: false
    t.boolean "gf_boolean_05", default: false
    t.boolean "gf_boolean_06", default: false
    t.boolean "gf_boolean_07", default: false
    t.boolean "gf_boolean_08", default: false
    t.boolean "gf_boolean_09", default: false
    t.boolean "gf_boolean_10", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "ticket_id"], name: "index_helpdesk_ticket_additional_data_ticket_id_account_id"
  end

  create_table "helpdesk_ticket_bodies", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "ticket_id"
    t.text "description", limit: 16777215, collation: "utf8mb4_bin"
    t.text "description_html", limit: 16777215, collation: "utf8mb4_bin"
    t.bigint "account_id", null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.text "raw_text", limit: 16777215
    t.text "raw_html", limit: 16777215
    t.text "meta_info", limit: 16777215
    t.integer "version"
    t.index ["account_id", "ticket_id"], name: "index_ticket_bodies_on_account_id_and_ticket_id", unique: true
  end

  create_table "helpdesk_ticket_field_ws_mapping", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "field_id"
    t.integer "position"
    t.integer "workspace_id"
    t.index ["account_id", "field_id", "workspace_id"], name: "index_mapping_on_acc_and_field_and_ws", unique: true
  end

  create_table "helpdesk_ticket_fields", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.string "name"
    t.string "label"
    t.string "label_in_portal"
    t.text "description"
    t.string "field_type"
    t.integer "position"
    t.boolean "required", default: false
    t.boolean "visible_in_portal", default: false
    t.boolean "editable_in_portal", default: false
    t.boolean "required_in_portal", default: false
    t.boolean "required_for_closure", default: false
    t.bigint "flexifield_def_entry_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.text "field_options"
    t.boolean "deleted", default: false
    t.boolean "default", default: false
    t.bigint "level"
    t.bigint "parent_id"
    t.string "prefered_ff_col"
    t.bigint "import_id"
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.integer "workspace_id", default: 2
    t.integer "state", limit: 1, default: 1
    t.index ["account_id", "field_type", "position"], name: "index_tkt_flds_on_account_id_and_field_type_and_position"
    t.index ["account_id", "name", "workspace_id"], name: "index_helpdesk_ticket_fields_on_account_id_and_name_ws", unique: true
    t.index %w(account_id workspace_id api_name), name: 'index_helpdesk_ticket_fields_on_account_id_ws_apiname', unique: true
  end

  create_table "helpdesk_ticket_issues", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.integer "ticket_id"
    t.integer "issue_id"
    t.index ["issue_id"], name: "index_helpdesk_ticket_issues_on_issue_id"
    t.index ["ticket_id"], name: "index_helpdesk_ticket_issues_on_ticket_id"
  end

  create_table "helpdesk_ticket_ms_values", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "ticket_id"
    t.bigint "account_id", null: false
    t.json "multi_dropdown_data"
    t.index ["account_id", "ticket_id"], name: "index_helpdesk_ticket_ms_values_ticket_id_account_id"
  end

  create_table "helpdesk_ticket_responders", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "ticket_id", null: false
    t.bigint "object_id", null: false
    t.integer "object_type", default: 1
    t.index %w[account_id ticket_id object_id object_type], name: "index_on_account_id_ticket_id_object_id_and_object_type", unique: true
    t.index %w[account_id ticket_id object_id], name: "index_on_account_id_ticket_id_object_id", unique: true
  end

  create_table "helpdesk_ticket_states", primary_key: %w[account_id id], id: false, options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "ticket_id"
    t.datetime "opened_at"
    t.datetime "pending_since"
    t.datetime "resolved_at"
    t.datetime "closed_at"
    t.datetime "first_assigned_at"
    t.datetime "assigned_at"
    t.datetime "first_response_time"
    t.datetime "requester_responded_at"
    t.datetime "agent_responded_at"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.boolean "group_escalated", default: false
    t.integer "inbound_count", default: 1
    t.bigint "account_id"
    t.datetime "status_updated_at"
    t.datetime "sla_timer_stopped_at"
    t.integer "outbound_count", default: 0
    t.float "avg_response_time"
    t.integer "first_resp_time_by_bhrs"
    t.integer "resolution_time_by_bhrs"
    t.float "avg_response_time_by_bhrs"
    t.float "avg_agent_response_time_by_bhrs"
    t.datetime "resolution_time_updated_at"
    t.datetime "acknowledged_at"
    t.boolean "fr_response_sla_violated", default: false
    t.boolean "sla_violated", default: false
    t.index ["account_id", "ticket_id"], name: "index_helpdesk_ticket_states_on_account_and_ticket", unique: true
    t.index ["id"], name: "helpdesk_ticket_states_id"
  end

  create_table "helpdesk_ticket_statuses", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "status_id"
    t.string "name"
    t.string "customer_display_name"
    t.boolean "stop_sla_timer", default: false
    t.boolean "deleted", default: false
    t.boolean "is_default", default: false
    t.bigint "account_id"
    t.bigint "ticket_field_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "position"
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.index ["account_id", "name"], name: "index_helpdesk_ticket_statuses_on_account_id_and_name", unique: true
    t.index ["account_id"], name: "index_helpdesk_ticket_statuses_on_account_id"
    t.index ["ticket_field_id", "status_id"], name: "index_helpdesk_ticket_statuses_on_ticket_field_id_and_status_id", unique: true
    t.index ["account_id", "api_name"], name: "index_helpdesk_ticket_statuses_on_accid_apiname", unique: true
  end

  create_table "helpdesk_ticket_text_field_data", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "ticket_id"
    t.bigint "account_id", null: false
    t.text "cpf_01", collation: "utf8mb4_bin"
    t.text "cpf_02", collation: "utf8mb4_bin"
    t.text "cpf_03", collation: "utf8mb4_bin"
    t.text "cpf_04", collation: "utf8mb4_bin"
    t.text "cpf_05", collation: "utf8mb4_bin"
    t.text "cpf_06", collation: "utf8mb4_bin"
    t.text "cpf_07", collation: "utf8mb4_bin"
    t.text "cpf_08", collation: "utf8mb4_bin"
    t.text "cpf_09", collation: "utf8mb4_bin"
    t.text "cpf_10", collation: "utf8mb4_bin"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.json "text_blob"
    t.json "paragraph_blob"
    t.index ["account_id", "ticket_id"], name: "index_helpdesk_ticket_text_field_data_ticket_id_account_id"
  end

  create_table "helpdesk_tickets", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "requester_id"
    t.bigint "responder_id"
    t.bigint "status", default: 1
    t.integer "source", default: 0
    t.boolean "spam", default: false
    t.boolean "deleted", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "account_id", null: false
    t.string "subject", collation: "utf8mb4_bin"
    t.bigint "display_id"
    t.bigint "owner_id"
    t.bigint "group_id"
    t.datetime "due_by"
    t.datetime "frDueBy"
    t.boolean "isescalated", default: false
    t.bigint "priority", default: 1
    t.boolean "fr_escalated", default: false
    t.string "to_email"
    t.bigint "email_config_id"
    t.text "cc_email"
    t.bigint "import_id"
    t.string "ticket_type"
    t.integer "urgency", limit: 2, default: 1
    t.integer "impact", limit: 2, default: 1
    t.bigint "department_id_value"
    t.string "category"
    t.string "sub_category"
    t.string "item_category"
    t.integer "workspace_id", default: 2
    t.index ["account_id", "category", "created_at"], name: "index_account_id_category_and_created_at"
    t.index ["account_id", "created_at", "workspace_id", "id"], name: "index_accid_created_workspace_id_and_id"
    t.index ["account_id", "department_id_value", "created_at"], name: "index_account_id_department_id_and_created_at"
    t.index ["account_id", "display_id"], name: "index_helpdesk_tickets_on_account_id_and_display_id", unique: true
    t.index ["account_id", "due_by", "workspace_id", "id"], name: "index_accid_due_by_workspace_id_and_id"
    t.index ["account_id", "group_id", "created_at"], name: "index_account_id_group_id_and_created_at"
    t.index ["account_id", "group_id", "status", "updated_at"], name: "id_account_id_group_id_status_updated_at"
    t.index ["account_id", "requester_id", "updated_at"], name: "index_account_id_requester_id_and_updated_at"
    t.index ["account_id", "responder_id", "created_at", "status"], name: "index_account_id_responder_id_status_and_created_at"
    t.index ["account_id", "status", "created_at", "workspace_id"], name: "index_status_account_id_created_and_workspace_id"
    t.index ["account_id", "status", "workspace_id", "created_at"], name: "index_status_account_id_and_workspace_id_created_desc", order: { created_at: :desc }
    t.index ["account_id", "updated_at", "workspace_id", "id"], name: "index_accid_updated_at_workspace_id_and_id"
    t.index ["account_id", "workspace_id", "spam", "deleted", "updated_at"], name: "idx_account_id_workspace_id_spam_deleted_updated_at"
    t.index ["import_id", "account_id"], name: "index_helpdesk_tickets_on_account_id_and_import_id", unique: true
  end

  create_table "helpdesk_time_sheet_field_data", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "time_sheet_id", null: false
    t.bigint "time_sheet_form_id", null: false
    t.bigint "account_id", null: false
    t.integer "cf_number01"
    t.integer "cf_number02"
    t.integer "cf_number03"
    t.integer "cf_number04"
    t.integer "cf_number05"
    t.integer "cf_number06"
    t.integer "cf_number07"
    t.integer "cf_number08"
    t.integer "cf_number09"
    t.integer "cf_number10"
    t.integer "cf_number11"
    t.integer "cf_number12"
    t.integer "cf_number13"
    t.integer "cf_number14"
    t.integer "cf_number15"
    t.bigint "cf_bigint01"
    t.bigint "cf_bigint02"
    t.bigint "cf_bigint03"
    t.bigint "cf_bigint04"
    t.bigint "cf_bigint05"
    t.bigint "cf_bigint06"
    t.bigint "cf_bigint07"
    t.bigint "cf_bigint08"
    t.bigint "cf_bigint09"
    t.bigint "cf_bigint10"
    t.bigint "cf_bigint11"
    t.bigint "cf_bigint12"
    t.bigint "cf_bigint13"
    t.bigint "cf_bigint14"
    t.bigint "cf_bigint15"
    t.decimal "cf_decimal01", precision: 10, scale: 2
    t.decimal "cf_decimal02", precision: 10, scale: 2
    t.decimal "cf_decimal03", precision: 10, scale: 2
    t.decimal "cf_decimal04", precision: 10, scale: 2
    t.decimal "cf_decimal05", precision: 10, scale: 2
    t.decimal "cf_decimal06", precision: 10, scale: 2
    t.decimal "cf_decimal07", precision: 10, scale: 2
    t.decimal "cf_decimal08", precision: 10, scale: 2
    t.decimal "cf_decimal09", precision: 10, scale: 2
    t.decimal "cf_decimal10", precision: 10, scale: 2
    t.datetime "cf_date01"
    t.datetime "cf_date02"
    t.datetime "cf_date03"
    t.datetime "cf_date04"
    t.datetime "cf_date05"
    t.datetime "cf_date06"
    t.datetime "cf_date07"
    t.datetime "cf_date08"
    t.datetime "cf_date09"
    t.datetime "cf_date10"
    t.boolean "cf_boolean01", default: false
    t.boolean "cf_boolean02", default: false
    t.boolean "cf_boolean03", default: false
    t.boolean "cf_boolean04", default: false
    t.boolean "cf_boolean05", default: false
    t.boolean "cf_boolean06", default: false
    t.boolean "cf_boolean07", default: false
    t.boolean "cf_boolean08", default: false
    t.boolean "cf_boolean09", default: false
    t.boolean "cf_boolean10", default: false
    t.boolean "cf_boolean11", default: false
    t.boolean "cf_boolean12", default: false
    t.boolean "cf_boolean13", default: false
    t.boolean "cf_boolean14", default: false
    t.boolean "cf_boolean15", default: false
    t.index ["account_id", "time_sheet_id"], name: "index_timesheet_field_data_on_account_id_and_timesheet_id"
  end

  create_table "helpdesk_time_sheet_text_field_data", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "time_sheet_id", null: false
    t.bigint "time_sheet_form_id", null: false
    t.bigint "account_id", null: false
    t.json "blob"
    t.index ["account_id", "time_sheet_id"], name: "index_timesheet_text_field_data_on_account_id_and_timesheet_id"
  end

  create_table "helpdesk_time_sheets", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.datetime "start_time"
    t.bigint "time_spent"
    t.boolean "timer_running", default: false
    t.boolean "billable", default: true
    t.bigint "user_id"
    t.text "note"
    t.bigint "account_id", null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.datetime "executed_at"
    t.bigint "workable_id"
    t.string "workable_type", default: "Helpdesk::Ticket"
    t.bigint "it_task_id"
    t.index ["account_id", "user_id", "executed_at"], name: "index_helpdesk_time_sheets_on_account_id_user_id_executed_at"
    t.index ["account_id", "workable_type", "workable_id"], name: "index_helpdesk_sheets_on_workable_account"
  end

  create_table "imap_mailboxes", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "email_config_id"
    t.bigint "account_id"
    t.string "server_name"
    t.string "user_name"
    t.text "password"
    t.integer "port"
    t.string "authentication"
    t.boolean "use_ssl"
    t.string "folder"
    t.boolean "delete_from_server"
    t.boolean "enabled", default: true
    t.integer "timeout"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "error_type", limit: 2
    t.index ["account_id", "email_config_id"], name: "index_mailboxes_on_account_id_email_config_id"
  end

  create_table "installed_applications", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "application_id"
    t.bigint "account_id"
    t.text "configs"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "application_id"], name: "index_installed_applications_on_account_id_and_application_id"
  end

  create_table "integrated_resources", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "installed_application_id"
    t.string "remote_integratable_id"
    t.bigint "local_integratable_id"
    t.string "local_integratable_type"
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.text "config_data"
    t.index ["account_id", "installed_application_id", "local_integratable_id", "local_integratable_type"], name: "index_on_account_and_inst_app_and_local_int_id_and_type"
    t.index ["account_id", "installed_application_id", "remote_integratable_id"], name: "index_on_account_and_inst_app_and_remote_int_id", length: { remote_integratable_id: 30 }
    t.index %w(account_id local_integratable_id local_integratable_type), name: "index_integrated_resources_on_acc_id_local_id_local_type"
  end

  create_table "integration_tasks", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "it_task_id"
    t.bigint "integration_task_id"
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "integration_type"
    t.index ["account_id", "it_task_id", "integration_type"], name: "index_integration_tasks_account_task_type", unique: true
  end

  create_table "integrations_user_credentials", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "installed_application_id"
    t.bigint "user_id"
    t.text "auth_info"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "account_id"
    t.string "remote_user_id"
    t.index ["account_id", "installed_application_id", "remote_user_id"], name: "index_on_account_and_installed_app_and_remote_user_id", unique: true
    t.index ["account_id", "installed_application_id", "user_id"], name: "index_on_account_and_installed_app_and_user_id", unique: true
  end

  create_table "itam_migrations", id: { type: :bigint, unsigned: true }, options: "ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci", force: :cascade do |t|
    t.string "batch_id", limit: 36, null: false
    t.bigint "account_id", null: false
    t.integer "migration_type", limit: 1, null: false
    t.integer "status", limit: 1, default: 0, null: false
    t.datetime "started_at", precision: nil
    t.datetime "completed_at", precision: nil
    t.json "error_info"
    t.json "request_info"
    t.json "snapshot_before"
    t.json "snapshot_after"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index %w[account_id], name: 'index_itam_migrations_on_account_id'
    t.index %w[batch_id status], name: 'index_itam_migrations_on_batch_id_status'
  end

  create_table "item_access_mappings", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "item_id", null: false
    t.bigint "accessible_id", null: false
    t.integer "accessible_type", limit: 1, null: false
    t.bigint "account_id", null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "item_id", "accessible_id", "accessible_type"], name: "index_item_access_mappings_on_account_item_accessible_id_type", unique: true
  end

  create_table "itil_ad_users", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "user_id"
    t.bigint "domain_id"
    t.string "login_name"
    t.string "guid"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.boolean "admin", default: false
    t.index ["account_id", "user_id"], name: "index_itil_ad_users_on_account_id_user_id"
    t.index ["domain_id", "account_id", "login_name"], name: "index_itil_ad_users_on_account_id_domain_id_name", unique: true
    t.index ["guid", "account_id", "domain_id"], name: "index_itil_ad_users_on_account_id_guid_domain", unique: true
  end

  create_table "itil_approvals", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "user_id"
    t.bigint "member_id"
    t.bigint "account_id"
    t.integer "approval_status"
    t.bigint "approvable_id"
    t.string "approvable_type"
    t.string "token"
    t.boolean "deleted"
    t.text "remark"
    t.datetime "last_reminded_at"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.datetime "triggered_at"
    t.bigint "delegatee_id"
    t.integer "level_id", limit: 2, default: 1
    t.integer "approval_type", limit: 2
    t.bigint "service_id"
    t.index %w(account_id service_id approvable_id approvable_type), name: 'index_account_id_service_id_approvable_id_approvable_type', unique: true
    t.index ["account_id", "approvable_id", "approvable_type"], name: "index_itil_approvals_on_account_member_approvable"
    t.index ["account_id", "level_id", "approvable_id", "approvable_type"], name: "index_itil_approvals_on_account_member_approvable_level"
    t.index %w(account_id service_id id), name: "index_service_id_accid_id"
    t.index ["delegatee_id", "account_id"], name: "index_itil_approvals_on_delegatee_id_and_account_id"
    t.index ["member_id", "account_id"], name: "index_itil_approvals_on_member_id_and_account_id"
  end

  create_table "itil_asset_plans", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.integer "size"
    t.decimal "amount", precision: 10, scale: 2
    t.datetime "created_at"
    t.datetime "updated_at"
    t.boolean "classic", default: false
  end

  create_table "itil_attachments", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false
    t.text "description"
    t.string "content_file_name", collation: "utf8mb4_bin"
    t.string "content_content_type"
    t.bigint "content_file_size"
    t.integer "content_updated_at"
    t.bigint "attachable_id"
    t.string "attachable_type"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.text "attachment_data"
    t.string "parent_type"
    t.index %w(account_id attachable_id attachable_type parent_type), name: 'index_itil_attachments_on_account_attachable_parent'
    t.index ["account_id", "attachable_id", "attachable_type"], name: "index_itil_attachments_on_account_and_attachable"
  end

  create_table "itil_backout_plans", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "change_id"
    t.bigint "user_id"
    t.bigint "account_id"
    t.text "description", collation: "utf8mb4_bin"
    t.text "description_html", collation: "utf8mb4_bin"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "change_id"], name: "index_itil_backout_plans_on_account_id_change_id", unique: true
  end

  create_table "itil_build_plans", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "release_id"
    t.bigint "user_id"
    t.bigint "account_id"
    t.text "description"
    t.text "description_html"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "release_id"], name: "index_itil_build_plan_on_account_id_release_id", unique: true
  end

  create_table "itil_business_objects", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "lego_entity_id", null: false
    t.string "title"
    t.string "description", limit: 1000
    t.bigint "last_updated_user_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.boolean "id_field", default: false
    t.integer "workspace_id", default: 2
    t.string "api_name", limit: 255
    t.bigint "created_by"
    t.index ["account_id", "workspace_id", "title"], name: "index_itil_business_object_on_accid_wsid_title", unique: true
    t.index ["account_id", "workspace_id", "api_name"], name: "index_itil_business_objects_on_accid_wsid_apiname", unique: true
  end

  create_table "itil_cg_configs", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "token"
    t.text "config"
    t.integer "status"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_itil_cg_configs_on_account_id", unique: true
  end

  create_table "itil_cg_resources", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "object", null: false
    t.text "metadata", null: false
    t.text "metadata_history", null: false
    t.integer "version", null: false
    t.integer "schema_synced", default: 0
    t.integer "custom_field_count", default: 0
    t.integer "lock_version", default: 0
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "object"], name: "index_itil_cg_resources_on_account_id_and_object", unique: true
    t.index ["lock_version"], name: "index_itil_cg_resources_on_lock_version"
  end

  create_table "itil_change_additional_data", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "change_id", null: false
    t.bigint "account_id", null: false
    t.bigint "lf_bigint_01"
    t.bigint "lf_bigint_02"
    t.bigint "lf_bigint_03"
    t.bigint "lf_bigint_04"
    t.bigint "lf_bigint_05"
    t.bigint "lf_bigint_06"
    t.bigint "lf_bigint_07"
    t.bigint "lf_bigint_08"
    t.bigint "lf_bigint_09"
    t.bigint "lf_bigint_10"
    t.bigint "lf_bigint_11"
    t.bigint "lf_bigint_12"
    t.bigint "lf_bigint_13"
    t.bigint "lf_bigint_14"
    t.bigint "lf_bigint_15"
    t.bigint "lf_bigint_16"
    t.bigint "lf_bigint_17"
    t.bigint "lf_bigint_18"
    t.bigint "lf_bigint_19"
    t.bigint "lf_bigint_20"
    t.bigint "lf_bigint_21"
    t.bigint "lf_bigint_22"
    t.bigint "lf_bigint_23"
    t.bigint "lf_bigint_24"
    t.bigint "lf_bigint_25"
    t.bigint "lf_bigint_26"
    t.bigint "lf_bigint_27"
    t.bigint "lf_bigint_28"
    t.bigint "lf_bigint_29"
    t.bigint "lf_bigint_30"
    t.bigint "gf_lf_bigint_01"
    t.bigint "gf_lf_bigint_02"
    t.bigint "gf_lf_bigint_03"
    t.bigint "gf_lf_bigint_04"
    t.bigint "gf_lf_bigint_05"
    t.bigint "gf_lf_bigint_06"
    t.bigint "gf_lf_bigint_07"
    t.bigint "gf_lf_bigint_08"
    t.bigint "gf_lf_bigint_09"
    t.bigint "gf_lf_bigint_10"
    t.text "gf_text_01"
    t.text "gf_text_02"
    t.text "gf_text_03"
    t.text "gf_text_04"
    t.text "gf_text_05"
    t.text "gf_text_06"
    t.text "gf_text_07"
    t.text "gf_text_08"
    t.text "gf_text_09"
    t.text "gf_text_10"
    t.bigint "gf_long_01"
    t.bigint "gf_long_02"
    t.bigint "gf_long_03"
    t.bigint "gf_long_04"
    t.bigint "gf_long_05"
    t.bigint "gf_long_06"
    t.bigint "gf_long_07"
    t.bigint "gf_long_08"
    t.bigint "gf_long_09"
    t.bigint "gf_long_10"
    t.decimal "gf_decimal_01", precision: 10, scale: 2
    t.decimal "gf_decimal_02", precision: 10, scale: 2
    t.decimal "gf_decimal_03", precision: 10, scale: 2
    t.decimal "gf_decimal_04", precision: 10, scale: 2
    t.decimal "gf_decimal_05", precision: 10, scale: 2
    t.decimal "gf_decimal_06", precision: 10, scale: 2
    t.decimal "gf_decimal_07", precision: 10, scale: 2
    t.decimal "gf_decimal_08", precision: 10, scale: 2
    t.decimal "gf_decimal_09", precision: 10, scale: 2
    t.decimal "gf_decimal_10", precision: 10, scale: 2
    t.string "gf_string_01"
    t.string "gf_string_02"
    t.string "gf_string_03"
    t.string "gf_string_04"
    t.string "gf_string_05"
    t.string "gf_string_06"
    t.string "gf_string_07"
    t.string "gf_string_08"
    t.string "gf_string_09"
    t.string "gf_string_10"
    t.string "gf_string_11"
    t.string "gf_string_12"
    t.string "gf_string_13"
    t.string "gf_string_14"
    t.string "gf_string_15"
    t.string "gf_string_16"
    t.string "gf_string_17"
    t.string "gf_string_18"
    t.string "gf_string_19"
    t.string "gf_string_20"
    t.string "gf_string_21"
    t.string "gf_string_22"
    t.string "gf_string_23"
    t.string "gf_string_24"
    t.string "gf_string_25"
    t.string "gf_string_26"
    t.string "gf_string_27"
    t.string "gf_string_28"
    t.string "gf_string_29"
    t.string "gf_string_30"
    t.datetime "gf_datetime_01"
    t.datetime "gf_datetime_02"
    t.datetime "gf_datetime_03"
    t.datetime "gf_datetime_04"
    t.datetime "gf_datetime_05"
    t.datetime "gf_datetime_06"
    t.datetime "gf_datetime_07"
    t.datetime "gf_datetime_08"
    t.datetime "gf_datetime_09"
    t.datetime "gf_datetime_10"
    t.boolean "gf_boolean_01", default: false
    t.boolean "gf_boolean_02", default: false
    t.boolean "gf_boolean_03", default: false
    t.boolean "gf_boolean_04", default: false
    t.boolean "gf_boolean_05", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "change_id"], name: "index_itil_change_additional_data_change_id_account_id"
  end

  create_table "itil_change_analysis_plans", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "field_id", null: false
    t.text "description", collation: "utf8mb4_bin"
    t.text "description_html", collation: "utf8mb4_bin"
    t.bigint "change_id", null: false
    t.bigint "account_id", null: false
    t.bigint "user_id", null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "change_id"], name: "itil_change_analysis_plans_change_id"
  end

  create_table "itil_change_bodies", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "change_id"
    t.text "description", limit: 16777215, collation: "utf8mb4_bin"
    t.text "description_html", limit: 16777215, collation: "utf8mb4_bin"
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "change_id"], name: "index_itil_change_bodies_on_account_id_and_change_id"
  end

  create_table "itil_change_cust_fields", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "change_id"
    t.bigint "account_id"
    t.string "string_ch_01"
    t.string "string_ch_02"
    t.string "string_ch_03"
    t.string "string_ch_04"
    t.string "string_ch_05"
    t.string "string_ch_06"
    t.string "string_ch_07"
    t.string "string_ch_08"
    t.string "string_ch_09"
    t.string "string_ch_10"
    t.string "string_ch_11"
    t.string "string_ch_12"
    t.string "string_ch_13"
    t.string "string_ch_14"
    t.string "string_ch_15"
    t.string "string_ch_16"
    t.string "string_ch_17"
    t.string "string_ch_18"
    t.string "string_ch_19"
    t.string "string_ch_20"
    t.string "string_ch_21"
    t.string "string_ch_22"
    t.string "string_ch_23"
    t.string "string_ch_24"
    t.string "string_ch_25"
    t.string "string_ch_26"
    t.string "string_ch_27"
    t.string "string_ch_28"
    t.string "string_ch_29"
    t.string "string_ch_30"
    t.string "string_ch_31"
    t.string "string_ch_32"
    t.string "string_ch_33"
    t.string "string_ch_34"
    t.string "string_ch_35"
    t.string "string_ch_36"
    t.string "string_ch_37"
    t.string "string_ch_38"
    t.string "string_ch_39"
    t.string "string_ch_40"
    t.string "string_ch_41"
    t.string "string_ch_42"
    t.string "string_ch_43"
    t.string "string_ch_44"
    t.string "string_ch_45"
    t.string "string_ch_46"
    t.string "string_ch_47"
    t.string "string_ch_48"
    t.string "string_ch_49"
    t.string "string_ch_50"
    t.text "text_ch_01"
    t.text "text_ch_02"
    t.text "text_ch_03"
    t.text "text_ch_04"
    t.text "text_ch_05"
    t.text "text_ch_06"
    t.text "text_ch_07"
    t.text "text_ch_08"
    t.text "text_ch_09"
    t.text "text_ch_10"
    t.decimal "decimal_ch_01", precision: 10, scale: 2
    t.decimal "decimal_ch_02", precision: 10, scale: 2
    t.decimal "decimal_ch_03", precision: 10, scale: 2
    t.decimal "decimal_ch_04", precision: 10, scale: 2
    t.decimal "decimal_ch_05", precision: 10, scale: 2
    t.decimal "decimal_ch_06", precision: 10, scale: 2
    t.decimal "decimal_ch_07", precision: 10, scale: 2
    t.decimal "decimal_ch_08", precision: 10, scale: 2
    t.decimal "decimal_ch_09", precision: 10, scale: 2
    t.decimal "decimal_ch_10", precision: 10, scale: 2
    t.datetime "datetime_ch_01"
    t.datetime "datetime_ch_02"
    t.datetime "datetime_ch_03"
    t.datetime "datetime_ch_04"
    t.datetime "datetime_ch_05"
    t.datetime "datetime_ch_06"
    t.datetime "datetime_ch_07"
    t.datetime "datetime_ch_08"
    t.datetime "datetime_ch_09"
    t.datetime "datetime_ch_10"
    t.boolean "boolean_ch_01", default: false
    t.boolean "boolean_ch_02", default: false
    t.boolean "boolean_ch_03", default: false
    t.boolean "boolean_ch_04", default: false
    t.boolean "boolean_ch_05", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "long_ch_01"
    t.bigint "long_ch_02"
    t.bigint "long_ch_03"
    t.bigint "long_ch_04"
    t.bigint "long_ch_05"
    t.bigint "long_ch_06"
    t.bigint "long_ch_07"
    t.bigint "long_ch_08"
    t.bigint "long_ch_09"
    t.bigint "long_ch_10"
    t.index ["account_id", "change_id"], name: "index_itil_change_cust_fields_on_account_id_change_id", unique: true
  end

  create_table "itil_change_events", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.integer "event_type", limit: 3, null: false
    t.text "additional_info"
    t.text "reminder_info"
    t.text "criteria"
    t.index ["account_id"], name: "index_itil_change_events_on_account_id"
  end

  create_table "itil_change_impacts", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "change_id"
    t.bigint "user_id"
    t.bigint "account_id"
    t.text "description", collation: "utf8mb4_bin"
    t.text "description_html", collation: "utf8mb4_bin"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "change_id"], name: "index_itil_change_impacts_on_account_id_change_id", unique: true
  end

  create_table "itil_change_ms_values", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "change_id"
    t.bigint "account_id", null: false
    t.json "multi_dropdown_data"
    t.index ["account_id", "change_id"], name: "index_itil_change_ms_values_change_id_account_id"
  end

  create_table "itil_change_plans", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "change_id"
    t.bigint "user_id"
    t.bigint "account_id"
    t.text "description", collation: "utf8mb4_bin"
    t.text "description_html", collation: "utf8mb4_bin"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "change_id"], name: "index_itil_change_plans_on_account_id_change_id", unique: true
  end

  create_table "itil_change_reasons", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "change_id"
    t.bigint "user_id"
    t.bigint "account_id"
    t.text "description", collation: "utf8mb4_bin"
    t.text "description_html", collation: "utf8mb4_bin"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "change_id"], name: "index_itil_change_reasons_on_account_id_change_id", unique: true
  end

  create_table "itil_change_reviews", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "change_id"
    t.bigint "user_id"
    t.bigint "account_id"
    t.text "description", collation: "utf8mb4_bin"
    t.text "description_html", collation: "utf8mb4_bin"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "change_id"], name: "index_itil_change_reviews_on_account_id_change_id", unique: true
  end

  create_table "itil_change_states", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "change_id"
    t.bigint "account_id"
    t.datetime "assigned_at"
    t.datetime "planning_at"
    t.datetime "approval_at"
    t.datetime "pending_release_at"
    t.datetime "pending_review_at"
    t.datetime "closed_at"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "resolution_time_by_bhrs"
    t.datetime "resolution_time_updated_at"
    t.datetime "sla_timer_stopped_at"
    t.datetime "status_updated_at"
    t.datetime "approval_status_updated_at"
    t.boolean "sla_violated", default: false
    t.index ["account_id", "change_id"], name: "index_itil_problem_states_on_account_id_and_change_id", unique: true
  end

  create_table "itil_change_windows", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.text "name", null: false
    t.text "description"
    t.bigint "change_event_id", null: false
    t.datetime "start_time", null: false
    t.datetime "end_time", null: false
    t.boolean "locked", default: false
    t.json "user_list"
    t.bigint "last_updated_by", null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "workspace_id"
    t.bigint "status_page_ref_id"
    t.json "meta_info"
    t.index ["account_id", "workspace_id", "change_event_id"], name: "index_itil_change_windows_on_acc_ws_and_change_event_id"
  end

  create_table "itil_changes", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "display_id"
    t.bigint "requester_id"
    t.bigint "owner_id"
    t.bigint "group_id"
    t.bigint "release_id"
    t.bigint "account_id"
    t.integer "priority"
    t.integer "impact"
    t.integer "status"
    t.integer "risk"
    t.integer "change_type"
    t.integer "approval_status", default: 4
    t.boolean "deleted", default: false
    t.boolean "trashed", default: false
    t.string "subject", collation: "utf8mb4_bin"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.text "cc_email"
    t.datetime "planned_start_date"
    t.datetime "planned_end_date"
    t.bigint "import_id"
    t.bigint "project_id"
    t.bigint "department_id"
    t.bigint "email_config_id"
    t.string "category"
    t.string "sub_category"
    t.string "item_category"
    t.bigint "wf_event_id"
    t.integer "approval_type", limit: 1
    t.bigint "state_flow_id"
    t.bigint "change_window_id"
    t.integer "planned_effort"
    t.boolean "planned", default: false
    t.integer "workspace_id", default: 2
    t.json "state_traversal"
    t.boolean "is_escalated", null: false, default: false
    t.datetime "due_by"
    t.bigint "business_calendar_id"
    t.bigint "sla_policy_id"
    t.boolean "manual_dueby", null: false, default: false
    t.integer "escalation_level", limit: 1
    t.index ["account_id", "display_id"], name: "index_itil_changes_on_account_id_and_display_id", unique: true
    t.index ["account_id", "group_id"], name: "index_itil_changes_on_account_id_group_id"
    t.index ["account_id", "status", "created_at"], name: "index_itil_changes_on_account_id_and_status_and_created_at"
    t.index ["import_id", "account_id"], name: "itil_changes_on_import_id_account_id"
    t.index ["owner_id", "account_id", "status"], name: "index_itil_changes_on_account_id_and_status_and_owner_id"
    t.index ["project_id", "account_id"], name: "index_itil_changes_on_account_id_and_project_id"
    t.index ["release_id", "account_id"], name: "index_itil_changes_on_account_id_and_release_id"
    t.index ["requester_id", "account_id"], name: "index_itil_changes_on_account_id_and_requester_id"
    t.index %w[wf_event_id account_id], name: "index_itil_changes_on_account_id_and_wf_event_id"
  end

  create_table "itil_credentials", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name"
    t.bigint "last_updated_by"
    t.integer "credential_type", limit: 1, unsigned: true
    t.integer "active", limit: 1, default: 0
    t.text "credential_data"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "workspace_id", default: 2
    t.string "api_name"
    t.bigint "created_by"
    t.index ["account_id", "workspace_id", "api_name"], name: "index_itil_credentials_on_accid_apiname", unique: true
    t.index ["account_id", "workspace_id", "name"], name: "index_itil_credentials_on_accid_ws_id_name", unique: true
  end

  create_table "itil_custom_form_field_ws_mapping", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "field_id"
    t.integer "position"
    t.integer "workspace_id"
    t.index ["account_id", "field_id", "workspace_id"], name: "index_mapping_on_acc_and_field_and_ws", unique: true
  end

  create_table "itil_custom_form_fields", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.string "name"
    t.string "label"
    t.text "description"
    t.boolean "active", default: true
    t.string "type"
    t.string "field_type"
    t.string "column_name"
    t.integer "position"
    t.boolean "required", default: false
    t.boolean "required_for_closure", default: false
    t.text "field_options", collation: "utf8mb4_bin"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.boolean "deleted", default: false
    t.integer "workspace_id", default: 2
    t.index ["account_id", "field_type", "position"], name: "index_itil_custom_form_fields_on_account_id_and_field"
    t.index ["account_id", "type", "name", "workspace_id"], name: "index_itil_custom_form_fields_on_account_id_and_name_and_type_ws", unique: true
    t.index %w(account_id workspace_id type api_name), name: 'index_itil_custom_form_fields_on_accid_ws_type_apiname', unique: true
  end

  create_table "itil_custom_reports", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.text "description"
    t.integer "module_type", limit: 1
    t.text "filter_hash"
    t.text "chart_metrics"
    t.text "attributes_list"
    t.bigint "user_id"
    t.bigint "account_id"
    t.boolean "is_default", default: false
    t.boolean "modified", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "module_type", "is_default"], name: "index_on_accountid_moduletype_isdefault"
    t.index ["account_id", "name", "module_type"], name: "index_itil_custom_reports_on_account_id_and_name_and_module_type", length: { name: 80 }
  end

  create_table "itil_delegations", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "user_id"
    t.bigint "delegatee_id"
    t.text "notes"
    t.bigint "account_id"
    t.datetime "start_date"
    t.datetime "end_date"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "created_by"
    t.index ["delegatee_id", "account_id"], name: "index_itil_delegations_on_delegatee_id_and_account_id"
    t.index ["user_id", "account_id"], name: "index_itil_delegations_on_user_id_and_account_id", unique: true
  end

  create_table "itil_department_users", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "department_id"
    t.bigint "user_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "user_id", "department_id"], name: "index_itil_department_users_on_account_id_department_id_user_id", unique: true
    t.index ["department_id", "account_id"], name: "itil_department_users_on_department_id_account_id"
  end

  create_table "itil_departments", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.text "description"
    t.bigint "account_id"
    t.bigint "head_id"
    t.bigint "prime_user_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.integer "workspace_id"
    t.index %w[account_id api_name], name: "index_itil_dep_on_accid_apiname"
    t.index %w[account_id name], name: "index_itil_departments_on_account_id_name"
    t.index %w[account_id workspace_id api_name], name: "index_itil_departments_on_accid_wkspId_apiname", unique: true
    t.index %w[account_id workspace_id name], name: "index_itil_departments_on_accid_wkspId_name", unique: true
  end

  create_table "itil_domains", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "department_id"
    t.integer "domain_source", limit: 2, default: 1
    t.string "name"
    t.text "description"
    t.string "domain_controller"
    t.datetime "last_discovery_time"
    t.datetime "last_imported_time"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index %w(account_id department_id domain_source), name: "index_itil_domains_on_account_id_department_id_domain_source"
    t.index ["account_id", "domain_source", "name"], name: "index_itil_domains_on_account_id_domain_source_name", unique: true
  end

  create_table "itil_field_choices", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.integer "choice_id", limit: 2, unsigned: true
    t.string "value"
    t.bigint "account_id"
    t.integer "position", limit: 2, unsigned: true
    t.boolean "default", default: false
    t.boolean "visible", default: true
    t.integer "field_type", limit: 1, unsigned: true
    t.datetime "created_at"
    t.datetime "updated_at"
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.index ["account_id", "field_type", "choice_id"], name: "index_itil_field_choices_on_acc_id_and_field_type_and_choice_id", unique: true
    t.index ["account_id", "field_type", "value"], name: "index_itil_field_choices_on_acc_id_and_field_type_and_value", unique: true, length: { value: 50 }
    t.index ["account_id", "field_type", "api_name"], name: "index_itil_field_choices_on_accid_ftype_apiname", unique: true
  end

  create_table "itil_nested_fields", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "custom_form_field_id"
    t.string "name"
    t.string "label"
    t.string "description"
    t.string "column_name"
    t.integer "level"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.boolean "deleted", default: false
    t.string "module_type"
    t.integer "workspace_id", default: 2
    t.string "api_name", limit: 512
    t.bigint "created_by"
    t.bigint "updated_by"
    t.index ["account_id", "module_type", "workspace_id", "name"], name: "index_itil_nested_fields_on_acc_module_type_ws_name", unique: true
    t.index %w(account_id module_type workspace_id api_name), name: 'index_itil_nested_fields_on_acc_module_ws_apiname', unique: true
    t.index ["custom_form_field_id", "account_id"], name: "index_itil_nested_fields_on_account_id_and_field"
  end

  create_table "itil_notes", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.text "body", collation: "utf8mb4_bin"
    t.text "body_html", collation: "utf8mb4_bin"
    t.text "to_emails"
    t.text "cc_emails"
    t.boolean "deleted", default: false
    t.string "notable_type"
    t.bigint "notable_id"
    t.bigint "user_id"
    t.bigint "account_id", null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.text "header_info"
    t.boolean "private", default: true
    t.bigint "import_id"
    t.index ["account_id", "notable_type", "notable_id"], name: "index_itil_notes_on_account_id__and_notable_type_and_notable_id"
  end

  create_table "itil_picklist_values", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "pickable_id"
    t.string "pickable_type"
    t.integer "position"
    t.string "value"
    t.bigint "account_id"
    t.string "api_name", limit: 512
    t.bigint "created_by"
    t.bigint "updated_by"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "display_id", limit: 3
    t.index ["account_id", "display_id"], name: "itil_picklist_values_on_account_id_display_id", unique: true
    t.index %w(account_id pickable_id api_name), name: 'itil_picklist_values_on_accid_pickable_apiname', unique: true
    t.index ["account_id", "pickable_type", "pickable_id"], name: "index_on_itil_picklist_account_id_and_pickable"
  end

  create_table "itil_picklist_ws_mapping", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "field_id"
    t.integer "workspace_id"
    t.text "choice_options"
    t.index ["account_id", "field_id", "workspace_id"], name: "index_mapping_on_acc&field_and_ws", unique: true
  end

  create_table "itil_probes", id: :bigint, unsigned: true, options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.string "name"
    t.boolean "active", default: true
    t.boolean "deleted", default: false
    t.string "version"
    t.string "host_os"
    t.string "host_name"
    t.string "ip_address"
    t.datetime "last_refreshed"
    t.string "persistence_token"
    t.string "single_access_token"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "location_id"
    t.boolean "uninstall_agents", default: false
    t.boolean "disable_agents", default: false
    t.string "serial_number"
    t.integer "configuration_type", default: 1
    t.bigint "ad_user_field_mapping_id", unsigned: true
    t.bigint "managed_by", unsigned: true
    t.boolean "users_imported", default: false
    t.integer "status", limit: 1, default: 2, null: false
    t.text "reports_configuration"
    t.boolean 'is_auto_upgrade_disabled', default: false, null: false
    t.index ["account_id", "ad_user_field_mapping_id"], name: "index_itil_probes_on_account_id_and_ad_user_field_mapping_id"
    t.index ["account_id", "deleted"], name: "index_itil_probes_account_id_and_deleted"
    t.index ["account_id", "single_access_token"], name: "index_itil_probes_on_account_and_single_access_token"
  end

  create_table 'itil_probe_data_trends', primary_key: %w(id account_id), unsigned: true, options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint 'id', null: false, unsigned: true, auto_increment: true
    t.bigint 'account_id', null: false
    t.bigint 'probe_id', null: false
    t.text 'last_error', limit: 1024
    t.string 'version', null: false
    t.text 'crash_error', limit: 1024
    t.integer 'crash_count', default: 0, null: false
    t.datetime 'created_at'
    t.datetime 'updated_at'
    t.index %w[account_id probe_id version], name: 'index_on_account_id_probe_id_version', unique: true
  end

  create_table 'itil_scan_agent_data_trends', primary_key: %w(id account_id), unsigned: true, options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint 'id', null: false, unsigned: true, auto_increment: true
    t.bigint 'account_id', null: false
    t.bigint 'scan_agent_id', null: false
    t.text 'last_error', limit: 1024
    t.string 'version', null: false
    t.text 'crash_error', limit: 1024
    t.integer 'crash_count', default: 0, null: false
    t.datetime 'created_at'
    t.datetime 'updated_at'
    t.index %w[account_id scan_agent_id version], name: 'index_on_account_id_scan_agent_id_version', unique: true
  end

  create_table "itil_problem_additional_data", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "problem_id", null: false
    t.bigint "account_id", null: false
    t.bigint "lf_bigint_01"
    t.bigint "lf_bigint_02"
    t.bigint "lf_bigint_03"
    t.bigint "lf_bigint_04"
    t.bigint "lf_bigint_05"
    t.bigint "lf_bigint_06"
    t.bigint "lf_bigint_07"
    t.bigint "lf_bigint_08"
    t.bigint "lf_bigint_09"
    t.bigint "lf_bigint_10"
    t.bigint "lf_bigint_11"
    t.bigint "lf_bigint_12"
    t.bigint "lf_bigint_13"
    t.bigint "lf_bigint_14"
    t.bigint "lf_bigint_15"
    t.bigint "lf_bigint_16"
    t.bigint "lf_bigint_17"
    t.bigint "lf_bigint_18"
    t.bigint "lf_bigint_19"
    t.bigint "lf_bigint_20"
    t.bigint "lf_bigint_21"
    t.bigint "lf_bigint_22"
    t.bigint "lf_bigint_23"
    t.bigint "lf_bigint_24"
    t.bigint "lf_bigint_25"
    t.bigint "lf_bigint_26"
    t.bigint "lf_bigint_27"
    t.bigint "lf_bigint_28"
    t.bigint "lf_bigint_29"
    t.bigint "lf_bigint_30"
    t.bigint "gf_lf_bigint_01"
    t.bigint "gf_lf_bigint_02"
    t.bigint "gf_lf_bigint_03"
    t.bigint "gf_lf_bigint_04"
    t.bigint "gf_lf_bigint_05"
    t.bigint "gf_lf_bigint_06"
    t.bigint "gf_lf_bigint_07"
    t.bigint "gf_lf_bigint_08"
    t.bigint "gf_lf_bigint_09"
    t.bigint "gf_lf_bigint_10"
    t.text "gf_text_01"
    t.text "gf_text_02"
    t.text "gf_text_03"
    t.text "gf_text_04"
    t.text "gf_text_05"
    t.text "gf_text_06"
    t.text "gf_text_07"
    t.text "gf_text_08"
    t.text "gf_text_09"
    t.text "gf_text_10"
    t.bigint "gf_long_01"
    t.bigint "gf_long_02"
    t.bigint "gf_long_03"
    t.bigint "gf_long_04"
    t.bigint "gf_long_05"
    t.bigint "gf_long_06"
    t.bigint "gf_long_07"
    t.bigint "gf_long_08"
    t.bigint "gf_long_09"
    t.bigint "gf_long_10"
    t.decimal "gf_decimal_01", precision: 10, scale: 2
    t.decimal "gf_decimal_02", precision: 10, scale: 2
    t.decimal "gf_decimal_03", precision: 10, scale: 2
    t.decimal "gf_decimal_04", precision: 10, scale: 2
    t.decimal "gf_decimal_05", precision: 10, scale: 2
    t.decimal "gf_decimal_06", precision: 10, scale: 2
    t.decimal "gf_decimal_07", precision: 10, scale: 2
    t.decimal "gf_decimal_08", precision: 10, scale: 2
    t.decimal "gf_decimal_09", precision: 10, scale: 2
    t.decimal "gf_decimal_10", precision: 10, scale: 2
    t.datetime "gf_datetime_01"
    t.datetime "gf_datetime_02"
    t.datetime "gf_datetime_03"
    t.datetime "gf_datetime_04"
    t.datetime "gf_datetime_05"
    t.datetime "gf_datetime_06"
    t.datetime "gf_datetime_07"
    t.datetime "gf_datetime_08"
    t.datetime "gf_datetime_09"
    t.datetime "gf_datetime_10"
    t.string "gf_string_01"
    t.string "gf_string_02"
    t.string "gf_string_03"
    t.string "gf_string_04"
    t.string "gf_string_05"
    t.string "gf_string_06"
    t.string "gf_string_07"
    t.string "gf_string_08"
    t.string "gf_string_09"
    t.string "gf_string_10"
    t.string "gf_string_11"
    t.string "gf_string_12"
    t.string "gf_string_13"
    t.string "gf_string_14"
    t.string "gf_string_15"
    t.string "gf_string_16"
    t.string "gf_string_17"
    t.string "gf_string_18"
    t.string "gf_string_19"
    t.string "gf_string_20"
    t.string "gf_string_21"
    t.string "gf_string_22"
    t.string "gf_string_23"
    t.string "gf_string_24"
    t.string "gf_string_25"
    t.string "gf_string_26"
    t.string "gf_string_27"
    t.string "gf_string_28"
    t.string "gf_string_29"
    t.string "gf_string_30"
    t.boolean "gf_boolean_01", default: false
    t.boolean "gf_boolean_02", default: false
    t.boolean "gf_boolean_03", default: false
    t.boolean "gf_boolean_04", default: false
    t.boolean "gf_boolean_05", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "problem_id"], name: "index_itil_problem_additional_data_problem_id_account_id"
  end

  create_table "itil_problem_articles", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "problem_id"
    t.bigint "account_id"
    t.bigint "article_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "problem_id"], name: "index_itil_problem_articles_on_account_id_problem_id"
    t.index ["article_id", "account_id"], name: "index_itil_problem_articles_on_account_id_article_id"
  end

  create_table "itil_problem_bodies", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "problem_id"
    t.text "description", limit: 16777215, collation: "utf8mb4_bin"
    t.text "description_html", limit: 16777215, collation: "utf8mb4_bin"
    t.bigint "account_id", null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "problem_id"], name: "index_itil_problem_bodies_on_account_id_and_problem_id", unique: true
  end

  create_table "itil_problem_causes", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "problem_id"
    t.bigint "user_id"
    t.bigint "account_id"
    t.text "description", collation: "utf8mb4_bin"
    t.text "description_html", collation: "utf8mb4_bin"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "problem_id"], name: "index_itil_problem_causes_on_account_id_problem_id", unique: true
  end

  create_table "itil_problem_cust_fields", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "problem_id"
    t.bigint "account_id", null: false
    t.string "string_pr_01"
    t.string "string_pr_02"
    t.string "string_pr_03"
    t.string "string_pr_04"
    t.string "string_pr_05"
    t.string "string_pr_06"
    t.string "string_pr_07"
    t.string "string_pr_08"
    t.string "string_pr_09"
    t.string "string_pr_10"
    t.string "string_pr_11"
    t.string "string_pr_12"
    t.string "string_pr_13"
    t.string "string_pr_14"
    t.string "string_pr_15"
    t.string "string_pr_16"
    t.string "string_pr_17"
    t.string "string_pr_18"
    t.string "string_pr_19"
    t.string "string_pr_20"
    t.string "string_pr_21"
    t.string "string_pr_22"
    t.string "string_pr_23"
    t.string "string_pr_24"
    t.string "string_pr_25"
    t.string "string_pr_26"
    t.string "string_pr_27"
    t.string "string_pr_28"
    t.string "string_pr_29"
    t.string "string_pr_30"
    t.string "string_pr_31"
    t.string "string_pr_32"
    t.string "string_pr_33"
    t.string "string_pr_34"
    t.string "string_pr_35"
    t.string "string_pr_36"
    t.string "string_pr_37"
    t.string "string_pr_38"
    t.string "string_pr_39"
    t.string "string_pr_40"
    t.string "string_pr_41"
    t.string "string_pr_42"
    t.string "string_pr_43"
    t.string "string_pr_44"
    t.string "string_pr_45"
    t.string "string_pr_46"
    t.string "string_pr_47"
    t.string "string_pr_48"
    t.string "string_pr_49"
    t.string "string_pr_50"
    t.text "text_pr_01"
    t.text "text_pr_02"
    t.text "text_pr_03"
    t.text "text_pr_04"
    t.text "text_pr_05"
    t.text "text_pr_06"
    t.text "text_pr_07"
    t.text "text_pr_08"
    t.text "text_pr_09"
    t.text "text_pr_10"
    t.decimal "decimal_pr_01", precision: 10, scale: 2
    t.decimal "decimal_pr_02", precision: 10, scale: 2
    t.decimal "decimal_pr_03", precision: 10, scale: 2
    t.decimal "decimal_pr_04", precision: 10, scale: 2
    t.decimal "decimal_pr_05", precision: 10, scale: 2
    t.decimal "decimal_pr_06", precision: 10, scale: 2
    t.decimal "decimal_pr_07", precision: 10, scale: 2
    t.decimal "decimal_pr_08", precision: 10, scale: 2
    t.decimal "decimal_pr_09", precision: 10, scale: 2
    t.decimal "decimal_pr_10", precision: 10, scale: 2
    t.datetime "datetime_pr_01"
    t.datetime "datetime_pr_02"
    t.datetime "datetime_pr_03"
    t.datetime "datetime_pr_04"
    t.datetime "datetime_pr_05"
    t.datetime "datetime_pr_06"
    t.datetime "datetime_pr_07"
    t.datetime "datetime_pr_08"
    t.datetime "datetime_pr_09"
    t.datetime "datetime_pr_10"
    t.boolean "boolean_pr_01", default: false
    t.boolean "boolean_pr_02", default: false
    t.boolean "boolean_pr_03", default: false
    t.boolean "boolean_pr_04", default: false
    t.boolean "boolean_pr_05", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "long_pr_01"
    t.bigint "long_pr_02"
    t.bigint "long_pr_03"
    t.bigint "long_pr_04"
    t.bigint "long_pr_05"
    t.bigint "long_pr_06"
    t.bigint "long_pr_07"
    t.bigint "long_pr_08"
    t.bigint "long_pr_09"
    t.bigint "long_pr_10"
    t.index ["account_id", "problem_id"], name: "index_itil_problem_cust_fields_on_account_id_problem_id", unique: true
  end

  create_table "itil_problem_impacts", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "problem_id"
    t.bigint "user_id"
    t.bigint "account_id"
    t.text "description", collation: "utf8mb4_bin"
    t.text "description_html", collation: "utf8mb4_bin"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "problem_id"], name: "index_itil_problem_impacts_on_account_id_problem_id", unique: true
  end

  create_table "itil_problem_states", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "problem_id"
    t.bigint "account_id", null: false
    t.datetime "assigned_at"
    t.datetime "change_requested_at"
    t.datetime "closed_at"
    t.datetime "reopened_at"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.datetime "status_updated_at"
    t.integer "resolution_time_by_bhrs"
    t.datetime "resolution_time_updated_at"
    t.datetime "sla_timer_stopped_at"
    t.boolean "sla_violated", default: false
    t.index ["account_id", "problem_id"], name: "index_itil_problem_states_on_account_id_problem_id", unique: true
  end

  create_table "itil_problem_symptoms", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "problem_id"
    t.bigint "user_id"
    t.bigint "account_id"
    t.text "description", collation: "utf8mb4_bin"
    t.text "description_html", collation: "utf8mb4_bin"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "problem_id"], name: "index_itil_problem_symptoms_on_account_id_problem_id", unique: true
  end

  create_table "itil_problems", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.string "subject", collation: "utf8mb4_bin"
    t.integer "priority"
    t.integer "status"
    t.integer "impact"
    t.datetime "due_by"
    t.bigint "display_id"
    t.bigint "requester_id"
    t.bigint "owner_id"
    t.bigint "group_id"
    t.bigint "change_id"
    t.bigint "account_id", null: false
    t.boolean "deleted", default: false
    t.boolean "trashed", default: false
    t.boolean "known_error", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "import_id"
    t.bigint "department_id"
    t.bigint "email_config_id"
    t.string "category"
    t.string "sub_category"
    t.string "item_category"
    t.bigint "wf_event_id"
    t.datetime "planned_start_date"
    t.datetime "planned_end_date"
    t.integer "planned_effort"
    t.boolean "planned", default: false
    t.integer "workspace_id", default: 2
    t.boolean "is_escalated", default: false
    t.bigint "business_calendar_id"
    t.bigint "sla_policy_id"
    t.boolean "manual_dueby", default: false
    t.integer "escalation_level", limit: 1
    t.index ["account_id", "created_at"], name: "index_itil_problems_on_account_id_created_at"
    t.index ["account_id", "display_id"], name: "index_itil_problems_on_account_id_and_display_id", unique: true
    t.index ["account_id", "due_by"], name: "index_itil_problems_on_account_id_due_by"
    t.index ["account_id", "group_id"], name: "index_itil_problems_on_account_id_group_id"
    t.index ["account_id", "status", "created_at"], name: "index_itil_problems_on_account_id_and_status_and_created_at"
    t.index ["account_id", "updated_at"], name: "index_itil_problems_on_account_id_updated_at"
    t.index ["import_id", "account_id"], name: "itil_problems_on_import_id_account_id"
    t.index ["owner_id", "account_id", "status"], name: "index_itil_problems_on_owner_id_account_id_status"
    t.index ["requester_id", "account_id"], name: "index_itil_problems_on_requester_id_account_id"
    t.index %w[wf_event_id account_id], name: "index_itil_problems_on_account_id_and_wf_event_id"
  end

  create_table "itil_product_types", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.string "name"
    t.text "description"
    t.bigint "ci_type_id"
    t.integer "base_type"
    t.boolean "is_default", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "ci_type_id"], name: "index_on_itil_product_types_account_id_ci_type_id"
    t.index ["account_id", "name"], name: "index_product_type_on_name_account", unique: true
  end

  create_table "itil_product_vendors", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "product_id"
    t.bigint "vendor_id"
    t.bigint "account_id"
    t.decimal "price", precision: 10, scale: 2
    t.integer "warranty", default: 0
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "quantity", null: false
    t.index ["account_id", "vendor_id"], name: "index_itil_product_vendors_on_account_id_vendor_id"
    t.index ["product_id", "account_id"], name: "index_itil_product_vendors_on_account_id_product_id"
  end

  create_table "itil_products", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.string "name"
    t.string "manufacturer"
    t.integer "status"
    t.integer "acq_mode"
    t.text "description"
    t.text "description_html"
    t.bigint "product_type_id"
    t.bigint "depreciation_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "category_id"
    t.bigint "ci_type_id"
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.index ["account_id", "api_name"], name: "index_itil_products_on_accid_apiname", unique: true
    t.index %w(account_id name), name: 'index_itil_products_on_account_id_and_name', unique: true
    t.index ["product_type_id", "account_id"], name: "index_itil_products_on_account_id_product_type_id"
  end

  create_table "itil_release_additional_data", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "release_id", null: false
    t.bigint "account_id", null: false
    t.text "gf_text_01"
    t.text "gf_text_02"
    t.text "gf_text_03"
    t.text "gf_text_04"
    t.text "gf_text_05"
    t.text "gf_text_06"
    t.text "gf_text_07"
    t.text "gf_text_08"
    t.text "gf_text_09"
    t.text "gf_text_10"
    t.bigint "gf_long_01"
    t.bigint "gf_long_02"
    t.bigint "gf_long_03"
    t.bigint "gf_long_04"
    t.bigint "gf_long_05"
    t.bigint "gf_long_06"
    t.bigint "gf_long_07"
    t.bigint "gf_long_08"
    t.bigint "gf_long_09"
    t.bigint "gf_long_10"
    t.decimal "gf_decimal_01", precision: 10, scale: 2
    t.decimal "gf_decimal_02", precision: 10, scale: 2
    t.decimal "gf_decimal_03", precision: 10, scale: 2
    t.decimal "gf_decimal_04", precision: 10, scale: 2
    t.decimal "gf_decimal_05", precision: 10, scale: 2
    t.decimal "gf_decimal_06", precision: 10, scale: 2
    t.decimal "gf_decimal_07", precision: 10, scale: 2
    t.decimal "gf_decimal_08", precision: 10, scale: 2
    t.decimal "gf_decimal_09", precision: 10, scale: 2
    t.decimal "gf_decimal_10", precision: 10, scale: 2
    t.string "gf_string_01"
    t.string "gf_string_02"
    t.string "gf_string_03"
    t.string "gf_string_04"
    t.string "gf_string_05"
    t.string "gf_string_06"
    t.string "gf_string_07"
    t.string "gf_string_08"
    t.string "gf_string_09"
    t.string "gf_string_10"
    t.string "gf_string_11"
    t.string "gf_string_12"
    t.string "gf_string_13"
    t.string "gf_string_14"
    t.string "gf_string_15"
    t.string "gf_string_16"
    t.string "gf_string_17"
    t.string "gf_string_18"
    t.string "gf_string_19"
    t.string "gf_string_20"
    t.string "gf_string_21"
    t.string "gf_string_22"
    t.string "gf_string_23"
    t.string "gf_string_24"
    t.string "gf_string_25"
    t.string "gf_string_26"
    t.string "gf_string_27"
    t.string "gf_string_28"
    t.string "gf_string_29"
    t.string "gf_string_30"
    t.datetime "gf_datetime_01"
    t.datetime "gf_datetime_02"
    t.datetime "gf_datetime_03"
    t.datetime "gf_datetime_04"
    t.datetime "gf_datetime_05"
    t.datetime "gf_datetime_06"
    t.datetime "gf_datetime_07"
    t.datetime "gf_datetime_08"
    t.datetime "gf_datetime_09"
    t.datetime "gf_datetime_10"
    t.boolean "gf_boolean_01", default: false
    t.boolean "gf_boolean_02", default: false
    t.boolean "gf_boolean_03", default: false
    t.boolean "gf_boolean_04", default: false
    t.boolean "gf_boolean_05", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "release_id"], name: "index_itil_release_additional_data_release_id_account_id"
  end

  create_table "itil_release_bodies", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "release_id"
    t.text "description", limit: 16777215, collation: "utf8mb4_bin"
    t.text "description_html", limit: 16777215, collation: "utf8mb4_bin"
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "release_id"], name: "index_itil_release_bodies_on_account_id_and_release_id"
  end

  create_table "itil_release_cust_fields", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "release_id"
    t.bigint "account_id"
    t.string "string_re_01"
    t.string "string_re_02"
    t.string "string_re_03"
    t.string "string_re_04"
    t.string "string_re_05"
    t.string "string_re_06"
    t.string "string_re_07"
    t.string "string_re_08"
    t.string "string_re_09"
    t.string "string_re_10"
    t.string "string_re_11"
    t.string "string_re_12"
    t.string "string_re_13"
    t.string "string_re_14"
    t.string "string_re_15"
    t.string "string_re_16"
    t.string "string_re_17"
    t.string "string_re_18"
    t.string "string_re_19"
    t.string "string_re_20"
    t.string "string_re_21"
    t.string "string_re_22"
    t.string "string_re_23"
    t.string "string_re_24"
    t.string "string_re_25"
    t.string "string_re_26"
    t.string "string_re_27"
    t.string "string_re_28"
    t.string "string_re_29"
    t.string "string_re_30"
    t.string "string_re_31"
    t.string "string_re_32"
    t.string "string_re_33"
    t.string "string_re_34"
    t.string "string_re_35"
    t.string "string_re_36"
    t.string "string_re_37"
    t.string "string_re_38"
    t.string "string_re_39"
    t.string "string_re_40"
    t.string "string_re_41"
    t.string "string_re_42"
    t.string "string_re_43"
    t.string "string_re_44"
    t.string "string_re_45"
    t.string "string_re_46"
    t.string "string_re_47"
    t.string "string_re_48"
    t.string "string_re_49"
    t.string "string_re_50"
    t.text "text_re_01"
    t.text "text_re_02"
    t.text "text_re_03"
    t.text "text_re_04"
    t.text "text_re_05"
    t.text "text_re_06"
    t.text "text_re_07"
    t.text "text_re_08"
    t.text "text_re_09"
    t.text "text_re_10"
    t.decimal "decimal_re_01", precision: 10, scale: 2
    t.decimal "decimal_re_02", precision: 10, scale: 2
    t.decimal "decimal_re_03", precision: 10, scale: 2
    t.decimal "decimal_re_04", precision: 10, scale: 2
    t.decimal "decimal_re_05", precision: 10, scale: 2
    t.decimal "decimal_re_06", precision: 10, scale: 2
    t.decimal "decimal_re_07", precision: 10, scale: 2
    t.decimal "decimal_re_08", precision: 10, scale: 2
    t.decimal "decimal_re_09", precision: 10, scale: 2
    t.decimal "decimal_re_10", precision: 10, scale: 2
    t.datetime "datetime_re_01"
    t.datetime "datetime_re_02"
    t.datetime "datetime_re_03"
    t.datetime "datetime_re_04"
    t.datetime "datetime_re_05"
    t.datetime "datetime_re_06"
    t.datetime "datetime_re_07"
    t.datetime "datetime_re_08"
    t.datetime "datetime_re_09"
    t.datetime "datetime_re_10"
    t.boolean "boolean_re_01", default: false
    t.boolean "boolean_re_02", default: false
    t.boolean "boolean_re_03", default: false
    t.boolean "boolean_re_04", default: false
    t.boolean "boolean_re_05", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "long_re_01"
    t.bigint "long_re_02"
    t.bigint "long_re_03"
    t.bigint "long_re_04"
    t.bigint "long_re_05"
    t.bigint "long_re_06"
    t.bigint "long_re_07"
    t.bigint "long_re_08"
    t.bigint "long_re_09"
    t.bigint "long_re_10"
    t.index ["account_id", "release_id"], name: "index_itil_release_cust_fields_on_account_id_release_id", unique: true
  end

  create_table "itil_release_states", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "release_id"
    t.bigint "account_id"
    t.datetime "assigned_at"
    t.datetime "onhold_at"
    t.datetime "inprogress_at"
    t.datetime "incomplete_at"
    t.datetime "completed_at"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.datetime "status_updated_at"
    t.index ["account_id", "release_id"], name: "index_itil_release_states_on_account_id_and_release_id", unique: true
  end

  create_table "itil_releases", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "requester_id"
    t.bigint "owner_id"
    t.bigint "group_id"
    t.bigint "account_id"
    t.bigint "display_id"
    t.integer "priority"
    t.integer "status"
    t.integer "release_type"
    t.integer "approval_status"
    t.datetime "planned_start_date"
    t.datetime "planned_end_date"
    t.datetime "work_start_date"
    t.datetime "work_end_date"
    t.boolean "deleted", default: false
    t.string "subject", collation: "utf8mb4_bin"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "import_id"
    t.bigint "department_id"
    t.bigint "email_config_id"
    t.string "category"
    t.string "sub_category"
    t.string "item_category"
    t.bigint "wf_event_id"
    t.integer "planned_effort"
    t.boolean "planned", default: false
    t.integer "workspace_id", default: 2
    t.boolean "trashed", default: false
    t.index ["account_id", "created_at"], name: "index_itil_releases_on_account_id_created_at"
    t.index ["account_id", "display_id"], name: "index_itil_releases_on_account_id_and_display_id", unique: true
    t.index ["account_id", "group_id"], name: "index_itil_releases_on_account_id_group_id"
    t.index ["account_id", "status", "created_at"], name: "index_itil_releases_on_account_id_and_status_and_created_at"
    t.index ["account_id", "updated_at"], name: "index_itil_releases_on_account_id_updated_at"
    t.index ["import_id", "account_id"], name: "itil_releases_on_import_id_account_id"
    t.index ["owner_id", "account_id", "status"], name: "index_itil_releases_on_owner_id_account_id_status"
    t.index ["requester_id", "account_id"], name: "index_itil_releases_on_requester_id_account_id"
    t.index %w[wf_event_id account_id], name: "index_itil_releases_on_account_id_and_wf_event_id"
  end

  create_table "itil_requester_group_mappings", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false
    t.bigint "requester_id"
    t.bigint "group_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "requester_id", "group_id"], name: "index_itil_requester_group_mapping_on_account_group_user", unique: true
    t.index ["group_id", "account_id"], name: "index_itil_requester_group_mapping_on_group_account"
  end

  create_table "itil_requester_groups", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.text "description"
    t.bigint "account_id"
    t.text "filter_data"
    t.boolean "manual_addition", default: false, null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.integer "workspace_id", default: 1
    t.index %w(account_id workspace_id api_name), name: "index_itil_req_groups_on_acc_ws_api_name", unique: true
    t.index %w(account_id workspace_id name), name: "index_itil_req_groups_on_acc_ws_name", unique: true, length: { name: 80 }
  end

  create_table "itil_scan_agents", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false
    t.bigint "probe_id"
    t.bigint "ci_display_id"
    t.boolean "uninstalled", default: false
    t.boolean "disabled", default: false
    t.string "serial_number"
    t.integer "status"
    t.string "persistence_token"
    t.string "single_access_token"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "os_type", limit: 1
    t.string "version", limit: 20
    t.bigint "config_item_id"
    t.integer "auto_upgrade_status", limit: 1, default: 1
    t.index ["config_item_id", "account_id", "serial_number"], name: "index_scan_agents_on_config_item_id_account_id_serial_number"
    t.index ["config_item_id", "account_id"], name: "index_scan_agents_on_config_item_id_account_id", unique: true
  end

  create_table "itil_schedule_handler", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.text "handler_data"
    t.text "description_html", limit: 16777215
    t.bigint "schedule_id"
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "schedule_id"], name: "index_itil_schedule_handler_on_account_id_schedule_id"
  end

  create_table "itil_schedule_periodics", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.text "schedule_data"
    t.integer "max_no_of_occurrences"
    t.datetime "schedule_ends_on"
    t.bigint "schedule_id"
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "schedule_id"], name: "index_itil_schedule_periodics_on_account_id_schedule_id"
  end

  create_table "itil_schedules", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.integer "status"
    t.integer "schedule_type", default: 1
    t.integer "frequency"
    t.datetime "next_schedule_time"
    t.datetime "last_run_time"
    t.boolean "is_recurring"
    t.integer "total_count_of_occurrences"
    t.text "last_error"
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "user_id"
    t.integer "workspace_id"
    t.index ["account_id", "status", "workspace_id"], name: "index_itil_schedules_on_acc_status_ws"
  end

  create_table "itil_shared_picklist_values", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "shareable_id"
    t.string "shareable_type", limit: 50
    t.integer "position", limit: 2, unsigned: true
    t.string "value"
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "field_type", limit: 1
    t.integer "display_id", limit: 3
    t.string "api_name", limit: 512
    t.bigint "created_by"
    t.bigint "updated_by"
    t.index ["account_id", "display_id"], name: "itil_shared_picklist_values_on_account_id_display_id", unique: true
    t.index ["account_id", "shareable_id", "shareable_type"], name: "index_picklist_values_on_account_id_shareable_id_shareable_type"
    t.index ["account_id", "shareable_id", "shareable_type", "value"], name: "index_account_id_shareable_id_shareable_type_value", unique: true
    t.index ["account_id", "shareable_id", "shareable_type", "api_name"], name: "index_account_id_shareable_id_shareable_type_apiname", unique: true
  end

  create_table "itil_sharers", id: :bigint, unsigned: true, options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "user_id", null: false, unsigned: true
    t.bigint "module_id", null: false, unsigned: true
    t.integer "module_type", limit: 1, null: false, unsigned: true
    t.bigint "account_id", null: false, unsigned: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index %w[account_id module_type module_id user_id], name: "index_itil_sharers_unique", unique: true
    t.index %w[account_id user_id module_type], name: "index_itil_sharers_on_account_user_module_type"
  end

  create_table "itil_statuses", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "status_id"
    t.string "name"
    t.boolean "deleted", default: false
    t.boolean "is_default", default: false
    t.bigint "account_id"
    t.bigint "custom_field_id"
    t.string "custom_field_type"
    t.integer "position"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer 'sla_timer', limit: 1, default: 1
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.index ["account_id", "custom_field_type", "status_id"], name: "index_itil_statuses_on_account_custom_field_type_status"
    t.index ["account_id", "name", "custom_field_type"], name: "index_itil_statuses_on_account_name_and_custom_type", unique: true
    t.index %w(account_id custom_field_type api_name), name: 'index_itil_statuses_on_accid_customtype_apiname', unique: true
  end

  create_table "itil_subscription_asset_plans", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "subscription_id"
    t.bigint "asset_plan_id"
    t.integer "quantity"
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "subscription_id", "asset_plan_id"], name: "index_itil_subscriptions_on_acc_id_and_sub_id_and_asset_plan_id", unique: true
  end

  create_table "itil_subscriptions", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "subscription_id"
    t.bigint "account_id"
    t.integer "requester_limit"
    t.integer "asset_limit"
    t.integer "free_assets"
    t.integer "total_assets", default: 0, null: false
    t.decimal "asset_amount", precision: 10, scale: 2
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "lowest_billing_cycle"
    t.index ["account_id", "subscription_id"], name: "index_itil_subscriptions_on_account_id__and_subscription_id", unique: true
  end

  create_table "itil_task_additional_data", primary_key: %w(id account_id), charset: "utf8mb3", collation: "utf8mb3_unicode_ci", options: "ENGINE=InnoDB\n/*!50100 PARTITION BY HASH (`account_id`)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false
    t.bigint "task_id", null: false
    t.json "additional_data"
    t.index %w[account_id task_id], name: "index_additional_data_on_account_id_and_task_id", unique: true
    t.json "formulas"
    t.text "gf_richtext01", size: :medium, collation: "utf8mb4_bin"
    t.text "gf_richtext02", size: :medium, collation: "utf8mb4_bin"
    t.text "gf_richtext03", size: :medium, collation: "utf8mb4_bin"
    t.text "gf_richtext04", size: :medium, collation: "utf8mb4_bin"
    t.text "gf_richtext05", size: :medium, collation: "utf8mb4_bin"
    t.text "gf_richtext06", size: :medium, collation: "utf8mb4_bin"
    t.text "gf_richtext07", size: :medium, collation: "utf8mb4_bin"
    t.text "gf_richtext08", size: :medium, collation: "utf8mb4_bin"
    t.text "gf_richtext09", size: :medium, collation: "utf8mb4_bin"
    t.text "gf_richtext10", size: :medium, collation: "utf8mb4_bin"
  end

  create_table "itil_task_field_data", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "it_task_id", null: false
    t.bigint "it_task_form_id", null: false
    t.bigint "account_id", null: false
    t.integer "cf_number01"
    t.integer "cf_number02"
    t.integer "cf_number03"
    t.integer "cf_number04"
    t.integer "cf_number05"
    t.integer "cf_number06"
    t.integer "cf_number07"
    t.integer "cf_number08"
    t.integer "cf_number09"
    t.integer "cf_number10"
    t.integer "cf_number11"
    t.integer "cf_number12"
    t.integer "cf_number13"
    t.integer "cf_number14"
    t.integer "cf_number15"
    t.bigint "cf_bigint01"
    t.bigint "cf_bigint02"
    t.bigint "cf_bigint03"
    t.bigint "cf_bigint04"
    t.bigint "cf_bigint05"
    t.bigint "cf_bigint06"
    t.bigint "cf_bigint07"
    t.bigint "cf_bigint08"
    t.bigint "cf_bigint09"
    t.bigint "cf_bigint10"
    t.bigint "cf_bigint11"
    t.bigint "cf_bigint12"
    t.bigint "cf_bigint13"
    t.bigint "cf_bigint14"
    t.bigint "cf_bigint15"
    t.decimal "cf_decimal01", precision: 10, scale: 2
    t.decimal "cf_decimal02", precision: 10, scale: 2
    t.decimal "cf_decimal03", precision: 10, scale: 2
    t.decimal "cf_decimal04", precision: 10, scale: 2
    t.decimal "cf_decimal05", precision: 10, scale: 2
    t.decimal "cf_decimal06", precision: 10, scale: 2
    t.decimal "cf_decimal07", precision: 10, scale: 2
    t.decimal "cf_decimal08", precision: 10, scale: 2
    t.decimal "cf_decimal09", precision: 10, scale: 2
    t.decimal "cf_decimal10", precision: 10, scale: 2
    t.datetime "cf_date01"
    t.datetime "cf_date02"
    t.datetime "cf_date03"
    t.datetime "cf_date04"
    t.datetime "cf_date05"
    t.datetime "cf_date06"
    t.datetime "cf_date07"
    t.datetime "cf_date08"
    t.datetime "cf_date09"
    t.datetime "cf_date10"
    t.boolean "cf_boolean01", default: false
    t.boolean "cf_boolean02", default: false
    t.boolean "cf_boolean03", default: false
    t.boolean "cf_boolean04", default: false
    t.boolean "cf_boolean05", default: false
    t.boolean "cf_boolean06", default: false
    t.boolean "cf_boolean07", default: false
    t.boolean "cf_boolean08", default: false
    t.boolean "cf_boolean09", default: false
    t.boolean "cf_boolean10", default: false
    t.boolean "cf_boolean11", default: false
    t.boolean "cf_boolean12", default: false
    t.boolean "cf_boolean13", default: false
    t.boolean "cf_boolean14", default: false
    t.boolean "cf_boolean15", default: false
    t.integer "gf_number01"
    t.integer "gf_number02"
    t.integer "gf_number03"
    t.integer "gf_number04"
    t.integer "gf_number05"
    t.integer "gf_number06"
    t.integer "gf_number07"
    t.integer "gf_number08"
    t.integer "gf_number09"
    t.integer "gf_number10"
    t.integer "gf_number11"
    t.integer "gf_number12"
    t.integer "gf_number13"
    t.integer "gf_number14"
    t.integer "gf_number15"
    t.bigint "gf_bigint01"
    t.bigint "gf_bigint02"
    t.bigint "gf_bigint03"
    t.bigint "gf_bigint04"
    t.bigint "gf_bigint05"
    t.bigint "gf_bigint06"
    t.bigint "gf_bigint07"
    t.bigint "gf_bigint08"
    t.bigint "gf_bigint09"
    t.bigint "gf_bigint10"
    t.bigint "gf_bigint11"
    t.bigint "gf_bigint12"
    t.bigint "gf_bigint13"
    t.bigint "gf_bigint14"
    t.bigint "gf_bigint15"
    t.decimal "gf_decimal01", precision: 10, scale: 2
    t.decimal "gf_decimal02", precision: 10, scale: 2
    t.decimal "gf_decimal03", precision: 10, scale: 2
    t.decimal "gf_decimal04", precision: 10, scale: 2
    t.decimal "gf_decimal05", precision: 10, scale: 2
    t.decimal "gf_decimal06", precision: 10, scale: 2
    t.decimal "gf_decimal07", precision: 10, scale: 2
    t.decimal "gf_decimal08", precision: 10, scale: 2
    t.decimal "gf_decimal09", precision: 10, scale: 2
    t.decimal "gf_decimal10", precision: 10, scale: 2
    t.datetime "gf_date01"
    t.datetime "gf_date02"
    t.datetime "gf_date03"
    t.datetime "gf_date04"
    t.datetime "gf_date05"
    t.datetime "gf_date06"
    t.datetime "gf_date07"
    t.datetime "gf_date08"
    t.datetime "gf_date09"
    t.datetime "gf_date10"
    t.boolean "gf_boolean01", default: false
    t.boolean "gf_boolean02", default: false
    t.boolean "gf_boolean03", default: false
    t.boolean "gf_boolean04", default: false
    t.boolean "gf_boolean05", default: false
    t.boolean "gf_boolean06", default: false
    t.boolean "gf_boolean07", default: false
    t.boolean "gf_boolean08", default: false
    t.boolean "gf_boolean09", default: false
    t.boolean "gf_boolean10", default: false
    t.boolean "gf_boolean11", default: false
    t.boolean "gf_boolean12", default: false
    t.boolean "gf_boolean13", default: false
    t.boolean "gf_boolean14", default: false
    t.boolean "gf_boolean15", default: false
    t.index ["account_id", "it_task_id"], name: "index_itil_task_field_data_on_account_id_and_it_task_id"
  end

  create_table "itil_task_states", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "itil_task_id", null: false
    t.bigint "ola_policy_id"
    t.boolean "manual_ola", default: nil
    t.datetime "ola_timer_stopped_at"
    t.datetime "closed_at"
    t.integer "resolution_time_by_bhrs", default: 0
    t.datetime "resolution_time_updated_at"
    t.boolean "isescalated", default: false
    t.integer "escalation_level", limit: 2, default: 0
    t.bigint "account_id", null: false
    t.boolean "ola_violated", default: false
    t.index ["account_id", "itil_task_id"], name: "index_task_states_on_account_id_and_task", unique: true
    t.index %w(ola_timer_stopped_at ola_policy_id isescalated), name: "idx_ola_timer_policy_escalated"
  end

  create_table "itil_task_text_field_data", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "it_task_id", null: false
    t.bigint "it_task_form_id", null: false
    t.bigint "account_id", null: false
    t.json "blob"
    t.index ["account_id", "it_task_id"], name: "index_itil_task_text_field_data_on_account_id_and_it_task_id"
  end

  create_table "itil_tasks", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "user_id"
    t.bigint "owner_id"
    t.bigint "account_id", null: false
    t.bigint "display_id"
    t.integer "status"
    t.bigint "taskable_id"
    t.string "taskable_type"
    t.datetime "due_date"
    t.bigint "notify_before"
    t.boolean "deleted", default: false
    t.string "title", collation: "utf8mb4_bin"
    t.text "description", collation: "utf8mb4_bin"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.datetime "closed_at"
    t.bigint "group_id"
    t.bigint "parent_id"
    t.bigint "root_id"
    t.datetime "start_date"
    t.integer "dependencies_count", limit: 2, default: 0
    t.bigint "taskable_display_id"
    t.bigint "wf_event_id"
    t.datetime "planned_start_date"
    t.datetime "planned_end_date"
    t.bigint "planned_effort"
    t.boolean "planned", default: false
    t.integer "workspace_id", default: 2
    t.bigint "parent_owner_id"
    t.bigint "parent_group_id"
    t.integer "parent_status_id"
    t.integer "parent_workspace_id"
    t.integer "stack_rank", limit: 2, unsigned: true
    t.index ["account_id", "display_id"], name: "index_itil_tasks_on_account_id_and_display_id", unique: true
    t.index ["account_id", "group_id"], name: "index_itil_tasks_on_account_id_group_id"
    t.index ["account_id", "root_id", "parent_id"], name: "index_itil_tasks_on_root_id_and_parent_id_and_account_id"
    t.index ["account_id", "taskable_type", "taskable_id"], name: "index_itil_tasks_on_taskable_account"
    t.index ["account_id", "workspace_id"], name: "index_itil_tasks_on_account_id_ws_id"
    t.index ["owner_id", "account_id"], name: "index_itil_tasks_on_owner_id_and_account_id"
    t.index %w[wf_event_id account_id], name: "index_itil_tasks_on_account_id_and_wf_event_id"
  end

  create_table "itil_test_plans", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "release_id"
    t.bigint "user_id"
    t.bigint "account_id"
    t.text "description"
    t.text "description_html"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "release_id"], name: "index_itil_test_plan_on_account_id_release_id", unique: true
  end

  create_table "itil_tickets", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "ticket_id"
    t.bigint "account_id", null: false
    t.bigint "problem_id"
    t.bigint "change_id"
    t.bigint "change_cause_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "approval_status"
    t.bigint "requested_for"
    t.integer "hierarchy", default: 0
    t.bigint "project_id"
    t.integer "approval_type", limit: 1
    t.boolean "archived", default: false
    t.index ["account_id", "change_cause_id"], name: "index_itil_tickets_on_account_id_change_cause_id"
    t.index ["account_id", "change_id"], name: "index_itil_tickets_on_account_id_change_id"
    t.index ["account_id", "problem_id"], name: "index_itil_tickets_on_account_id_problem_id"
    t.index ["account_id", "project_id"], name: "index_itil_tickets_on_account_id_project_id"
    t.index ["ticket_id", "account_id"], name: "index_itil_tickets_on_account_id_ticket_id", unique: true
  end

  create_table "itil_vendor_field_data", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "vendor_id", null: false
    t.bigint "vendor_form_id", null: false
    t.bigint "account_id", null: false
    t.decimal "cf_decimal01", precision: 10, scale: 2
    t.decimal "cf_decimal02", precision: 10, scale: 2
    t.decimal "cf_decimal03", precision: 10, scale: 2
    t.decimal "cf_decimal04", precision: 10, scale: 2
    t.decimal "cf_decimal05", precision: 10, scale: 2
    t.decimal "cf_decimal06", precision: 10, scale: 2
    t.decimal "cf_decimal07", precision: 10, scale: 2
    t.decimal "cf_decimal08", precision: 10, scale: 2
    t.decimal "cf_decimal09", precision: 10, scale: 2
    t.decimal "cf_decimal10", precision: 10, scale: 2
    t.bigint "cf_bigint01"
    t.bigint "cf_bigint02"
    t.bigint "cf_bigint03"
    t.bigint "cf_bigint04"
    t.bigint "cf_bigint05"
    t.bigint "cf_bigint06"
    t.bigint "cf_bigint07"
    t.bigint "cf_bigint08"
    t.bigint "cf_bigint09"
    t.bigint "cf_bigint10"
    t.bigint "cf_bigint11"
    t.bigint "cf_bigint12"
    t.bigint "cf_bigint13"
    t.bigint "cf_bigint14"
    t.bigint "cf_bigint15"
    t.bigint "cf_bigint16"
    t.bigint "cf_bigint17"
    t.bigint "cf_bigint18"
    t.bigint "cf_bigint19"
    t.bigint "cf_bigint20"
    t.integer "cf_number01"
    t.integer "cf_number02"
    t.integer "cf_number03"
    t.integer "cf_number04"
    t.integer "cf_number05"
    t.integer "cf_number06"
    t.integer "cf_number07"
    t.integer "cf_number08"
    t.integer "cf_number09"
    t.integer "cf_number10"
    t.integer "cf_number11"
    t.integer "cf_number12"
    t.integer "cf_number13"
    t.integer "cf_number14"
    t.integer "cf_number15"
    t.integer "cf_number16"
    t.integer "cf_number17"
    t.integer "cf_number18"
    t.integer "cf_number19"
    t.integer "cf_number20"
    t.datetime "cf_date01"
    t.datetime "cf_date02"
    t.datetime "cf_date03"
    t.datetime "cf_date04"
    t.datetime "cf_date05"
    t.datetime "cf_date06"
    t.datetime "cf_date07"
    t.datetime "cf_date08"
    t.datetime "cf_date09"
    t.datetime "cf_date10"
    t.boolean "cf_boolean01", default: false
    t.boolean "cf_boolean02", default: false
    t.boolean "cf_boolean03", default: false
    t.boolean "cf_boolean04", default: false
    t.boolean "cf_boolean05", default: false
    t.boolean "cf_boolean06", default: false
    t.boolean "cf_boolean07", default: false
    t.boolean "cf_boolean08", default: false
    t.boolean "cf_boolean09", default: false
    t.boolean "cf_boolean10", default: false
    t.index ["account_id", "vendor_id"], name: "index_itil_vendor_field_data_on_account_id_and_vendor_id"
  end

  create_table "itil_vendor_forms", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name"
    t.string "description"
    t.integer "version", limit: 2, unsigned: true
    t.boolean "active"
    t.boolean "deleted"
    t.string "service_form_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_itil_vendor_forms_on_account_id", unique: true
  end

  create_table "itil_vendor_text_field_data", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "vendor_id", null: false
    t.bigint "vendor_form_id", null: false
    t.bigint "account_id", null: false
    t.binary "blob", limit: 16777215
    t.index ["account_id", "vendor_id"], name: "index_itil_vendor_text_field_data_on_account_id_and_vendor_id"
  end

  create_table "itil_vendors", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.text "description"
    t.bigint "account_id"
    t.bigint "user_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "vendor_type", limit: 1, default: 0
    t.string "contact_name", limit: 511
    t.string "email"
    t.string "phone"
    t.string "mobile"
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.index ["account_id", "api_name"], name: "index_itil_vendors_on_accid_apiname", unique: true
    t.index ["account_id", "name"], name: "index_itil_vendors_on_account_id_name", unique: true
    t.index ["user_id", "account_id"], name: "index_itil_vendors_on_user_id_account_id"
  end

  create_table "lookup_field_mappings", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.integer "data_source", limit: 1, unsigned: true
    t.bigint "item_id"
    t.integer "module_id", limit: 1, unsigned: true
    t.integer "column_id", limit: 1, unsigned: true
    t.integer "data_type", limit: 1, unsigned: true
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "bo_id"
    t.index ["account_id", "data_source"], name: "index_lookup_field_mappings_on_account_id_data_source"
  end

  create_table "lookup_field_values", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "object_id", null: false
    t.bigint "module_id", null: false
    t.bigint "account_id", null: false
    t.bigint "lf_bigint_01"
    t.bigint "lf_bigint_02"
    t.bigint "lf_bigint_03"
    t.bigint "lf_bigint_04"
    t.bigint "lf_bigint_05"
    t.bigint "lf_bigint_06"
    t.bigint "lf_bigint_07"
    t.bigint "lf_bigint_08"
    t.bigint "lf_bigint_09"
    t.bigint "lf_bigint_10"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "object_id", "module_id"], name: "index_lookup_field_values_on_acc_id_and_object_id_and_module_id", unique: true
  end

  create_table "monitorships", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "monitorable_id"
    t.bigint "user_id"
    t.boolean "active", default: true
    t.bigint "account_id"
    t.string "monitorable_type"
    t.bigint "portal_id"
    t.index ["account_id", "user_id", "monitorable_id", "monitorable_type"], name: "complete_monitor_index"
    t.index ["user_id", "account_id"], name: "index_for_monitorships_on_user_id_account_id"
  end

  create_table "notification_settings", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "notify_before"
    t.text "to_emails"
    t.bigint "email_notification_id", null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "email_notification_id"], name: "index_on_account_id_and_email_notification_id", unique: true
  end

  create_table "oauth_access_grants", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "resource_owner_id", null: false
    t.bigint "application_id", null: false
    t.string "token", null: false
    t.integer "expires_in", null: false
    t.text "redirect_uri", null: false
    t.datetime "created_at", null: false
    t.datetime "revoked_at"
    t.string "scopes"
    t.index ["account_id", "token"], name: "index_oauth_access_grants_on_account_id_and_token", unique: true
  end

  create_table "oauth_access_tokens", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "resource_owner_id"
    t.bigint "application_id"
    t.string "token", null: false
    t.string "refresh_token"
    t.integer "expires_in"
    t.datetime "revoked_at"
    t.datetime "created_at", null: false
    t.string "scopes"
    t.index ["account_id", "application_id", "resource_owner_id"], name: "index_on_acc_id_usr_id_app_id"
    t.index ["account_id", "refresh_token"], name: "index_oauth_access_tokens_on_account_id_and_refresh_token", unique: true
    t.index ["account_id", "token"], name: "index_oauth_access_tokens_on_account_id_and_token", unique: true
  end

  create_table "oauth_applications", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name", null: false
    t.string "uid", null: false
    t.string "secret", null: false
    t.text "redirect_uri", null: false
    t.string "scopes", default: "", null: false
    t.bigint "user_id"
    t.bigint "account_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["uid", "account_id"], name: "index_oauth_applications_on_uid_and_account_id", unique: true
  end

  create_table "oauth_tokens", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.integer "user_id"
    t.bigint "account_id"
    t.string "type", limit: 20
    t.integer "client_application_id"
    t.string "token", limit: 40
    t.string "secret", limit: 40
    t.string "callback_url"
    t.string "scope"
    t.datetime "authorized_at"
    t.datetime "invalidated_at"
    t.datetime "expires_at"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["token"], name: "index_oauth_tokens_on_token", unique: true
  end

  create_table "onboarding_data", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "requestable_id", null: false
    t.string "requestable_type", null: false
    t.integer "actor_id", limit: 1
    t.datetime "created_at"
    t.datetime "updated_at"
    t.json "field_data"
    t.json "item_data"
    t.bigint 'template_id'
    t.bigint 'onboarding_request_id'
    t.index ["account_id", "requestable_id", "requestable_type", "actor_id"], name: "index_on_account_id_requestable_id_requestable_type_actor_id"
  end

  create_table "onboarding_requests", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.integer "status", limit: 1, default: 1
    t.string "actors_resp_status"
    t.json "request_data", null: false
    t.bigint "requester_id", null: false
    t.bigint "ticket_id"
    t.bigint "display_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.datetime "closed_at"
    t.datetime "status_changed_at"
    t.bigint "created_by"
    t.index ["account_id", "display_id"], name: "index_onboarding_requests_on_account_id_and_display_id", unique: true
    t.index ["account_id", "requester_id", "status"], name: "index_onboarding_requests_on_account_id_requester_id_status"
  end

  create_table "org_accounts", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "org_id", null: false
    t.bigint "account_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "freshid_account_id"
    t.index ["org_id", "account_id"], name: "index_org_accounts_on_org_id_account_id", unique: true
    t.index ["freshid_account_id"], name: "idx_on_org_accounts_freshid_account_id"
  end

  create_table "entities", primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false
    t.string "name", null: false
    t.string "description", limit: 2000
    t.json "metadata"
    t.boolean "primary", default: false, null: false
    t.integer "status", limit: 1, null: false
    t.bigint "display_id", null: false
    t.bigint "created_by", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index %w[account_id name], name: "index_entities_on_account_id_and_name", unique: true
    t.index %w[account_id display_id], name: "index_entities_on_account_id_and_display_id", unique: true
    t.index %w[account_id status], name: "index_entities_on_account_id_and_status"
    t.index ["created_by"], name: "index_entities_on_created_by"
  end

  create_table "organisations", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "org_uid", null: false
    t.string "name", null: false
    t.boolean "msp_org", default: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "domain"
    t.string "alternate_domain"
    t.index ["org_uid"], name: "index_organisations_on_org_uid", unique: true
  end

  create_table "outgoing_email_domain_categories", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "email_domain", limit: 100, null: false
    t.integer "category", limit: 1, null: false
    t.boolean "enabled", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "email_domain"], name: "index_outgoing_email_domain_categories_on_account_id_and_domain", unique: true
  end

  create_table "outgoing_email_failures", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false
    t.bigint "failable_id"
    t.string "failable_type"
    t.integer "email_type"
    t.string "email"
    t.string "failure_reason"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "failable_id", "failable_type"], name: "index_outgoing_email_failures_on_acc_id_and_failable"
    t.index ["account_id", "failable_id", "failable_type", "email_type", "email", "failure_reason"], name: "index_outgoing_email_failures_on_acc_failable_type_email_reason", unique: true
  end

  create_table "partner_migrations", charset: "utf8mb3", collation: "utf8mb3_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "domain"
    t.string "partner_name"
    t.bigint "migration_user_id"
    t.string "token"
    t.datetime "planned_start_date"
    t.datetime "planned_end_date"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index %w(account_id token), name: "index_partner_migrations_on_account_id_token", unique: true
  end

  create_table "password_policies", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.integer "user_type", limit: 1, null: false
    t.string "policies"
    t.text "configs"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "user_type"], name: "index_password_polices_on_account_id_and_user_type", unique: true
  end

  create_table "password_resets", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "email"
    t.bigint "user_id"
    t.string "remote_ip"
    t.string "token"
    t.datetime "created_at"
  end

  create_table "personalised_columns_views", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "user_id", null: false
    t.integer "filter_type_id", limit: 1, null: false
    t.bigint "filter_id", default: 0
    t.text "data_set", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "workspace_id"
    t.index ["account_id", "user_id", "filter_type_id", "filter_id", "workspace_id"], name: "index_per_col_views_acc_id_user_id_filter_type_id_filter_id_ws", unique: true
  end

  create_table "pod_shard_conditions", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "pod_info", null: false
    t.string "shard_name", null: false
    t.string "query_type", null: false
    t.text "accounts", null: false
    t.index ["pod_info", "shard_name"], name: "index_pod_shard_conditions_on_pod_info_and_shard_name", unique: true
  end

  create_table "policies", primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.string "name", null: false
    t.text "description"
    t.bigint "account_id", null: false
    t.integer "position"
    t.boolean "active", default: true
    t.boolean "deleted", default: false
    t.integer "workspace_id", null: false
    t.bigint "created_by"
    t.bigint "updated_by"
    t.string "api_name"
    t.integer "policy_type", null: false
    t.integer "module_type", null: false
    t.integer "is_default", limit: 1, null: false, default: 0
    t.integer "status", null: false
    t.bigint "published_policy_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index %w(account_id workspace_id module_type policy_type status name deleted), name: "index_policies_on_acc_ws_mod_pol_status_name", unique: true
    t.index %w(account_id workspace_id module_type policy_type api_name), name: "index_policies_on_acc_ws_mod_pol_api_name", unique: true
    t.index %w(account_id workspace_id module_type policy_type status position), name: "index_policies_on_acc_ws_mod_pol_status_position"
  end

  create_table "policy_details", primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "policy_id", null: false
    t.json "condition_data"
    t.json "action_data"
    t.bigint "account_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index %w(account_id policy_id), name: "index_policy_details_on_policy_id_account_id", unique: true
  end

  create_table "portal_accesses", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false
    t.bigint "portal_id", null: false
    t.string "visible_type", null: false
    t.bigint "visible_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index %w[account_id portal_id visible_type visible_id], name: "index_portal_accesses_on_portal_visible"
  end

  create_table "portal_pages", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "template_id", null: false
    t.bigint "account_id", null: false
    t.integer "page_type", null: false
    t.text "content", limit: 4294967295
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "template_id", "page_type"], name: "index_portals_on_account_id_and_template_id_page_type"
  end

  create_table "portal_login_configs", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "portal_id", null: false
    t.integer "login_type", default: 1, null: false
    t.json "login_configs"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index %w[account_id portal_id], name: "index_portal_login_configs_on_account_id_and_portal_id", unique: true
  end

  create_table "portal_solution_categories", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "portal_id"
    t.bigint "solution_category_id"
    t.bigint "account_id"
    t.integer "position"
    t.index ["account_id", "portal_id", "position"], name: "index_portal_solution_categories_on_acc_id_portal_id_position"
    t.index ["portal_id", "solution_category_id"], name: "index_on_portal_and_soln_categ_id"
  end

  create_table "portal_templates", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "portal_id", null: false
    t.text "preferences"
    t.text "header"
    t.text "footer"
    t.text "custom_css", limit: 4294967295
    t.text "layout", limit: 16777215
    t.datetime "created_at"
    t.datetime "updated_at"
    t.text "head"
    t.index ["account_id", "portal_id"], name: "index_portals_on_account_id_and_portal_id"
  end

  create_table "portal_versions", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "portal_id", null: false
    t.bigint "published_by_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.text "description", limit: 4294967295
    t.string "title"
    t.json "content"
    t.index ["account_id", "portal_id"], name: "account_id"
  end

  create_table "portals", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.bigint "product_id"
    t.bigint "account_id"
    t.string "portal_url"
    t.text "preferences"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "solution_category_id"
    t.bigint "forum_category_id"
    t.string "language", default: "en"
    t.boolean "main_portal", default: false
    t.boolean "ssl_enabled", default: false
    t.string "elb_dns_name"
    t.bigint "department_id"
    t.boolean "sso_enabled", default: false
    t.string "shared_secret"
    t.text "sso_options"
    t.bigint "version_id"
    t.text "description", collation: "utf8mb4_unicode_ci"
    t.json "configs"
    t.index ["account_id", "portal_url"], name: "index_portals_on_account_id_and_portal_url"
    t.index ["account_id", "product_id"], name: "index_portals_on_account_id_and_product_id"
    t.index ["portal_url"], name: "index_portals_on_portal_url"
  end

  create_table "post_incident_report_templates", unsigned: true, options: "ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false, unsigned: true
    t.string "name", null: false
    t.text "template_data", limit: 16777215, null: false
    t.integer "state", limit: 1, default: 0, unsigned: true
    t.bigint "workspace_id", default: 2
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.integer "primary", limit: 1, default: 0, unsigned: true
    t.integer "deleted", limit: 1, default: 0, unsigned: true
    t.integer "is_related_incident_enabled", limit: 1, default: 0, unsigned: true
    t.string "api_name"
  end

  create_table "post_incident_reports", id: :bigint, unsigned: true, options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false, unsigned: true
    t.bigint "ticket_id", null: false, unsigned: true
    t.bigint "display_id", null: false, unsigned: true
    t.bigint "updated_by", null: false, unsigned: true
    t.string "subject", null: false
    t.integer "state", limit: 1, default: 1, unsigned: true
    t.bigint "workspace_id", null: false, unsigned: true
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "post_incident_report_template_id"
    t.integer "is_related_incident_enabled", limit: 1, default: 0, unsigned: true
    t.integer "approval_status", limit: 1, default: 4, unsigned: true
    t.string "access_token", collation: "utf8mb4_bin"
    t.index %w(account_id ticket_id), name: "index_post_incident_report_on_acc_id_ticket_id", unique: true
    t.index %w(account_id ticket_id workspace_id post_incident_report_template_id), name: "index_post_incident_reports_on_template_id", unique: true
    t.index %w(account_id approval_status), name: "index_post_incident_reports_on_account_id_and_approval_status"
    t.index %w[account_id access_token], name: "index_post_incident_reports_on_account_id_access_token", unique: true
  end

  create_table "posts", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "user_id"
    t.bigint "topic_id"
    t.text "body"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "forum_id"
    t.text "body_html"
    t.bigint "account_id"
    t.boolean "answer", default: false
    t.bigint "import_id"
    t.boolean "published", default: false
    t.boolean "spam"
    t.boolean "trash", default: false
    t.boolean "native", default: true
    t.index ["account_id", "topic_id", "created_at"], name: "index_posts_on_account_id_and_topic_and_created_at"
  end

  create_table "priority_matrix", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.text "priority_values"
    t.bigint "account_id"
    t.boolean "enabled", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.boolean "impact_switch", default: false
    t.integer "workspace_id"
    t.index ["account_id", "workspace_id"], name: "index_priority_matrix_acc_ws"
  end

  create_table "products", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.text "description"
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "name"], name: "index_products_on_account_id_and_name"
  end

  create_table "project_members", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.bigint "user_id", null: false
    t.bigint "account_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "project_id"], name: "index_members_on_account_id_and_project_id"
  end

  create_table "projects", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "title"
    t.text "description"
    t.text "description_html"
    t.integer "status", limit: 1, default: 1, null: false
    t.integer "priority", limit: 1, default: 1, null: false
    t.bigint "user_id"
    t.bigint "owner_id"
    t.bigint "account_id", null: false
    t.bigint "display_id"
    t.boolean "deleted", default: false
    t.datetime "start_date"
    t.datetime "end_date"
    t.datetime "closed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "display_id"], name: "index_projects_on_account_id_and_display_id", unique: true
    t.index ["status", "account_id"], name: "index_projects_on_account_id_and_status"
  end

  create_table "purchase_order_associations", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "purchase_order_id", null: false
    t.integer "module_id", limit: 1, null: false
    t.bigint "item_id", null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "module_id", "item_id", "purchase_order_id"], name: "index_po_associations_on_account_id_module_id_item_id_and_po_id", unique: true
    t.index ["account_id", "module_id", "item_id"], name: "index_po_associations_on_account_id_module_id_and_item_id"
  end

  create_table "purchase_order_field_data", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "purchase_order_id", null: false
    t.bigint "purchase_order_form_id", null: false
    t.bigint "account_id", null: false
    t.integer "cf_number01"
    t.integer "cf_number02"
    t.integer "cf_number03"
    t.integer "cf_number04"
    t.integer "cf_number05"
    t.integer "cf_number06"
    t.integer "cf_number07"
    t.integer "cf_number08"
    t.integer "cf_number09"
    t.integer "cf_number10"
    t.integer "cf_number11"
    t.integer "cf_number12"
    t.integer "cf_number13"
    t.integer "cf_number14"
    t.integer "cf_number15"
    t.integer "cf_number16"
    t.integer "cf_number17"
    t.integer "cf_number18"
    t.integer "cf_number19"
    t.integer "cf_number20"
    t.integer "cf_number21"
    t.integer "cf_number22"
    t.integer "cf_number23"
    t.integer "cf_number24"
    t.integer "cf_number25"
    t.integer "cf_number26"
    t.integer "cf_number27"
    t.integer "cf_number28"
    t.integer "cf_number29"
    t.integer "cf_number30"
    t.decimal "cf_decimal01", precision: 10, scale: 2
    t.decimal "cf_decimal02", precision: 10, scale: 2
    t.decimal "cf_decimal03", precision: 10, scale: 2
    t.decimal "cf_decimal04", precision: 10, scale: 2
    t.decimal "cf_decimal05", precision: 10, scale: 2
    t.decimal "cf_decimal06", precision: 10, scale: 2
    t.decimal "cf_decimal07", precision: 10, scale: 2
    t.decimal "cf_decimal08", precision: 10, scale: 2
    t.decimal "cf_decimal09", precision: 10, scale: 2
    t.decimal "cf_decimal10", precision: 10, scale: 2
    t.datetime "cf_date01"
    t.datetime "cf_date02"
    t.datetime "cf_date03"
    t.datetime "cf_date04"
    t.datetime "cf_date05"
    t.datetime "cf_date06"
    t.datetime "cf_date07"
    t.datetime "cf_date08"
    t.datetime "cf_date09"
    t.datetime "cf_date10"
    t.boolean "cf_boolean01", default: false
    t.boolean "cf_boolean02", default: false
    t.boolean "cf_boolean03", default: false
    t.boolean "cf_boolean04", default: false
    t.boolean "cf_boolean05", default: false
    t.boolean "cf_boolean06", default: false
    t.boolean "cf_boolean07", default: false
    t.boolean "cf_boolean08", default: false
    t.boolean "cf_boolean09", default: false
    t.boolean "cf_boolean10", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "purchase_order_id"], name: "index_po_field_data_on_account_id_and_purchase_order_id"
  end

  create_table "purchase_order_items", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name", null: false
    t.bigint "purchase_order_id", null: false
    t.bigint "item_id"
    t.integer "item_type_id", limit: 1, null: false
    t.string "description"
    t.decimal "cost", precision: 10, scale: 2
    t.decimal "total", precision: 10, scale: 2
    t.integer "ordered", limit: 3
    t.integer "received", limit: 3
    t.decimal "tax", precision: 15, scale: 5
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "added_to_inventory", limit: 3, default: 0
    t.index ["account_id", "purchase_order_id"], name: "index_purchase_orders_items_on_account_id_purchase_order_id"
  end

  create_table "purchase_order_text_field_data", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "purchase_order_id", null: false
    t.bigint "purchase_order_form_id", null: false
    t.bigint "account_id", null: false
    t.binary "blob", limit: 16777215
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "purchase_order_id"], name: "index_po_text_field_data_on_account_id_and_purchase_order_id"
  end

  create_table "purchase_orders", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name", null: false
    t.bigint "display_id", null: false
    t.bigint "user_id", null: false
    t.bigint "vendor_id"
    t.integer "status_id", limit: 1, null: false
    t.decimal "total_cost", precision: 10, scale: 2
    t.text "additional_data"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.datetime "expected_delivery_date"
    t.boolean "overdue_notification", default: false
    t.string "po_number"
    t.bigint "department_id"
    t.integer "workspace_id", default: 2
    t.bigint "d42_vendor_id", unsigned: true
    t.index ["account_id", "status_id"], name: "index_purchase_orders_on_account_id_and_status_id"
    t.index ["account_id", "workspace_id"], name: "index_purchase_orders_on_account_id_and_workspace_id"
    t.index ["expected_delivery_date", "account_id"], name: "index_purchase_orders_on_expected_delivery_date_and_account_id"
    t.index ["vendor_id", "account_id"], name: "index_purchase_orders_on_vendor_id_and_account_id"
    t.index ["account_id", "name"], name: "index_purchase_orders_on_account_id_name", length: { name: 150 }
    t.index %w(account_id d42_vendor_id), name: 'index_purchase_orders_on_account_id_and_d42_vendor_id'
  end

  create_table "quests", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.string "name"
    t.text "description"
    t.integer "sub_category"
    t.integer "category"
    t.boolean "active", default: true
    t.text "filter_data"
    t.text "quest_data"
    t.integer "points", default: 0
    t.integer "badge_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "workspace_id", default: 2
    t.index ["account_id", "category", "workspace_id"], name: "index_quests_on_account_id_and_category_and_ws"
  end

  create_table "recurring_jobs_statuses", primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false
    t.integer "workspace_id"
    t.string "job_id"
    t.integer "job_type", limit: 1, null: false
    t.integer "status", limit: 1, null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index %w(account_id workspace_id job_type job_id), name: "index_on_account_workspace_job_type_job_id", unique: true
  end

  create_table "referrals", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.string "referral_code", null: false
    t.bigint "referrer_id"
    t.index ["referrer_id"], name: "index_referrals_on_referrer_id"
  end

  create_table "remote_integrations_mappings", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "remote_id"
    t.string "type"
    t.bigint "account_id"
    t.text "configs"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["remote_id", "type"], name: "index_remote_integrations_mappings_on_remote_id_and_type", unique: true
  end

  create_table "report_filters", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.integer "report_type"
    t.string "filter_name"
    t.text "data_hash"
    t.bigint "user_id"
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "report_type"], name: "index_report_filters_account_id_and_report_type"
  end

  create_table "requester_accesses", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "permissible_id", null: false
    t.integer "permissible_type", limit: 1, null: false
    t.bigint "access_id", null: false
    t.bigint "account_id", null: false
    t.datetime "created_at"
    t.index ["account_id", "access_id", "permissible_type"], name: "index_requester_accesses_on_account_access_id_permissible_type"
  end

  create_table "resource_calendar", id: false, options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "user_id", null: false
    t.date "day", null: false
    t.string "entity_type", null: false
    t.bigint "entity_id", null: false
    t.integer "effort"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "entity_id", "entity_type", "day"], name: "resource_calendar_on_account_id_entity_id_entity_type_day", unique: true
    t.index ["account_id", "user_id", "day", "entity_type"], name: "resource_calendar_on_account_id_user_id_day_entity_type"
  end

  create_table "risk_profiles", primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.string "name", limit: 255, null: false
    t.text "description"
    t.bigint "account_id", null: false
    t.json "config"
    t.json "score_conditions"
    t.integer "module_type", limit: 1, null: false
    t.integer "workspace_id", null: false
    t.bigint "published_risk_profile_id"
    t.integer "status", limit: 1, null: false
    t.boolean "deleted", default: false
    t.string "api_name", limit: 255
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index %w(account_id workspace_id module_type name status), name: "idx_account_workspace_module_name_status", unique: true
    t.index %w(account_id workspace_id module_type api_name), name: "idx_account_workspace_module_apiname", unique: true
  end

  create_table "roles", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.string "privileges"
    t.text "description"
    t.boolean "default", default: false
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "scopes", default: 1
    t.string "report_privileges"
    t.integer "role_type", limit: 1, default: 0, null: false
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.string "fid_uid"
    t.index ["account_id", "api_name"], name: "index_roles_on_accid_apiname", unique: true
    t.index ["account_id", "name"], name: "index_roles_on_account_and_name", unique: true
  end

  create_table "cloned_instances", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string 'name'
    t.text 'description'
    t.integer "status", default: 0
    t.integer 'clone_type', limit: 1
    t.bigint 'source_account_id', null: false
    t.bigint 'parent_account_id'
    t.bigint 'cloned_account_id'
    t.text 'last_error_msg'
    t.string 'last_sync_by'
    t.string 'created_by'
    t.string 'updated_by'
    t.datetime 'last_sync_at'
    t.datetime 'created_at'
    t.datetime 'updated_at'
    t.json "additional_data"
    t.index ['source_account_id', 'cloned_account_id'], name: 'index_cloned_instances_on_source_account_id', unique: true
    t.index ['name', 'parent_account_id', 'cloned_account_id'], name: 'index_cloned_instances_on_name', unique: true
    t.index %w(parent_account_id cloned_account_id status), name: 'index_cloned_instances_on_parent_cloned_status'
    t.index %w(cloned_account_id), name: 'index_cloned_instances_on_cloned_account_id'
  end

  create_table "instance_configurations", primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint 'account_id', null: false
    t.string 'workspace_api_name', null: false
    t.string 'entity_id'
    t.string 'entity_api_name', null: false
    t.string 'entity_type'
    t.string 'module_type', null: false
    t.string 'title', null: false, collation: "utf8mb4_unicode_ci"
    t.boolean 'visible', default: true
    t.string 'parent_entity_api_name'
    t.string 'parent_ws_api_name'
    t.string 'parent_module_type'
    t.boolean 'required', default: false
    t.bigint 'created_by'
    t.bigint 'updated_by'
    t.datetime 'created_at'
    t.datetime 'updated_at'
    t.bigint 'event_time_ms'
    t.index ['account_id', 'workspace_api_name', 'module_type', 'entity_api_name'], name: 'index_instance_configurations_on_module_type', unique: true
  end

  create_table "instance_configuration_dependencies", primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint 'account_id', null: false
    t.bigint 'configuration_id', null: false
    t.bigint 'dependent_configuration_id', null: false
    t.datetime 'created_at'
    t.datetime 'updated_at'
    t.index ["account_id", "configuration_id", "dependent_configuration_id"], name: "index_ins_config_dep_on_accid_configid_depconfigid", unique: true
    t.index %w[account_id dependent_configuration_id], name: 'index_ins_config_dep_on_accid_depconfigid'
  end

  create_table "config_sets", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string 'name', null: false
    t.text 'description'
    t.bigint 'linked_config_set_id'
    t.bigint 'account_id', null: false
    t.bigint 'workspace_id'
    t.bigint 'target_workspace_id'
    t.bigint 'source_account_id'
    t.bigint 'target_account_id'
    t.bigint 'source_instance_id', null: false
    t.bigint 'target_instance_id', null: false
    t.integer 'operation_type', limit: 1, null: false
    t.integer 'status', limit: 1, null: false
    t.json "additional_data"
    t.integer 'operation_context', limit: 1, default: false
    t.bigint 'created_by'
    t.bigint 'updated_by'
    t.datetime 'created_at'
    t.datetime 'updated_at'
    t.index %w(account_id source_account_id target_account_id workspace_id operation_type name), name: 'index_config_sets_on_acc_ids_ws_operation_type_name', unique: true
  end

  create_table "config_set_items", primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint 'account_id', null: false
    t.string 'workspace_api_name', null: false
    t.bigint 'config_set_id', null: false
    t.string 'entity_id'
    t.string 'entity_api_name', null: false
    t.string 'entity_type'
    t.string 'module_type', null: false
    t.string 'title', null: false
    t.integer 'action_type', limit: 1
    t.integer 'status', limit: 1, default: 0
    t.integer 'dependency', default: 0
    t.text 'validation_message'
    t.bigint 'created_by'
    t.bigint 'updated_by'
    t.datetime 'created_at'
    t.datetime 'updated_at'
    t.decimal "duration", precision: 10, scale: 2, default: "0.0"
    t.integer "pass", default: 0
    t.json "additional_data"
    t.index ['account_id', 'config_set_id', 'workspace_api_name', 'module_type', 'entity_api_name'], name: 'index_config_set_item_on_config_set_id_entity_api_name', unique: true
    t.index %w(account_id config_set_id dependency module_type workspace_api_name), name: 'idx_acc_config_depen_module_workspace', length: { module_type: 32, workspace_api_name: 32 }
  end

  create_table "sandbox_jobs", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "sandbox_account_id"
    t.integer "status", null: false
    t.integer "job_type", null: false
    t.text "last_error_msg"
    t.bigint "account_id", null: false
    t.text "additional_data", limit: 16777215
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "workspace_id"
    t.index ["account_id", "workspace_id"], name: "index_sandbox_jobs_on_workspace_id_account_id"
  end

  create_table "sandbox_mapper_data", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "sb_job_id", null: false
    t.string "sb_record_id"
    t.string "prod_record_id"
    t.string "mapper_key"
    t.string "module_name"
    t.bigint "account_id", null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["sb_job_id", "sb_record_id", "module_name", "mapper_key", "account_id"], name: "index_sandbox_mapper_data", unique: true
  end

  create_table "sandbox_mapping", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.string "mapper_key"
    t.string "module_name"
    t.string "sb_record_id"
    t.string "prod_record_id"
    t.bigint "sandbox_account_id"
    t.bigint "account_id", null: false
    t.integer "workspace_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["sb_record_id", "module_name", "mapper_key", "workspace_id", "account_id"], name: "index_sandbox_mapping_on_sb_record_id", unique: true
  end

  create_table "schedule_configurations", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "scheduled_task_id"
    t.integer "notification_type", limit: 2
    t.text "config_data", limit: 16777215
    t.text "description", limit: 16777215
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "scheduled_task_id"], name: "index_schedule_configuration_on_account_id_and_scheduled_task_id"
  end

  create_table "scheduled_tasks", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "user_id"
    t.bigint "schedulable_id"
    t.string "schedulable_type"
    t.integer "status", limit: 2, default: 0, null: false
    t.datetime "next_run_at"
    t.datetime "last_run_at"
    t.integer "frequency", limit: 2
    t.integer "repeat_frequency", limit: 2
    t.integer "day_of_frequency", limit: 2
    t.integer "minute_of_day"
    t.datetime "start_date"
    t.datetime "end_date"
    t.integer "consecutive_failuers", limit: 2
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "schedulable_type", "user_id"], name: "index_scheduled_tasks_on_account_id_schedulable_type_and_user_id"
    t.index ["next_run_at", "status", "account_id"], name: "index_scheduled_tasks_on_next_run_at_and_status_and_account_id"
  end

  create_table "scoreboard_levels", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.integer "points"
    t.string "name"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "workspace_id", default: 2
    t.index ["account_id", "workspace_id"], name: "index_scoreboard_levels_on_acc_and_ws"
  end

  create_table "scoreboard_ratings", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.integer "resolution_speed"
    t.integer "score"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "workspace_id", default: 2
    t.index ["account_id", "resolution_speed", "workspace_id"], name: "index_scoreboard_ratings_on_acc_and_resolution_speed_and_ws"
  end

  create_table "section_picklist_value_mappings", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "section_id"
    t.bigint "picklist_id"
    t.integer "picklist_type", limit: 1
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "picklist_id", "picklist_type"], name: "index_sec_picklist_mappings_on_acc_id_and_picklist"
    t.index ["account_id", "section_id"], name: "index_sec_picklist_mappings_on_acc_id_and_section_id"
  end

  create_table "service_authentications", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "service_id"
    t.string "service_type"
    t.string "secret"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id"], name: "index_service_authentications_on_account_id"
  end

  create_table "service_forms", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name", null: false
    t.integer "version"
    t.boolean "deleted", default: false
    t.string "service_form_id"
    t.text "form_data", size: :medium
    t.integer "module_id", limit: 1, null: false
    t.boolean "active", default: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "workspace_id"
    t.index ["account_id", "module_id"], name: "index_service_forms_on_account_id_module_id"
  end

  create_table "servicebot_mappings", id: :bigint, unsigned: true, options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false, unsigned: true
    t.bigint "mappable_id", null: false, unsigned: true
    t.bigint "external_group_id", null: false, unsigned: true
    t.column "channel", 'tinyint unsigned', null: false
    t.json "additional_settings"
    t.string "channel_workspace_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "channel"], name: "index_servicebot_mappings_on_account_id_and_channel"
    t.index ["account_id", "mappable_id", "external_group_id", "channel"], name: "index_servicebot_mappings_on_account_group_ext_group_id_type", unique: true
  end

  create_table "shard_mappings", primary_key: "account_id", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "shard_name", null: false
    t.integer "status", default: 200, null: false
    t.string "pod_info", default: "poduseast1", null: false
    t.string "region", default: "us-east-1", null: false
  end

  create_table "sla_details", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.bigint "priority"
    t.integer "response_time"
    t.integer "resolution_time"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "sla_policy_id"
    t.boolean "override_bhrs", default: false
    t.bigint "account_id"
    t.boolean "escalation_enabled", default: true
    t.integer "response_time_unit", limit: 1
    t.integer "resolution_time_unit", limit: 1
    t.index ["account_id", "sla_policy_id"], name: "index_account_id_and_sla_policy_id_on_sla_details"
  end

  create_table "sla_policies", id: :bigint, unsigned: true, options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.text "description"
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.boolean "is_default", default: false
    t.text "escalations"
    t.text "conditions"
    t.integer "position"
    t.boolean "active", default: true
    t.boolean "deleted", default: false, null: false
    t.integer "policy_type", limit: 1, default: 0, null: false, unsigned: true
    t.integer "parent_entity", limit: 1, default: 0, null: false
    t.integer "workspace_id", default: 2
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.index %w(account_id workspace_id policy_type parent_entity api_name), name: "index_sla_policies_on_pt_accid_apiname", unique: true
    t.index ["account_id", "policy_type", "parent_entity", "name", "workspace_id"], name: "index_on_acc_id&policy_type&parent_entity&name&ws_id", unique: true
    t.index ["account_id", "policy_type", "position"], name: "index_on_account_id_and_policy_type_and_position"
  end

  create_table "smtp_mailboxes", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "email_config_id"
    t.bigint "account_id"
    t.string "server_name"
    t.string "user_name"
    t.text "password"
    t.integer "port"
    t.string "authentication"
    t.boolean "use_ssl"
    t.boolean "enabled", default: true
    t.string "domain"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "error_type", limit: 2
    t.index ["account_id", "email_config_id"], name: "index_mailboxes_on_account_id_email_config_id"
  end

  create_table "software_directory", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name", null: false
    t.string "publisher_name"
    t.string "logo_url"
    t.text "additional_data"
    t.integer "is_suite", default: 0
    t.index ["name"], name: "name", unique: true
  end

  create_table "solution_article_versions", charset: "utf8mb4", collation: "utf8mb4_bin", force: :cascade do |t|
    t.string "title"
    t.text "description", size: :long
    t.integer "status", limit: 1
    t.bigint "article_id", null: false
    t.bigint "account_id", null: false
    t.datetime "created_at", null: false
    t.bigint "created_by"
    t.datetime "updated_at", null: false
    t.bigint "updated_by"
    t.json "additional_data"
    t.index %w(account_id article_id), name: "index_solution_article_versions_acc_id_article_id"
    t.index ["article_id"], name: "index_solution_article_versions_article_id"
  end

  create_table "solution_articles", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "title", collation: "utf8mb4_bin"
    t.text "description", limit: 4294967295, collation: "utf8mb4_bin"
    t.bigint "user_id"
    t.bigint "folder_id"
    t.integer "status"
    t.integer "art_type"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "thumbs_up", default: 0
    t.integer "thumbs_down", default: 0
    t.bigint "account_id"
    t.text "desc_un_html", limit: 4294967295, collation: "utf8mb4_bin"
    t.bigint "import_id"
    t.integer "position"
    t.integer "approval_status", limit: 1
    t.integer "hits", default: 0
    t.datetime "modified_at"
    t.bigint "modified_by"
    t.text "additional_data"
    t.integer "inserted_into_tickets", default: 0
    t.string "language", limit: 6
    t.bigint "parent_id"
    t.boolean "outdated"
    t.integer "workspace_id", default: 2
    t.column "source", 'tinyint unsigned',  default: 1, null: false
    t.bigint "version_id"
    t.bigint "template_id"
    t.index %w(account_id template_id), name: "index_solution_articles_on_account_id_and_template_id"
    t.boolean "deleted", default: false, null: false
    t.index %w[account_id deleted], name: "index_solution_articles_on_account_id_and_deleted"
    t.index ["account_id", "folder_id", "created_at"], name: "index_solution_articles_on_acc_folder_created_at"
    t.index ["account_id", "folder_id", "position"], name: "index_solution_articles_on_account_id_and_folder_id_and_position"
    t.index ["account_id", "folder_id", "title"], name: "index_solution_articles_on_account_id_and_folder_id_and_title", length: { title: 10 }
    t.index ["account_id", "parent_id", "language"], name: "index_solution_articles_on_account_id_and_parent_id_and_language", unique: true
    t.index ["account_id", "workspace_id"], name: "index_solution_articles_on_account_id_and_workspace_id"
    t.index ["folder_id"], name: "index_solution_articles_on_folder_id"
  end

  create_table "solution_article_templates", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "title", null: false, collation: "utf8mb4_unicode_ci"
    t.string "description", collation: "utf8mb4_unicode_ci"
    t.text "content", limit: 4294967295, collation: "utf8mb4_unicode_ci"
    t.text "content_un_html", limit: 4294967295, collation: "utf8mb4_unicode_ci"
    t.boolean "deleted", default: false, null: false
    t.datetime "deleted_at"
    t.bigint "created_by_id", null: false
    t.bigint "modified_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index %w[account_id deleted], name: "idx_article_templates_account_deleted"
    t.index %w[account_id created_at], name: "idx_article_templates_account_created_at"
  end

  create_table "solution_categories", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.text "description"
    t.bigint "account_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "import_id"
    t.integer "position"
    t.boolean "is_default", default: false
    t.integer "workspace_id", default: 2
    t.json "additional_data"
    t.boolean "deleted", default: false, null: false
    t.index %w[account_id deleted], name: "index_solution_categories_on_account_id_and_deleted"
    t.index ["account_id", "name"], name: "index_solution_categories_on_account_id_and_name"
    t.index ["account_id", "workspace_id", "name"], name: "index_sol_ctg_on_acc_and_ws_and_name", unique: true
  end

  create_table "solution_folders", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.text "description"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "category_id"
    t.bigint "import_id"
    t.bigint "visibility"
    t.integer "position"
    t.boolean "is_default", default: false
    t.bigint "account_id"
    t.text "additional_data"
    t.integer "workspace_id", default: 2
    t.string "ancestry", limit: 600, collation: "utf8mb4_bin"
    t.boolean "deleted", default: false, null: false
    t.integer "portal_access_mode", limit: 1, default: 1
    t.index %w(account_id ancestry), name: "index_solution_folders_on_account_id_and_ancestry"
    t.index ["account_id", "category_id", "name"], name: "index_solution_folders_on_acc_cat_name"
    t.index ["account_id", "category_id", "position"], name: "index_solution_folders_on_acc_cat_pos"
    t.index %w[account_id deleted], name: "index_solution_folders_on_account_id_and_deleted"
    t.index ["account_id", "workspace_id", "category_id"], name: "index_solution_folders_on_acc_workspace_id_cat_id"
    t.index %w(account_id portal_access_mode), name: "index_solution_folders_on_portal_access_mode"
  end

  create_table "state_flows", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name", null: false
    t.string "description", limit: 500
    t.integer "status", limit: 2
    t.bigint "parent_id"
    t.bigint "account_id", null: false
    t.bigint "last_updated_user_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "workspace_id", default: 2
    t.json "condition_data"
    t.json "state_list"
    t.json "state_properties"
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.virtual "condition_data_value", type: :integer, as: "(case when (json_unquote(json_extract(`condition_data`,'$[0].value')) = 'null') then 0 else json_unquote(json_extract(`condition_data`,'$[0].value')) end)"
    t.index ["account_id", "workspace_id", "status", "name", "condition_data_value"], name: "index_state_flows_name_unique_ws", unique: true, length: { name: 100 }
    t.index %w(account_id workspace_id status condition_data_value api_name), name: 'index_state_flows_name_unique_ws_api_name', unique: true
  end

  create_table "state_transitions", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "transition_name"
    t.bigint "state_flow_id"
    t.bigint "from_state"
    t.bigint "to_state"
    t.bigint "account_id", null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.json "entry_criteria"
    t.json "action_data"
    t.index ["account_id", "state_flow_id", "transition_name"], name: "index_state_transitions_name_unique", unique: true, length: { transition_name: 100 }
  end

  create_table "status_page_module_mappings", primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false, unsigned: true
    t.bigint "status_page_id", null: false, unsigned: true
    t.bigint "module_id", null: false, unsigned: true
    t.integer "module_type", limit: 1, null: false, unsigned: true
    t.bigint "disruption_id", null: false, unsigned: true
    t.index %w(account_id module_type module_id status_page_id), name: "index_sp_module_mappings_on_acc_id_module_type_module_id_sp_id", unique: true
    t.index %w(account_id module_type status_page_id), name: "index_sp_module_mappings_on_acc_id_module_type_sp_id"
  end

  create_table "sub_section_fields", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "ticket_field_value_id"
    t.bigint "ticket_field_id"
    t.bigint "position"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "ticket_field_value_id"], name: "index_sub_section_fields_on_account_id_and_ticket_field_value_id"
  end

  create_table "subscription_addon_mappings", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "subscription_addon_id"
    t.bigint "account_id"
    t.bigint "subscription_id"
    t.integer "quantity"
  end

  create_table "subscription_addons", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.decimal "amount", precision: 10, scale: 2, default: "0.0"
    t.integer "renewal_period"
    t.integer "addon_type"
    t.datetime "created_at"
    t.datetime "updated_at"
  end

  create_table "subscription_announcements", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.text "message"
    t.datetime "starts_at"
    t.datetime "ends_at"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.text "title", null: false
    t.integer "notification_type", default: 1, null: false
    t.text "url"
    t.text "criteria"
  end

  create_table "subscription_currencies", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.string "billing_site"
    t.string "billing_api_key"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.decimal "exchange_rate", precision: 10, scale: 5
  end

  create_table "subscription_discounts", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.string "code"
    t.decimal "amount", precision: 6, scale: 2, default: "0.0"
    t.boolean "percent"
    t.date "start_on"
    t.date "end_on"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.boolean "apply_to_setup", default: true
    t.boolean "apply_to_recurring", default: true
    t.integer "trial_period_extension", default: 0
    t.bigint "plan_id"
    t.integer "life_time"
    t.integer "free_agents"
  end

  create_table "subscription_events", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.integer "code"
    t.text "info"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "subscription_plan_id"
    t.integer "subscription_discount_id"
    t.bigint "subscription_affiliate_id"
    t.integer "renewal_period"
    t.integer "total_agents"
    t.integer "free_agents"
    t.boolean "revenue_type"
    t.decimal "cmrr", precision: 10, scale: 2
    t.index ["created_at"], name: "index_subscription_events_on_created_at"
  end

  create_table "subscription_payments", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "subscription_id"
    t.decimal "amount", precision: 10, scale: 2, default: "0.0"
    t.string "transaction_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.boolean "setup"
    t.boolean "misc"
    t.bigint "subscription_affiliate_id"
    t.decimal "affiliate_amount", precision: 6, scale: 2, default: "0.0"
    t.text "meta_info"
    t.index ["account_id"], name: "index_subscription_payments_on_account_id"
    t.index ["subscription_id"], name: "index_subscription_payments_on_subscription_id"
  end

  create_table "subscription_plan_addons", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "subscription_addon_id"
    t.bigint "subscription_plan_id"
  end

  create_table "subscription_plans", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.decimal "amount", precision: 10, scale: 2
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "renewal_period", default: 1
    t.decimal "setup_amount", precision: 10, scale: 2
    t.integer "trial_period", default: 1
    t.integer "free_agents"
    t.decimal "day_pass_amount", precision: 10, scale: 2
    t.boolean "classic", default: false
    t.text "price"
    t.string "display_name"
  end

  create_table "subscriptions", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.decimal "amount", precision: 16, scale: 2
    t.datetime "next_renewal_at"
    t.string "card_number"
    t.string "card_expiration"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.string "state", default: "trial"
    t.bigint "subscription_plan_id"
    t.bigint "account_id"
    t.integer "renewal_period", default: 1
    t.string "billing_id"
    t.integer "agent_limit"
    t.integer "free_agents"
    t.bigint "subscription_discount_id"
    t.bigint "subscription_affiliate_id"
    t.decimal "day_pass_amount", precision: 10, scale: 2
    t.datetime "discount_expires_at"
    t.bigint "subscription_currency_id", default: 1
    t.decimal "referral_credits", precision: 10, scale: 2, default: "0.0"
    t.boolean "credits_given", default: false
    t.string "ubx_subscription_id"
    t.json "additional_info"
    t.datetime "cancelled_at"
    t.datetime "contract_end_date"
    t.index ["account_id", "ubx_subscription_id"], name: "index_subscriptions_on_account_id_and_ubx_subscription_id", unique: true
    t.index ["account_id"], name: "index_subscriptions_on_account_id"
    t.index ["subscription_currency_id"], name: "index_subscriptions_on_subscription_currency_id"
  end

  create_table "support_scores", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "account_id", null: false
    t.bigint "user_id"
    t.bigint "group_id"
    t.bigint "scorable_id"
    t.string "scorable_type"
    t.integer "score"
    t.integer "score_trigger"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "workspace_id", limit: 4, default: 2
    t.index ["account_id", "group_id", "created_at"], name: "index_support_scores_on_account_id_and_group_id_and_created_at"
    t.index ["account_id", "scorable_id", "scorable_type"], name: "index_support_scores_on_account_id_scorable_id_scorable_type", length: { scorable_type: 10 }
    t.index ["account_id", "user_id", "created_at"], name: "index_support_scores_on_account_id_and_user_id_and_created_at"
    t.index ['account_id', 'score_trigger', 'user_id', 'created_at', 'score'], name: 'idx_support_scores_acc_id_score_tri_user_id_created_at_score'
    t.index %w(account_id score_trigger created_at), name: "idx_accid_score_trigger_created_at"
  end

  create_table "survey_handles", id: false, options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "account_id"
    t.bigint "surveyable_id"
    t.string "surveyable_type"
    t.string "id_token"
    t.integer "sent_while"
    t.bigint "response_note_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "survey_id"
    t.bigint "survey_result_id"
    t.boolean "rated", default: false
    t.index ["account_id", "id_token"], name: "index_on_account_id_and_token"
    t.index ["id"], name: "survey_handles_id"
  end

  create_table "survey_question_choices", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "survey_question_id", null: false
    t.string "option", collation: "utf8mb4_bin"
    t.integer "emoticon", limit: 2, unsigned: true
    t.integer "rating"
    t.integer "position"
    t.boolean "deleted", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index %w(account_id survey_question_id rating position), name: "idx_account_id_survey_question_id_position_rating"
  end

  create_table "survey_questions", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "survey_id", null: false
    t.bigint "account_id", null: false
    t.string "question", limit: 1024, collation: "utf8mb4_bin"
    t.integer "question_properties", limit: 2, unsigned: true
    t.integer "question_type"
    t.integer "position"
    t.boolean "deleted", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
  end

  create_table "survey_remarks", id: false, options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "account_id"
    t.bigint "note_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "survey_result_id"
    t.index ["account_id", "note_id"], name: "index_on_account_id_and_note_id"
    t.index ["id"], name: "survey_remarks_id"
    t.index ["survey_result_id", "account_id"], name: "index_survey_remarks_on_survey_result_id_and_account_id"
  end

  create_table "survey_results", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "account_id", null: false
    t.bigint "survey_id"
    t.bigint "surveyable_id"
    t.string "surveyable_type"
    t.bigint "customer_id"
    t.bigint "agent_id"
    t.bigint "response_note_id"
    t.bigint "remark_note_id"
    t.integer "rating"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "group_id"
    t.text "response_data"
    t.integer "workspace_id"
    t.index ["account_id", "created_at"], name: "index_survey_results_on_account_id_and_created_at"
    t.index ["account_id", "survey_id"], name: "index_survey_results_on_account_id_and_survey_id"
    t.index ["account_id", "surveyable_id", "surveyable_type"], name: "index_survey_results_on_surveyable_id_and_surveyable_type"
    t.index ["account_id", "workspace_id", "survey_id"], name: "index_survey_results_on_accid_wsid_surveyid"
    t.index ["remark_note_id", "account_id"], name: "index_survey_results_on_remark_note_id_and_account_id"
  end

  create_table 'survey_triggers', options: 'ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci', force: :cascade do |t|
    t.bigint 'account_id', null: false
    t.string 'name', null: false
    t.string 'description', limit: 1000
    t.integer "trigger_type", limit: 1, null: false, unsigned: true
    t.boolean 'active', default: false
    t.integer 'position', limit: 2, unsigned: true
    t.integer 'workspace_id', default: 2, null: false
    t.string 'survey_id', null: false
    t.integer 'module_id', limit: 1, null: false, unsigned: true
    t.json 'channels'
    t.json 'survey_info'
    t.text 'event'
    t.text 'config'
    t.json 'audience'
    t.string 'api_name'
    t.bigint 'created_by', null: false, unsigned: true
    t.bigint 'updated_by', null: false, unsigned: true
    t.datetime 'created_at', null: false
    t.datetime 'updated_at', null: false
    t.index %w(account_id name), name: 'index_survey_triggers_on_account_id_and_name', unique: true
    t.index %w(account_id workspace_id), name: 'index_survey_triggers_on_account_id_workspace_id'
    t.index %w(account_id workspace_id name), name: 'index_survey_triggers_on_account_id_workspace_id_name'
    t.index %w(account_id workspace_id survey_id), name: 'index_survey_triggers_on_account_id_workspace_id_survey_id'
    t.index %w(account_id workspace_id trigger_type), name: 'index_survey_triggers_on_account_id_workspace_id_trigger_type'
  end

  create_table "surveys", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.text "link_text"
    t.integer "send_while"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.string "happy_text", default: "Awesome"
    t.string "neutral_text", default: "Just Okay"
    t.string "unhappy_text", default: "Not Good"
    t.string "name", collation: "utf8mb4_bin"
    t.bigint "user_id"
    t.text "config"
    t.boolean "active", default: false
    t.integer "position", limit: 2, unsigned: true
    t.integer "workspace_id"
    t.index ["account_id", "name"], name: "index_surveys_on_account_id_and_name", unique: true, length: { name: 100 }
    t.index ["account_id", "position"], name: "index_surveys_on_position"
    t.index ["account_id", "workspace_id", "name"], name: "index_surveys_on_accid_wsid_name"
  end

  create_table "task_comments", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "task_id", null: false
    t.string "comment"
    t.bigint "user_id", null: false
    t.bigint "account_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "task_id"], name: "index_comments_on_account_and_task_id"
  end

  create_table "task_dependencies", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.bigint "predecessor_id", null: false
    t.bigint "successor_id", null: false
    t.bigint "account_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "project_id"], name: "index_dependencies_on_account_and_project_id"
  end

  create_table "task_forms", id: { type: :bigint, unsigned: true }, charset: "utf8mb3", collation: "utf8mb3_unicode_ci", options: "/*!50100 TABLESPACE `innodb_system` */ ENGINE=InnoDB", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.integer "version"
    t.string "service_form_id"
    t.bigint "task_id", null: false
    t.boolean "active", default: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index %w(account_id task_id), name: "index_task_forms_on_account_id_and_task_id", unique: true
  end

  create_table "task_watchers", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "task_id", null: false
    t.bigint "user_id", null: false
    t.bigint "account_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "task_id"], name: "index_watchers_on_account_and_task_id"
  end

  create_table "ticket_archived_data", primary_key: %w(id account_id), options: "ENGINE=InnoDB\n/*!50100 PARTITION BY HASH (`account_id`)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "account_id", null: false
    t.integer "workspace_id", default: 2
    t.bigint "ticket_id", null: false
    t.string "lego_uuid", null: false
    t.text "meta_data", limit: 16777215
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "requester_id"
    t.bigint "responder_id"
    t.bigint "status"
    t.integer "source"
    t.string "subject", collation: "utf8mb4_bin"
    t.bigint "display_id"
    t.bigint "owner_id"
    t.bigint "group_id"
    t.datetime "due_by"
    t.datetime "frDueBy"
    t.boolean "isescalated"
    t.bigint "priority"
    t.boolean "fr_escalated"
    t.string "ticket_type"
    t.integer "urgency", limit: 2
    t.integer "impact", limit: 2
    t.bigint "department_id_value"
    t.string "category"
    t.string "sub_category"
    t.string "item_category"
    t.string "access_token"
    t.datetime "archived_at"
    t.index ["account_id", "category", "created_at"], name: "index_account_id_category_and_created_at"
    t.index ["account_id", "created_at", "id"], name: "index_account_id_and_created_at_and_id"
    t.index ["account_id", "department_id_value", "created_at"], name: "index_account_id_department_id_and_created_at"
    t.index ["account_id", "display_id"], name: "index_ticket_archived_data_on_account_id_and_display_id", unique: true
    t.index ["account_id", "due_by", "id"], name: "index_account_id_and_due_by_and_id"
    t.index ["account_id", "group_id", "created_at"], name: "index_account_id_group_id_and_created_at"
    t.index ["account_id", "requester_id", "updated_at"], name: "index_account_id_requester_id_and_updated_at"
    t.index ["account_id", "responder_id", "created_at", "status"], name: "index_account_id_responder_id_status_and_created_at"
    t.index ["account_id", "status", "created_at"], name: "index_status_account_id_created"
    t.index ["account_id", "ticket_id"], name: "index_ticket_archived_data_on_account_id_ticket_id", unique: true
    t.index ["account_id", "workspace_id"], name: "index_ticket_archived_data_on_account_id_workspace_id"
    t.index %w(access_token account_id), name: "index_ticket_archived_data_on_access_token_and_account_id", unique: true, length: { access_token: 15 }
  end

  create_table "ticket_form_fields", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "form_id"
    t.bigint "ticket_field_id"
    t.string "ff_col_name"
    t.string "field_alias"
    t.bigint "position"
    t.boolean "sub_section_field"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "form_id", "ticket_field_id"], name: "index_form_tkt_fields_on_acc_id_and_form_id_and_field_id", unique: true
    t.index ["account_id", "form_id"], name: "index_ticket_form_fields_on_account_id_and_form_id"
  end

  create_table "ticket_mappings", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "predecessor_ticket_id", null: false
    t.bigint "successor_ticket_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "account_id", null: false
    t.index ["account_id", "predecessor_ticket_id", "successor_ticket_id"], name: "index_ticket_mappings_on_pred_tkt_id_suc_tkt_id_acc_id", unique: true
    t.index ["account_id", "predecessor_ticket_id"], name: "index_ticket_mappings_on_account_id_predecessor_ticket_id"
    t.index ["account_id", "successor_ticket_id"], name: "index_ticket_mappings_on_account_id_successor_ticket_id"
  end

  create_table "time_off_requests", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.datetime "start_date", null: false
    t.datetime "end_date", null: false
    t.bigint "user_id", null: false
    t.bigint "requested_by_id", null: false
    t.timestamps
    t.index  %w(account_id user_id start_date), name: "index_time_off_requests_on_account_id_user_id_start_date"
  end

  create_table "topics", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "forum_id"
    t.bigint "user_id"
    t.string "title"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "hits", default: 0
    t.integer "sticky", default: 0
    t.integer "posts_count", default: 0
    t.datetime "replied_at"
    t.boolean "locked", default: false
    t.bigint "replied_by"
    t.bigint "last_post_id"
    t.bigint "account_id"
    t.integer "stamp_type"
    t.boolean "send_email", default: false
    t.bigint "import_id"
    t.integer "user_votes", default: 0
    t.boolean "published", default: false
    t.datetime "planned_start_date", null: false
    t.datetime "planned_end_date"
    t.integer "visibility", limit: 1, default: 1, null: false
    t.text "cc_list"
    t.bigint "merged_topic_id"
    t.integer "int_tc01"
    t.integer "int_tc02"
    t.integer "int_tc03"
    t.integer "int_tc04"
    t.integer "int_tc05"
    t.bigint "long_tc01"
    t.bigint "long_tc02"
    t.datetime "datetime_tc01"
    t.datetime "datetime_tc02"
    t.boolean "boolean_tc01", default: false
    t.boolean "boolean_tc02", default: false
    t.string "string_tc01"
    t.string "string_tc02"
    t.text "text_tc01"
    t.text "text_tc02"
    t.integer "workspace_id"
    t.boolean "visible_in_portal", default: true
    t.column "grouped_visibility_options", 'tinyint unsigned'
    t.text "additional_config"
    t.index ["account_id", "visibility", "planned_start_date", "planned_end_date"], name: "index_topics_on_account_id_and_visibility_and_dates"
    t.index ["account_id", "workspace_id"], name: "index_topics_on_account_and_workspace_id"
  end

  create_table "trial_subscriptions", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.datetime "ends_at", null: false
    t.integer "from_plan", limit: 1, null: false, unsigned: true
    t.integer "trial_plan", limit: 1, null: false, unsigned: true
    t.integer "result_plan", limit: 1, unsigned: true
    t.bigint "actor_id", null: false
    t.bigint "account_id", null: false
    t.integer "status", limit: 1, null: false, unsigned: true
    t.integer "result", limit: 1, unsigned: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "skip_validation_type", limit: 1
    t.index ["account_id", "status"], name: "index_trial_subscriptions_on_account_id_and_status"
  end

  create_table "user_accesses", id: false, options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "access_id", null: false
    t.bigint "account_id", null: false
    t.index ["access_id"], name: "index_user_accesses_on_access_id"
    t.index ["account_id"], name: "index_user_accesses_on_account_id"
    t.index ["user_id"], name: "index_user_accesses_on_user_id"
  end

  create_table "user_emails", id: false, options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "user_id", null: false
    t.string "email"
    t.bigint "account_id", null: false
    t.string "perishable_token"
    t.boolean "verified", default: false
    t.boolean "primary_role", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "perishable_token"], name: "index_account_id_perishable_token"
    t.index ["account_id", "user_id", "primary_role"], name: "index_account_id_user_id_primary_role"
    t.index ["email", "account_id"], name: "index_user_emails_on_email_and_account_id", unique: true
    t.index ["id"], name: "user_emails_id"
  end

  create_table "user_portal_mappings", primary_key: %w[id account_id], charset: "utf8mb4", collation: "utf8mb4_unicode_ci", options: "ENGINE=InnoDB\n/*!50100 PARTITION BY HASH (`account_id`)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false
    t.bigint "user_id", null: false
    t.json "portal_ids"
    t.json "portal_versions"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: 3, null: false
    t.index "`account_id`, (cast(`portal_ids` as unsigned array))", name: "index_user_portal_mappings_on_account_id_portal_ids_mvi"
    t.index %w[account_id user_id], name: "index_user_portal_mappings_on_acc_id_user_id", unique: true
  end

  create_table "user_roles", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "user_id"
    t.bigint "role_id"
    t.bigint "account_id"
    t.integer "scope", limit: 1, default: 0, null: false
    t.bigint "group_id"
    t.integer "workspace_id"
    t.string "fid_uid"
    t.index ["role_id"], name: "index_user_roles_on_role_id"
    t.index ["user_id"], name: "index_user_roles_on_user_id"
    t.index %w(account_id role_id user_id), name: "idx_acid_roid_uid"
  end

  create_table "users", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.string "name", default: "", null: false
    t.string "email"
    t.string "crypted_password"
    t.string "password_salt"
    t.string "persistence_token", null: false
    t.datetime "last_login_at"
    t.datetime "current_login_at"
    t.string "last_login_ip"
    t.string "current_login_ip"
    t.integer "login_count", default: 0, null: false
    t.integer "failed_login_count", default: 0, null: false
    t.string "single_access_token"
    t.string "perishable_token"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "account_id", null: false
    t.boolean "active", default: false, null: false
    t.bigint "customer_id"
    t.string "job_title"
    t.string "second_email"
    t.string "phone"
    t.string "mobile"
    t.string "twitter_id"
    t.text "description"
    t.string "time_zone"
    t.integer "posts_count", default: 0
    t.datetime "last_request_at"
    t.boolean "deleted", default: false
    t.integer "user_role"
    t.boolean "delta", default: true, null: false
    t.bigint "import_id"
    t.string "fb_profile_id"
    t.string "language", default: "en"
    t.boolean "blocked", default: false
    t.datetime "blocked_at"
    t.string "address"
    t.datetime "deleted_at"
    t.boolean "whitelisted", default: false
    t.string "external_id"
    t.string "string_uc01"
    t.text "text_uc01"
    t.boolean "helpdesk_agent", default: false
    t.string "privileges", default: "0"
    t.string "string_uc02"
    t.string "string_uc03"
    t.bigint "string_uc04"
    t.string "string_uc05"
    t.string "string_uc06"
    t.bigint "location_id"
    t.text "privileges_adv"
    t.boolean "vip_user", default: false
    t.bigint "business_calendar_id"
    t.bigint "work_schedule_id"
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.boolean "api_key_enabled", default: false
    t.string "mobile_persistent_token"
    t.index ["account_id", "api_name"], name: "index_users_on_accid_apiname", unique: true
    t.index ["account_id", "external_id"], name: "index_users_on_account_id_and_external_id", unique: true, length: { external_id: 50 }
    t.index ["account_id", "import_id"], name: "index_users_on_account_id_and_import_id", unique: true
    t.index ["account_id", "mobile"], name: "index_users_on_account_id_mobile"
    t.index ["account_id", "name", "string_uc02", "helpdesk_agent"], name: "acc_id_first_last_name_agent"
    t.index ["account_id", "phone"], name: "index_users_on_account_id_phone"
    t.index ["email", "account_id"], name: "index_users_on_email_and_account_id", unique: true
    t.index ["job_title", "account_id"], name: "index_users_job_title_and_account"
    t.index ["name", "account_id"], name: "index_users_on_name_and_account"
    t.index ["perishable_token", "account_id"], name: "index_users_on_perishable_token_and_account_id"
    t.index ["persistence_token", "account_id"], name: "index_users_on_persistence_token_and_account_id"
    t.index ["single_access_token", "account_id"], name: "index_users_on_account_id_and_single_access_token", unique: true
    t.index %w(account_id helpdesk_agent user_role name), name: "idx_acc_help_agent_user_role_name"
    t.index %w(account_id location_id), name: "index_users_on_account_id_location_id"
  end

  create_table "va_rules", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.text "description"
    t.string "match_type"
    t.text "filter_data"
    t.text "action_data", limit: 16777215
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "account_id"
    t.integer "rule_type"
    t.boolean "active"
    t.integer "position"
    t.integer "workspace_id"
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.index %w(account_id rule_type workspace_id api_name), name: "index_va_rules_on_acc_id_rule_type_workspace_id_api_name", unique: true
    t.index ["account_id", "rule_type", "workspace_id", "position"], name: "index_va_rules_on_acc_id_rule_type_ws_id_position"
  end

  create_table "votes", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.boolean "vote", default: false
    t.datetime "created_at", null: false
    t.string "voteable_type", limit: 30
    t.bigint "voteable_id", default: 0, null: false
    t.bigint "user_id", default: 0, null: false
    t.bigint "account_id"
    t.index ["account_id", "voteable_type", "voteable_id"], name: "index_votes_on_account_id_and_voteable_type_and_voteable_id"
    t.index ["user_id"], name: "fk_votes_user"
  end

  create_table "wf_filters", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "type"
    t.string "name"
    t.text "data"
    t.bigint "user_id"
    t.string "model_class_name"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "account_id"
    t.integer "workspace_id"
    t.index ["account_id", "type", "workspace_id"], name: "wf_filters_on_account_id_type_ws"
  end

  create_table "whitelist_users", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "user_id"
    t.bigint "account_id"
  end

  create_table "whitelisted_ips", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.boolean "enabled"
    t.text "ip_ranges"
    t.boolean "applies_only_to_agents"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.bigint "portal_id"
    t.index ["account_id"], name: "index_whitelisted_ips_on_account_id"
    t.index %w[account_id portal_id], name: "index_whitelisted_ips_on_account_id_and_portal_id"
  end

  create_table "widgets", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.string "description"
    t.text "script"
    t.bigint "application_id"
    t.text "options"
  end

  create_table "work_schedules", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "business_calendar_id"
    t.string "name"
    t.text "description"
    t.boolean "is_default", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.index ["account_id"], name: "index_work_schedules_on_account_id"
    t.index  %w(account_id api_name), name: "index_work_schedule_on_accid_apiname", unique: true
  end

  create_table "workflow_events", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "workflow_id"
    t.bigint "account_id"
    t.integer "wf_node"
    t.string "label"
    t.text "data"
    t.text "flow"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "additional_config"
    t.integer "workspace_id"
    t.index %w(account_id workflow_id), name: "index_workflow_events_on_account_id_and_workflow_id"
    t.index ["account_id", "workspace_id", "workflow_id"], name: "index_workflow_events_on_accid_wsid_workflowid"
  end

  create_table "subflow_defs", charset: "utf8mb3", collation: "utf8mb3_unicode_ci", options: "/*!50100 TABLESPACE `innodb_system` */ ENGINE=InnoDB", force: :cascade do |t|
    t.bigint "workflow_id"
    t.bigint "account_id"
    t.integer "wf_node"
    t.text "input_data"
    t.text "output_data"
    t.text "loop_data"
    t.text "flow"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "additional_config"
    t.index %w(account_id workflow_id), name: "index_subflow_defs_on_account_id_and_workflow_id"
  end

  create_table "workflow_node_mappings", charset: "utf8mb3", collation: "utf8mb3_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "wf_node_id", null: false
    t.bigint "subflow_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index %w(account_id wf_node_id), name: "index_on_account_id_wf_node_id"
    t.index %w(account_id subflow_id wf_node_id), name: "index_on_account_id_subflow_id_wf_node_id", unique: true
  end

  create_table "workflow_nodes", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "wf_event_id"
    t.string "label"
    t.integer "wf_node"
    t.text "data", limit: 16777215
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "subflow_def_id"
    t.bigint "workflow_id"
    t.text "additional_config"
    t.index ["account_id", "wf_event_id"], name: "index_workflow_nodes_on_account_id_and_event_id"
    t.index %w(account_id wf_event_id wf_node), name: "index_workflow_nodes_on_acc_id_and_event_id_and_wf_node"
    t.index %w(account_id subflow_def_id wf_node), name: "index_workflow_nodes_on_acc_id_and_subflow_def_id_and_wf_node"
    t.index %w(account_id workflow_id wf_node), name: "index_workflow_nodes_on_acc_id_and_workflow_id_and_wf_node", unique: true
  end

  create_table "workflows", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string "name"
    t.bigint "account_id"
    t.text "description"
    t.integer "status", limit: 2
    t.bigint "parent_id"
    t.integer "position"
    t.integer "module_id"
    t.text "additional_config", limit: 16777215
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "last_updated_user_id"
    t.integer "workflow_type", limit: 2, unsigned: true
    t.integer "workspace_id"
    t.string "api_name"
    t.bigint "created_by"
    t.datetime "activated_at"
    t.datetime "deactivated_at"
    t.bigint "activated_by"
    t.bigint "deactivated_by"
    t.boolean "deleted", default: false, null: false
    t.index ["account_id", "workspace_id", "module_id", "status", "api_name"], name: "index_workflows_on_accid_ws_id_mod_id_apiname", unique: true
    t.index ["account_id", "module_id", "position"], name: "index_workflows_on_account_id_module_id_position"
    t.index ["account_id", "workspace_id", "module_id", "position"], name: "index_workflows_on_accid_wsid_modid_position"
    t.index ["account_id", "workspace_id", "module_id", "status", "name"], name: "index_workflows_on_accid_wsid_modid_name_status", unique: true
  end

  create_table "workspace_accesses", primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "account_id", null: false
    t.bigint "workspace_id", null: false
    t.bigint "access_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index %w[account_id workspace_id access_id], name: "index_workspace_accesses_acc_id_ws_id_access_id"
    t.index %w[account_id access_id], name: "index_workspace_accesses_acc_id_access_id"
  end

  create_table "workspace_entities", primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false
    t.bigint "workspace_id", null: false
    t.bigint "entity_id", null: false
    t.datetime "created_at", null: false
    t.index %w[account_id workspace_id entity_id], name: "index_workspace_entities_on_account_workspace_entity", unique: true
    t.index ["entity_id"], name: "index_workspace_entities_on_entity_id"
  end

  create_table "workspace_privileges", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.integer "workspace_id", null: false
    t.bigint "user_id", null: false
    t.text "privileges_adv"
    t.bigint "scopes", default: 0
    t.json "privilege_scope"
    t.boolean "leader", default: false, null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.integer "scoreboard_level_id", limit: 8
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.index ["account_id", "workspace_id", "api_name"], name: "index_workspace_privileges_on_accid_apiname", unique: true
    t.index %w[account_id user_id workspace_id], name: "index_workspace_privileges_on_account_id_user_id_workspace_id", unique: true
  end

  create_table "workspace_shared_settings", primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "account_id", null: false
    t.integer "workspace_id", null: false
    t.integer "setting_type_id", limit: 2, null: false
    t.bigint "setting_id", null: false
    t.bigint "created_by", null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index %w[account_id workspace_id setting_type_id setting_id], name: "index_ws_shared_stg_on_acc_id_ws_id_stg_type_stg_id", unique: true
  end

  create_table "workspace_strategies", primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "account_id", null: false
    t.integer "workspace_id", null: false
    t.integer "strategy_type", limit: 1, null: false
    t.json "meta_data", null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index %w[account_id workspace_id], name: "index_workspace_strategies_on_acc_id_ws_id", unique: true
  end

  create_table "workspaces", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name"
    t.integer "display_id"
    t.string "description", limit: 2000
    t.boolean "primary", default: false
    t.boolean "restricted", default: false
    t.integer "state", limit: 1, unsigned: true
    t.integer "template_type", limit: 1, null: false, unsigned: true
    t.datetime "created_at"
    t.datetime "updated_at"
    t.datetime "published_at"
    t.bigint "published_by"
    t.text "preferences", limit: 16777215
    t.string "api_name"
    t.bigint "created_by"
    t.bigint "updated_by"
    t.integer "position", default: 0, null: false
    t.index ["account_id", "display_id"], name: "index_workspaces_on_account_id_and_display_id", unique: true
    t.index ["account_id", "name"], name: "index_workspaces_on_account_and_name", unique: true
    t.index ["account_id", "api_name"], name: "index_workspaces_on_accid_apiname", unique: true
  end

  create_table "workspace_field_data", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "workspace_id", null: false
    t.bigint "workspace_form_id", null: false
    t.integer "cf_number01"
    t.integer "cf_number02"
    t.integer "cf_number03"
    t.integer "cf_number04"
    t.integer "cf_number05"
    t.integer "cf_number06"
    t.integer "cf_number07"
    t.integer "cf_number08"
    t.integer "cf_number09"
    t.integer "cf_number10"
    t.integer "cf_number11"
    t.integer "cf_number12"
    t.integer "cf_number13"
    t.integer "cf_number14"
    t.integer "cf_number15"
    t.bigint "cf_bigint01"
    t.bigint "cf_bigint02"
    t.bigint "cf_bigint03"
    t.bigint "cf_bigint04"
    t.bigint "cf_bigint05"
    t.bigint "cf_bigint06"
    t.bigint "cf_bigint07"
    t.bigint "cf_bigint08"
    t.bigint "cf_bigint09"
    t.bigint "cf_bigint10"
    t.bigint "cf_bigint11"
    t.bigint "cf_bigint12"
    t.bigint "cf_bigint13"
    t.bigint "cf_bigint14"
    t.bigint "cf_bigint15"
    t.decimal "cf_decimal01", precision: 10, scale: 2
    t.decimal "cf_decimal02", precision: 10, scale: 2
    t.decimal "cf_decimal03", precision: 10, scale: 2
    t.decimal "cf_decimal04", precision: 10, scale: 2
    t.decimal "cf_decimal05", precision: 10, scale: 2
    t.decimal "cf_decimal06", precision: 10, scale: 2
    t.decimal "cf_decimal07", precision: 10, scale: 2
    t.decimal "cf_decimal08", precision: 10, scale: 2
    t.decimal "cf_decimal09", precision: 10, scale: 2
    t.decimal "cf_decimal10", precision: 10, scale: 2
    t.datetime "cf_date01"
    t.datetime "cf_date02"
    t.datetime "cf_date03"
    t.datetime "cf_date04"
    t.datetime "cf_date05"
    t.datetime "cf_date06"
    t.datetime "cf_date07"
    t.datetime "cf_date08"
    t.datetime "cf_date09"
    t.datetime "cf_date10"
    t.boolean "cf_boolean01", default: false
    t.boolean "cf_boolean02", default: false
    t.boolean "cf_boolean03", default: false
    t.boolean "cf_boolean04", default: false
    t.boolean "cf_boolean05", default: false
    t.boolean "cf_boolean06", default: false
    t.boolean "cf_boolean07", default: false
    t.boolean "cf_boolean08", default: false
    t.boolean "cf_boolean09", default: false
    t.boolean "cf_boolean10", default: false
    t.boolean "cf_boolean11", default: false
    t.boolean "cf_boolean12", default: false
    t.boolean "cf_boolean13", default: false
    t.boolean "cf_boolean14", default: false
    t.boolean "cf_boolean15", default: false
    t.index %w[account_id workspace_id], name: "index_workspace_field_data_on_account_id_and_workspace_id"
  end

  create_table "workspace_field_text_data", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "workspace_id", null: false
    t.bigint "workspace_form_id", null: false
    t.json "blob"
    t.index %w[account_id workspace_id], name: "index_workspace_text_field_data_on_account_id_and_workspace_id"
  end

  create_table "yammer_feeds", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "yammer_feed_id"
    t.bigint "account_id"
    t.integer "parent", limit: 1
    t.bigint "local_integratable_id"
    t.string "local_integratable_type", limit: 20
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["yammer_feed_id", "account_id"], name: "index_yammer_feed_id", unique: true
  end

  create_table "itil_collabs", :force => true do |t|
    t.integer  "account_id",                             limit: 8,     null: false
    t.column   "channel",            'tinyint unsigned',    default: 0,   null: false
    t.integer  "context_id",                             limit: 8,     null: false
    t.integer  "group_id",                   limit: 8, default: 0,     null: false
    t.string   "context_type",                                         null: false
    t.integer  "created_by",                             limit:8,      null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index %w(account_id channel context_id context_type group_id), name: "index_itil_collabs_on_account_and_channel_and_context_and_group", unique: true
  end

  create_table "itil_collab_meetings", force: true do |t|
    t.integer  "account_id",                             limit: 8,     null: false
    t.column   "channel",            'tinyint unsigned',    default: 0,   null: false
    t.integer  "context_id",                             limit: 8,     null: false
    t.string   "context_type",                                         null: false
    t.integer  "created_by",                             limit:8,      null: false
    t.text   "link",                                     limit:1000,   null: false
    t.string  "subject",                                              null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index %w(account_id channel context_id context_type), name: "index_itil_collabs_meet_on_account_and_channel_and_context", unique: true
  end

  create_table "document_templates", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name", null: false
    t.text "description", collation: "utf8mb4_bin"
    t.integer "state", limit: 1, default: 0, unsigned: true
    t.integer "workspace_id", default: 2, null: false
    t.bigint "esign_app_id", unsigned: true
    t.json "configs"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.string "api_name"
    t.boolean "restricted", default: false
    t.bigint "created_by"
    t.bigint "updated_by"
    t.bigint "storage_app_id"
    t.json "storage_config"
    t.boolean "deleted", default: false, null: false
    t.index ["account_id", "workspace_id", "api_name"], name: "index_doc_templates_on_accid_wsid_apiname", unique: true
    t.index ["account_id", "workspace_id" , "name"], name: "index_doc_templates_on_acc_and_ws_and_name", unique: true
    t.index %w(account_id storage_app_id), name: "index_doc_templates_on_account_id_and_storage_app_id"
    t.index %w(account_id name), name: "index_doc_templates_on_account_id_and_name"
  end

  create_table "document_template_forms", primary_key: %w[id account_id], charset: "utf8mb4", collation: "utf8mb4_unicode_ci", options: "/*!50100 TABLESPACE `innodb_system` */ ENGINE=InnoDB", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false
    t.string "name"
    t.string "description"
    t.integer "version", limit: 2, unsigned: true
    t.boolean "active"
    t.boolean "deleted"
    t.string "service_form_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.binary "serialized_form", size: :medium
    t.bigint "template_id"
    t.index %w(account_id template_id), name: "index_on_account_id_template_id", unique: true
  end

  create_table "offboarding_data", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "requestable_id", null: false
    t.string "requestable_type", null: false
    t.integer "actor_id", limit: 1
    t.datetime "created_at"
    t.datetime "updated_at"
    t.json "field_data"
    t.json "asset_data"
    t.json "software_data"
    t.json "itam_asset_data"
    t.json "itam_software_data"
    t.json "itam_device_data"
    t.json "itam_resource_data"
    t.json "itam_business_service_data"
    t.index ["account_id", "requestable_id", "requestable_type", "actor_id"], name: "index_on_account_id_requestable_id_requestable_type_actor_id"
  end

  create_table "offboarding_requests", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false
    t.integer "status", limit: 1, default: 1
    t.string "actors_resp_status"
    t.json "request_data", null: false
    t.bigint "requester_id", null: false
    t.bigint "ticket_id"
    t.bigint "display_id"
    t.datetime "created_at"
    t.datetime "updated_at"
    t.datetime "closed_at"
    t.datetime "status_changed_at"
    t.bigint "created_by"
    t.index ["account_id", "display_id"], name: "index_offboarding_requests_on_account_id_and_display_id", unique: true
    t.index ["account_id", "requester_id", "status"], name: "index_offboarding_requests_on_account_id_requester_id_status"
  end

  create_table "subscription_trials", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "account_id", null: false
    t.datetime "ends_at", null: false
    t.column "entity_type", 'tinyint unsigned', null: false
    t.bigint "entity_id", null: false # Having this has bigint to maintain the consistency with subscription_addon_id
    t.column "status", 'tinyint unsigned', null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "status", "entity_type", "entity_id"], name: "index_subscription_trials_on_acc_id_status_entity_type_entity_id"
  end

  create_table "catalog_requested_documents", primary_key: %w[id account_id], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false
    t.boolean "active", default: false
    t.integer "status", limit: 1, default: 0, unsigned: true
    t.bigint "esign_app_id", unsigned: true
    t.bigint "requested_item_id", null: false
    t.bigint "template_id", null: false
    t.bigint "note_id", null: true
    t.bigint "user_id", null: false
    t.bigint 'version_id'
    t.json 'meta'
    t.boolean "restricted", default: false
    t.bigint "storage_app_id"
    t.integer "storage_status", limit: 2
    t.datetime "created_at"
    t.datetime "updated_at"
    t.string "signature_request_id"
    t.datetime "generated_at"
    t.datetime "signed_at"
    t.bigint "owner_id"
    t.bigint "group_id"
    t.bigint "workspace_id"
    t.index ["account_id", "user_id"], name: "index_requested_doc_on_account_id_user_id"
    t.index ["account_id", "note_id"], name: "index_requested_doc_on_acc_and_note_id", unique: true
  end

  create_table "requested_document_values", primary_key: %w[id account_id], charset: "utf8mb4", collation: "utf8mb4_unicode_ci", options: "ENGINE=InnoDB\n/*!50100 PARTITION BY HASH (`account_id`)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false
    t.bigint "template_form_id"
    t.bigint "requested_document_id", null: false
    t.json "cf_str"
    t.json "cf_text"
    t.json "cf_int"
    t.json "cf_decimal"
    t.json "cf_date"
    t.json "cf_boolean"
    t.json "cf_lookup"
    t.json "cf_dropdown"
    t.json "cf_msf"
    t.index %w(account_id requested_document_id), name: "index_on_account_id_requested_document_id", unique: true
  end

  create_table 'itil_module_mappings', primary_key: ['id', 'account_id'], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint 'id', null: false, unsigned: true, auto_increment: true
    t.bigint 'account_id'
    t.bigint 'primary_item_id'
    t.string 'primary_item_type'
    t.bigint 'secondary_item_id'
    t.string 'secondary_item_type'
    t.datetime 'created_at'
    t.datetime 'updated_at'
    t.index ['account_id', 'primary_item_id', 'primary_item_type', 'secondary_item_type'], name: 'index_itil_module_mappings_on_account_and_primary_type'
    t.index ['account_id', 'secondary_item_id', 'secondary_item_type', 'primary_item_type'], name: 'index_itil_module_mappings_on_account_and_secondary_type'
    t.index ['account_id', 'primary_item_id', 'primary_item_type', 'secondary_item_id', 'secondary_item_type'], name: "index_acc_id_primary_secondary", unique: true
  end

  create_table 'itil_watchers', primary_key: ['id', 'account_id'], options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint 'id', null: false, unsigned: true, auto_increment: true
    t.bigint 'account_id', null: false
    t.bigint 'user_id', null: false
    t.bigint 'watchable_id', null: false
    t.string 'watchable_type', null: false
    t.datetime 'created_at'
    t.datetime 'updated_at'
    t.index ['account_id', 'user_id', 'watchable_id', 'watchable_type'], name: "index_account_id_and_user_id_and_watchable_id_and_type", unique: true
  end

  create_table 'signature_requests', primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint 'id', null: false, unsigned: true, auto_increment: true
    t.bigint 'account_id', null: false
    t.bigint 'requested_item_id', null: false
    t.integer "state", limit: 3, default: 0, unsigned: true
    t.string 'sign_request_id', null: false
    t.string 'signature_id', null: false
    t.string 'email_id', null: false
    t.string 'name', null: false
    t.json 'meta_info'
    t.datetime 'created_at'
    t.datetime 'updated_at'
    t.boolean 'deleted', default: false, null: false
    t.index %w(account_id requested_item_id email_id), name: 'index_on_acc_and_requested_item_and_email_id'
    t.index  ['account_id', 'sign_request_id'], name: "index_on_acc_sign_req"
    t.index  ['account_id', 'requested_item_id'], name: "index_on_acc_and_req_item_and_tkt"
  end

  create_table 'signature_usage', primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint 'id', null: false, unsigned: true, auto_increment: true
    t.bigint 'account_id', null: false
    t.bigint 'requested_item_id', null: false
    t.integer 'status', limit: 3, default: 0, unsigned: true
    t.string 'sign_request_id', null: false
    t.bigint 'ticket_id', null: false
    t.integer 'workspace_id', default: 2
    t.datetime 'created_at'
    t.datetime 'updated_at'
    t.index %w(account_id sign_request_id), name: 'index_on_acc_sign_req', unique: true
    t.index %w(account_id requested_item_id ticket_id), name: 'index_on_acc_and_req_item_and_tkt'
  end

  create_table "data_migration_mappings", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.integer "source_workspace_id", null: false
    t.integer "target_workspace_id", null: false
    t.text "group_mappings"
    t.integer "status", limit: 1, default: 0, unsigned: true
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["account_id", "source_workspace_id", "target_workspace_id"], name: "index_on_acc_and_source_and_target_ws_id"
  end

  create_table "helpdesk_resolution_notes", primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint 'id', null: false, unsigned: true, auto_increment: true
    t.mediumtext "notes", collation: "utf8mb4_bin"
    t.mediumtext "notes_html", collation: "utf8mb4_bin"
    t.bigint "account_id", null: false
    t.bigint "ticket_id", null: false
    t.bigint "user_id", null: false
    t.boolean "deleted", default: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index %w(account_id ticket_id), name: "index_helpdesk_resolution_notes_on_account_id_ticket_id"
  end

  create_table 'itil_task_dependencies', primary_key: %w(id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint 'id', null: false, unsigned: true, auto_increment: true
    t.bigint 'account_id', null: false
    t.bigint 'taskable_id', null: false
    t.string 'taskable_type', null: false
    t.column 'dependency_type', 'tinyint unsigned',  default: 0, null: false
    t.datetime 'created_at'
    t.datetime 'updated_at'
    t.index %w(account_id taskable_id), name: 'index_on_acc_and_taskable_id'
  end

  create_table 'servicebot_threads', id: :bigint, unsigned: true, options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false, unsigned: true
    t.bigint "user_id", null: false, unsigned: true
    t.bigint "threadable_id", null: false, unsigned: true
    t.string "threadable_type", limit: 64, null: false
    t.string "thread_id", limit: 128, null: true
    t.column "channel", 'tinyint unsigned', null: false
    t.column "scope", 'tinyint unsigned', null: false
    t.json "meta"
    t.index %w(account_id user_id threadable_type threadable_id channel scope), name: "idx_servicebot_thread_acct_usr_thread_scope", unique: true
  end

  create_table 'webhooks', id: :bigint, unsigned: true, options: 'ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci', force: :cascade do |t|
    t.bigint 'webhook_id'
    t.bigint 'account_id', null: false
    t.bigint 'workspace_id', null: false
    t.bigint 'created_by', null: false
    t.integer 'payload_type', limit: 2, null: false
    t.integer 'payload_subtype', limit: 2
    t.bigint 'dispatcher_rule_mapping_id'
    t.string 'subscription_url', limit: 510, null: false
    t.string 'secret', limit: 255, null: false
    t.boolean 'active', default: false
    t.boolean 'deleted', default: false
    t.datetime 'created_at', null: false
    t.datetime 'updated_at', null: false
    t.index %w(id webhook_id account_id workspace_id), name: 'unique_webhook', unique: true
  end

  create_table 'language_mappings', primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint 'id', null: false, unsigned: true, auto_increment: true
    t.bigint 'account_id', null: false, unsigned: true
    t.integer 'workspace_id', null: false
    t.string 'language', limit: 16, null: false
    t.string 'module_type', null: false
    t.column 'status', 'tinyint unsigned'
    t.bigint 'updated_by', null: false, unsigned: true
    t.string 'api_name', limit: 255
    t.datetime 'created_at'
    t.datetime 'updated_at'
    t.index %w(account_id workspace_id language module_type), name: 'index_on_acc_workspace_lang_module', unique: true
  end

  create_table 'translated_field_data', primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint 'id', null: false, unsigned: true, auto_increment: true
    t.bigint 'account_id', null: false, unsigned: true
    t.integer 'workspace_id', null: false
    t.bigint 'entity_id', null: false
    t.string 'entity_type', null: false
    t.string 'language', limit: 16, null: false
    t.json 'translated_values'
    t.datetime 'created_at'
    t.datetime 'updated_at'
    t.boolean 'outdated', default: false
    t.bigint 'language_mapping_id', unsigned: true
    t.index %w(account_id workspace_id language entity_type entity_id), name: 'index_on_acc_workspace_lang_entity', unique: true
    t.index %w(account_id workspace_id language_mapping_id), name: 'index_on_acc_workspace_and_lang_mapping'
    t.virtual 'vc_string_01', type: :string, limit: 255, as: "CASE WHEN entity_type = 'Catalog::Item' THEN JSON_UNQUOTE(JSON_EXTRACT(translated_values, '$.translated_name')) ELSE NULL END", stored: true
    t.virtual 'vc_string_02', type: :string, limit: 255, as: "CASE WHEN entity_type = 'Catalog::Item' THEN JSON_UNQUOTE(JSON_EXTRACT(translated_values, '$.translated_short_description')) ELSE NULL END", stored: true
  end

  create_table 'spam_watchers', id: :bigint, unsigned: true, options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint "account_id", null: false, unsigned: true
    t.bigint "user_id", null: false, unsigned: true
    t.bigint "user_type", null: false, unsigned: true
    t.string "spam_watcher_model", limit: 64, null: false
    t.string "type", limit: 128, null: true
    t.column "spam_activity", :mediumtext, null: false
    t.datetime 'blocked_at'
    t.index %w(account_id user_id user_type), name: "index_spam_watchers_on_account_user_type"
  end

  create_table "workspace_users", primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (`account_id`)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.bigint "account_id", null: false
    t.integer "workspace_id", null: false
    t.bigint "user_id", null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index %w[account_id workspace_id user_id], name: "index_workspace_users_on_account_id_ws_id_user_id", unique: true
  end

  create_table 'instance_services', id: :bigint, options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.string 'name'
    t.string 'host_url', null: false
    t.string 'primary_token', null: false
    t.string 'secondary_token'
    t.boolean 'verified', default: false, null: false
    t.string 'last_error_msg'
    t.datetime 'created_at', default: -> { 'CURRENT_TIMESTAMP' }, null: false
    t.datetime 'updated_at', default: -> { 'CURRENT_TIMESTAMP' }, null: false, on_update: :current_timestamp
    t.boolean 'is_remote', default: true, null: false
  end

  create_table 'instance_service_module_mappings', id: :bigint, options: 'ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci', force: :cascade do |t|
    t.string 'module_name', limit: 255, null: false
    t.bigint 'instance_service_id', null: false
    t.string 'module_config_name', limit: 255, null: false
    t.json 'module_config_data', null: true
    t.string 'prev_module_config', limit: 255, null: true
    t.string 'prev_ui_module_config', limit: 255, null: true
    t.column 'status', 'tinyint', null: false, default: 0
    t.datetime 'created_at', default: -> { 'CURRENT_TIMESTAMP' }, null: false
    t.datetime 'updated_at', default: -> { 'CURRENT_TIMESTAMP' }, null: false, on_update: :current_timestamp

    t.index %w(instance_service_id), name: 'ismm_idx_instance_service_id'
    t.index %w(module_config_name), name: 'ismm_idx_module_config_name', unique: true
    t.index %w(status), name: 'ismm_idx_status'
  end

  create_table 'user_module_load_configs', primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci\n/*!50100 PARTITION BY HASH (account_id)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint 'id', null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false
    t.bigint 'user_id', null: false
    t.integer 'load_limit', null: false
    t.integer 'module_name', null: false
    t.datetime 'last_assigned_at'
    t.datetime 'created_at'
    t.datetime 'updated_at'
    t.index %w(account_id user_id module_name), name: 'index_account_id_user_id_module_name', unique: true
  end

  create_table "skills", primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (`account_id`)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, auto_increment: true
    t.string "intent", limit: 255
    t.string "entities", limit: 255
    t.string "name", limit: 255
    t.bigint "account_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index %w[account_id intent entities], name: "index_on_acc_id_intent_entities", unique: true
  end

  create_table 'catalog_category_hierarchy', primary_key: %w(id account_id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci\n/*!50100 PARTITION BY HASH (`account_id`)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint 'id', null: false, auto_increment: true
    t.bigint 'category_id', null: false
    t.string 'order', limit: 10, default: "az"
    t.bigint 'account_id', null: false
    t.bigint 'workspace_id'
    t.datetime 'created_at'
    t.datetime 'updated_at'
    t.boolean "has_sub_category", default: false
    t.index %w[account_id category_id], name: 'index_catalog_category_hierarchies_on_category_id', unique: true
    t.index %w[account_id workspace_id category_id], name: 'idx_cch_on_account_and_workspace'
  end

  create_table "bulk_import_job_records", primary_key: %w[id account_id], charset: "utf8mb4", collation: "utf8mb4_unicode_ci", options: "ENGINE=InnoDB\n/*!50100 PARTITION BY HASH (`account_id`)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.string "job_id", null: false
    t.bigint "account_id", null: false, unsigned: true
    t.integer "record_index", null: false
    t.integer "status", limit: 1
    t.bigint "created_entity_id"
    t.integer "created_entity_type"
    t.integer "error_code"
    t.text "error_message"
    t.json "error_details"
    t.datetime "created_at", null: false
    t.datetime "updated_at"
    t.index %w[account_id job_id record_index], name: "index_bulk_import_job_records_unique", unique: true
    t.index %w[account_id job_id status], name: "index_bulk_import_job_records_job_id_account_id_status"
  end

  create_table "bulk_import_jobs", primary_key: %w[id account_id], charset: "utf8mb4", collation: "utf8mb4_unicode_ci", options: "ENGINE=InnoDB\n/*!50100 PARTITION BY HASH (`account_id`)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.string "job_id", null: false
    t.bigint "account_id", null: false
    t.integer "entity_type", null: false
    t.integer "status", limit: 1, default: 1, null: false
    t.integer "total_records", default: 0, null: false
    t.integer "processed_records", default: 0, null: false
    t.integer "failed_records", default: 0, null: false
    t.integer "successful_records", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "completed_at"
    t.index %w[account_id job_id], name: "index_bulk_import_jobs_job_id_account_id", unique: true
  end

  create_table 'formserv_field_id_generator', primary_key: %w(id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint 'id', null: false, auto_increment: true
    t.bigint 'account_id', null: false
    t.string 'stub', limit: 1, null: false, default: 'a'
    t.index ['stub'], name: 'idx_stub', unique: true
  end

  create_table 'formserv_field_choice_id_generator', primary_key: %w(id), options: "ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci", force: :cascade do |t|
    t.bigint 'id', null: false, auto_increment: true
    t.bigint 'account_id', null: false
    t.bigint 'display_id'
    t.string 'stub', limit: 1, null: false, default: 'a'
    t.index ['stub'], name: 'idx_stub', unique: true
  end

  create_table 'policies', primary_key: %w(id account_id), charset: "utf8mb4", collation: "utf8mb4_unicode_ci", options: "ENGINE=InnoDB\n/*!50100 PARTITION BY HASH (`account_id`)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint 'id', null: false, unsigned: true, auto_increment: true
    t.string 'name', null: false
    t.text 'description'
    t.bigint 'account_id', null: false
    t.integer 'position'
    t.boolean 'active', default: true
    t.boolean 'deleted', default: false
    t.integer 'workspace_id', null: false
    t.bigint 'created_by'
    t.bigint 'updated_by'
    t.string 'api_name'
    t.integer 'policy_type', null: false
    t.integer 'module_type', null: false
    t.integer 'is_default', limit: 1, null: false, default: 0
    t.integer 'status', null: false
    t.bigint 'published_policy_id'
    t.datetime 'created_at', null: false
    t.datetime 'updated_at', null: false
    t.index %w[account_id workspace_id module_type policy_type status name deleted], name: 'index_policies_on_acc_ws_mod_pol_status_name', unique: true
    t.index %w[account_id workspace_id module_type policy_type api_name], name: 'index_policies_on_acc_ws_mod_pol_api_name', unique: true
    t.index %w[account_id workspace_id module_type policy_type status position], name: 'index_policies_on_acc_ws_mod_pol_status_position'
  end

  create_table 'policy_details', primary_key: %w(id account_id), charset: "utf8mb4", collation: "utf8mb4_unicode_ci", options: "ENGINE=InnoDB\n/*!50100 PARTITION BY HASH (`account_id`)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint 'id', null: false, unsigned: true, auto_increment: true
    t.bigint 'policy_id', null: false
    t.json 'condition_data'
    t.json 'action_data'
    t.bigint 'account_id', null: false
    t.datetime 'created_at', null: false
    t.datetime 'updated_at', null: false
    t.index %w[policy_id account_id], name: 'index_policy_details_on_policy_id_account_id', unique: true
  end

  create_table "escalations", primary_key: %w(id account_id), charset: "utf8mb3", collation: "utf8mb3_unicode_ci", options: "ENGINE=InnoDB\n/*!50100 PARTITION BY HASH (`account_id`)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "policy_id", null: false
    t.json "escalation_config"
    t.bigint "account_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index %w[account_id policy_id], name: "index_escalations_on_account_id_policy_id", unique: true
  end

  create_table "skillsets", primary_key: %w(id account_id), charset: "utf8mb3", collation: "utf8mb3_unicode_ci", options: "ENGINE=InnoDB\n/*!50100 PARTITION BY HASH (`account_id`)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false
    t.string "name", limit: 255, null: false
    t.text "description"
    t.json "meta"
    t.bigint "workspace_id", null: false
    t.integer "state", limit: 1, default: 0, null: false
    t.integer "status", limit: 1, default: 0, null: false
    t.bigint "parent_id"
    t.boolean "default", default: false, null: false
    t.integer "position"
    t.boolean "is_latest_version", default: true, null: false
    t.bigint "created_by"
    t.bigint "updated_by"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "lock_version", default: 0, null: false
    t.index %w[account_id workspace_id status], name: "index_skillsets_on_acc_id_ws_id_status"
    t.index %w[account_id workspace_id is_latest_version], name: "index_skillsets_on_acc_id_ws_id_latest"
    t.index %w[account_id parent_id], name: "index_skillsets_on_acc_id_parent_id", unique: true
    t.index %w[account_id name status], name: "index_skillsets_on_acc_id_name_status", unique: true
  end

  create_table "itil_schema_less_details", options: "ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "workspace_id"
    t.string "itil_type", null: false
    t.bigint "itil_id"
    t.bigint "bigint_col01"
    t.bigint "bigint_col02"
    t.bigint "bigint_col03"
    t.decimal "decimal_col01", precision: 18, scale: 4
    t.decimal "decimal_col02", precision: 18, scale: 4
    t.decimal "decimal_col03", precision: 18, scale: 4
    t.text "text_col01"
    t.text "text_col02"
    t.text "text_col03"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index %w[account_id workspace_id itil_type itil_id], name: "idx_account_workspace_type_id"
  end

  create_table "xla_details", primary_key: %w[id account_id], charset: "utf8mb3", collation: "utf8mb3_unicode_ci", options: "ENGINE=InnoDB\n/*!50100 PARTITION BY HASH (`account_id`)\nPARTITIONS 128 */", force: :cascade do |t|
    t.bigint "id", null: false, unsigned: true, auto_increment: true
    t.bigint "account_id", null: false
    t.string "xla_entity_type", null: false
    t.bigint "xla_entity_id", null: false, unsigned: true
    t.bigint "xla_policy_id"
    t.integer "reliability_score", limit: 1
    t.integer "effort_score", limit: 1
    t.integer "quality_score", limit: 1
    t.integer "xla_score", limit: 1
    t.integer "reliability_score_level", limit: 1
    t.integer "effort_score_level", limit: 1
    t.integer "quality_score_level", limit: 1
    t.integer "xla_score_level", limit: 1
    t.datetime "xla_recal_due_by", precision: nil
    t.boolean "xla_escalated", default: false
    t.integer "xla_escalation_level", limit: 1
    t.json "meta"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index %w[account_id xla_entity_type xla_entity_id], name: "index_xla_details_on_account_id_xla_entity", unique: true
  end
end
