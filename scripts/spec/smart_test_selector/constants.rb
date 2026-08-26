# frozen_string_literal: true

module SmartTestSelector
  module Constants
    # Container optimization settings
    TARGET_CONTAINER_TIME_SECONDS = 900       # 15 minutes per container (actual wall-clock ~25 min with pod overhead)
    DEFAULT_SPEC_TIME_SECONDS = 30           # For specs with no timing data
    LARGE_SPEC_THRESHOLD_SECONDS = 450       # 7.5 minutes - isolate into dedicated container
    REGULAR_SPEC_FILE_OVERHEAD_SECONDS = 0.2 # Account for per-file boot/load overhead in auto_container_* balancing
    AUTO_TRACKED_SINGLE_FILE_PARALLEL_TESTS_WORKERS = 2 # Enable parallel_split_test for new single-file containers

    # Node/Container limits
    # Maximum total containers allowed (each container = 1 Jenkins node)
    # If adding new specs would exceed this, specs are added to existing auto_container_*
    # containers only (not to frozen component containers like components_support, etc.)
    MAX_TOTAL_CONTAINERS = 70

    # Unit/Integration spec grouping strategy
    # When true: Split into time-optimized subgroups (unit_spec_group_001, unit_spec_group_002, etc.)
    # When false: Add all new specs to existing unit/integration containers without splitting
    SPLIT_UNIT_SPECS_INTO_SUBGROUPS = false
    SPLIT_INTEGRATION_SPECS_INTO_SUBGROUPS = true

    # S3 settings for execution time data
    S3_BUCKET = 'fservice-test'
    S3_EXECUTION_TIME_PATH = 'repository/itildesk'
    FALLBACK_BRANCH = 'prestaging'

    # Container naming prefixes
    CONTAINER_NAME_PREFIX = 'auto_container_'
    UNIT_CONTAINER_PREFIX = 'unit_spec_group_'
    INTEGRATION_CONTAINER_PREFIX = 'integration_spec_group_'

    # Unit spec patterns (kept separate, never mixed with other specs)
    UNIT_SPEC_PATTERNS = [
      'unit/**/*_spec.rb',
      'components/*/unit/**/*_spec.rb',
      'spec/api/unit/**/*_spec.rb'
    ].freeze

    # Integration spec patterns (kept separate, never mixed with other specs)
    INTEGRATION_SPEC_PATTERNS = [
      'spec/integration/**/*_spec.rb',
      'components/*/integration_spec/**/*_spec.rb'
    ].freeze

    # File paths
    CONTAINERS_WITH_SPECS_PATH = 'spec/containers_with_specs.yml'
    FROZEN_CONTAINERS_PATH = 'spec/frozen_containers_with_specs.yml'
    NEW_SPECS_OUTPUT_PATH = 'tmp/new_specs.txt'
    NEW_CONTAINERS_OUTPUT_PATH = 'tmp/new_containers.yml'
  end
end
