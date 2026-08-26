#!/bin/bash

APP_MIGRATE_PATH="db/migrate"

# Problem Component
PROBLEM_MIGRATE_PATH="components/problem/db/migrate"
mkdir -p "${PROBLEM_MIGRATE_PATH}"

declare -a problem_migrations=(
"20160831072244_add_category_values_to_problem"
"20130624071633_create_itil_problems"
"20191128094148_add_unique_constraint_to_itil_problems_display_id"
"20210330113024_alter_problem_columns_to_utf8mb4"
"20130630145128_create_itil_problem_articles"
"20130628191008_create_itil_problem_causes"
"20131205090400_add_columns_to_itil_problem_fields"
"20130625120719_create_itil_problem_cust_fields"
"20130628193427_create_itil_problem_impacts"
"20130630150056_create_itil_problem_states"
"20130629072325_create_itil_problem_symptoms"
)
for migration in "${problem_migrations[@]}"; do
  mv -v "${APP_MIGRATE_PATH}/${migration}.rb" "${PROBLEM_MIGRATE_PATH}"
done

# Change Component
CHANGE_MIGRATE_PATH="components/change/db/migrate"
mkdir -p "${CHANGE_MIGRATE_PATH}"

declare -a change_migrations=(
"20180528121523_add_state_transition_to_itil_change"
"20140513083144_add_cc_email_to_itil_change"
"20130630170434_create_itil_changes"
"20150213100804_change_approval_status_column_default_values"
"20150709103626_add_planned_dates_to_changes"
"20190705092933_add_change_window_id_to_changes"
"20210330102720_alter_change_columns_to_utf8mb4"
"20170123182908_add_project_id_in_itil_changes"
"20160831072536_add_category_values_to_change"
"20180321064652_add_state_flow_id_to_change"
"20130710014940_create_itil_backout_plans"
"20190808113212_add_user_list_to_change_windows"
"20190701092427_create_change_windows"
"20130710015950_create_itil_change_states"
"20130812101006_create_review"
"20130710014960_create_itil_change_reasons"
"20130710014930_create_itil_change_plans"
"20201125072336_create_itil_change_ms_fields"
"20130710014950_create_itil_change_impacts"
"20190701092410_create_change_events"
"20130710120942_create_itil_change_cust_fields"
"20131210131144_add_columns_to_itil_change_fields"
"20191031050336_create_change_analysis_plans_table"
)
for migration in "${change_migrations[@]}"; do
  mv -v "${APP_MIGRATE_PATH}/${migration}.rb" "${CHANGE_MIGRATE_PATH}"
done


# Release Component
RELEASE_MIGRATE_PATH="components/release/db/migrate"
mkdir -p "${RELEASE_MIGRATE_PATH}"

declare -a release_migrations=(
"20130717044024_create_itil_releases"
"20210330154114_alter_release_columns_to_utf8mb4"
"20131010120751_rename_user_to_requester_in_release"
"20160831072724_add_category_values_to_release"
"20130717104653_create_itil_build_plans"
"20131210131356_add_columns_to_itil_release_fields"
"20130717083843_create_itil_release_cust_fields"
"20130717102154_create_itil_release_states"
"20130717104734_create_itil_test_plans"
)
for migration in "${release_migrations[@]}"; do
  mv -v "${APP_MIGRATE_PATH}/${migration}.rb" "${RELEASE_MIGRATE_PATH}"
done


# Itil Component
ITIL_MIGRATE_PATH="components/itil/db/migrate"
mkdir -p "${ITIL_MIGRATE_PATH}"

declare -a itil_migrations=(
"20170318102031_add_wf_event_id_to_itil_modules"
"20170201103531_update_taskable_display_id_in_task"
"20160518062448_add_account_id_status_created_at_index_to_itil_modules"
"20161215092239_add_email_config_id_to_itil_modules"
"20150804053554_add_import_id_to_problem_change_release"
"20160925121210_add_department_id_to_itil_modules"
"20190304074707_nullify_deleted_groups_in_problem_change_release"
"20141127112538_add_groups_to_tasks"
"20181220084522_add_unique_constraint_to_it_tasks_display_id"
"20130904120515_add_closed_at_to_itil_tasks"
"20131105064026_add_display_id_to_itil_tasks"
"20130718082446_create_itil_tasks"
"20160922110832_alter_task_table"
"20181003113455_add_index_on_account_id_display_id_to_itil_task"
"20140122000102_add_header_info_column_for_itil_notes"
"20130701170634_create_itil_notes"
"20200130065028_add_private_to_itil_notes"
)
for migration in "${itil_migrations[@]}"; do
  mv -v "${APP_MIGRATE_PATH}/${migration}.rb" "${ITIL_MIGRATE_PATH}"
done
