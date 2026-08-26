#!/bin/bash

sed -i '' '/Support::ChangesHelper/ a\
  \  # rubocop:disable Style/BlockDelimiters
  ' app/helpers/support/changes_helper.rb

rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a api/app/controllers/itil/api_ticket_tasks_controller.rb

sed -i '' '1 i\
  \# rubocop:disable Style/FrozenStringLiteralComment
  ' components/change/app/helpers/change/changes_helper.rb

sed -i '' '/Change::ChangesHelper/ a\
  \  # rubocop:disable Lint/UselessAssignment
  ' components/change/app/helpers/change/changes_helper.rb

rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/change/app/blueprints/change/api_change_stats_blueprint.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/change/app/blueprints/change/change_blueprint.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/change/app/blueprints/change/change_event_blueprint.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/change/app/blueprints/change/change_window_blueprint.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/change/app/constants/change/api_change_window_constants.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment,Layout/SpaceAfterComma -a components/change/app/controllers/change/cab_meetings_controller.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/change/app/controllers/change/change_tasks_controller.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/change/app/drops/change/cab_agenda_drop.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/change/app/drops/change/change_drop.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/change/app/drops/change/change_window_drop.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/change/lib/change/filter.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/change/spec/controllers/itil/changes_controller_spec.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/change/spec/models/itil/backout_plan_spec.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/change/spec/models/itil/change_impact_spec.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/change/spec/models/itil/change_plan_spec.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/change/spec/models/itil/change_reason_spec.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/change/spec/models/itil/change_spec.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/change/test/helpers/change/change_window_test_helper.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/change/test/helpers/change/changes_test_helper.rb

sed -i '' '/class Itil::Filters::ItilFilter/ a\
  \  # rubocop:disable Style/RedundantSelf
  ' components/itil/app/models/itil/filters/itil_filter.rb

sed -i '' '/Itil::ApiControllerMethods/ a\
  \  # rubocop:disable Style/EachWithObject
  ' components/itil/lib/itil/api_controller_methods.rb

rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/itil/lib/itil/api_child_object_helper.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/itil/lib/itil/table_view_methods.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/itil/spec/controllers/itil/it_tasks_controller_spec.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/itil/spec/controllers/itil/notes_controller_spec.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/itil/spec/controllers/itil/planning_controller_spec.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/itil/spec/controllers/itil/time_sheets_controller_spec.rb

sed -i '' '1 i\
  \# rubocop:disable Style/FrozenStringLiteralComment
  ' components/problem/app/helpers/problem/problems_helper.rb

sed -i '' '/Problem::ProblemsHelper/ a\
  \  # rubocop:disable Lint/UselessAssignment
  ' components/problem/app/helpers/problem/problems_helper.rb

sed -i '' '/class Problem::ProblemsControllerTest/ i\
  \# rubocop:disable Metrics/ClassLength
  ' components/problem/test/controllers/problem/problems_controller_test.rb

rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/problem/app/blueprints/problem/problem_blueprint.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/problem/app/drops/problem/problem_drop.rb
rubocop --config .rubocop_custom.yml --only Layout/CommentIndentation -a components/problem/app/helpers/problem/problems_helper.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/problem/app/models/concerns/problem/problem_planning.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/problem/lib/problem/filter.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/problem/spec/controllers/itil/problems_controller_spec.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/problem/spec/models/itil/problem_article_spec.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/problem/spec/models/itil/problem_cause_spec.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/problem/spec/models/itil/problem_symptom_spec.rb

sed -i '' '1 i\
  \# rubocop:disable Style/FrozenStringLiteralComment
  ' components/release/app/helpers/release/releases_helper.rb

sed -i '' '/Release::ReleasesHelper/ a\
  \  # rubocop:disable Lint/UselessAssignment
  ' components/release/app/helpers/release/releases_helper.rb

rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/release/app/blueprints/release/release_blueprint.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/release/app/blueprints/release/release_stats_blueprint.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/release/app/controllers/release/release_tasks_controller.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/release/app/drops/release/release_drop.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/release/app/models/concerns/release/release_planning.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/release/lib/release/filter.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/release/spec/controllers/itil/releases_controller_spec.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/release/spec/models/itil/build_plan_spec.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/release/spec/models/itil/release_spec.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a components/release/spec/models/itil/test_plan_spec.rb

rubocop --config .rubocop_custom.yml --only Layout/SpaceAfterComma -a components/change/app/controllers/change/change_windows_controller.rb
rubocop --config .rubocop_custom.yml --only Layout/EmptyLinesAroundClassBody,Style/MethodDefParentheses,Layout/SpaceInsideBlockBraces,Layout/SpaceAroundOperators,Layout/SpaceBeforeBlockBraces -a components/change/app/workers/change/recurrence_window.rb
rubocop --config .rubocop_custom.yml --only Layout/SpaceBeforeBlockBraces,Layout/SpaceInsideBlockBraces,Layout/TrailingWhitespace -a components/itil/app/models/itil/filters/itil_filter.rb
rubocop --config .rubocop_custom.yml --only Layout/SpaceAroundOperators,Layout/SpaceAfterComma,Layout/SpaceBeforeBlockBraces,Layout/SpaceInsideBlockBraces -a components/itil/lib/itil/api_controller_methods.rb
rubocop --config .rubocop_custom.yml --only Layout/TrailingWhitespace,Style/HashSyntax,Layout/SpaceAfterComma -a components/problem/config/privileges.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment,Layout/EmptyLinesAroundClassBody -a components/change/app/blueprints/change/cab_agenda_blueprint.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment,Layout/EmptyLinesAroundClassBody,Layout/TrailingWhitespace -a components/change/app/controllers/change/change_notes_controller.rb
rubocop --config .rubocop_custom.yml --only Style/HashSyntax,Layout/SpaceAfterComma,Layout/TrailingBlankLines -a components/release/config/privileges.rb
rubocop --config .rubocop_custom.yml --only Layout/TrailingBlankLines -a components/release/config/routes.rb
rubocop --config .rubocop_custom.yml --only Style/StringLiterals -a components/change/config/routes.rb
rubocop --config .rubocop_custom.yml --only Style/HashSyntax,Layout/TrailingBlankLines -a components/itil/config/privileges.rb
rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment,Layout/EmptyLinesAroundClassBody,Layout/TrailingWhitespace -a components/release/app/controllers/release/release_notes_controller.rb
